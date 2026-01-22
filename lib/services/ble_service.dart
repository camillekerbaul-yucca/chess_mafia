import 'dart:async';
import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Simple status for UI
enum BleStatus {
  idle,
  scanning,
  connecting,
  connected,
  subscribing,
  ready,
  disconnected,
}

/// A decoded chess move coming from the board.
class BleChessMove {
  final String from; // "e2"
  final String to; // "e4"
  final String? promotion; // "q","r","b","n" optional

  const BleChessMove({
    required this.from,
    required this.to,
    this.promotion,
  });

  @override
  String toString() => promotion == null ? '$from$to' : '$from$to$promotion';
}

class BleService {
  // Configure
  final String deviceNamePrefix;
  final Guid chessServiceUuid;
  final Guid moveCharacteristicUuid;
  final Guid? commandCharacteristicUuid;

  // Callbacks
  final void Function(BleChessMove move)? onMove;
  final void Function(BleStatus status, String message)? onStatus;
  final void Function(Object error, StackTrace st)? onError;

  // Internal
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _notifySub;

  BluetoothDevice? _device;
  BluetoothCharacteristic? _moveChar;
  BluetoothCharacteristic? _cmdChar;

  BleStatus _status = BleStatus.idle;
  BleStatus get status => _status;

  BleService({
    required this.deviceNamePrefix,
    required this.chessServiceUuid,
    required this.moveCharacteristicUuid,
    this.commandCharacteristicUuid,
    this.onMove,
    this.onStatus,
    this.onError,
  });

  // ---------------- Public API ----------------

  Future<void> startScanAndConnect({
    Duration scanTimeout = const Duration(seconds: 8),
  }) async {
    try {
      await _ensureAdapterOn();

      _setStatus(BleStatus.scanning, 'Scanning…');

      // Recommended in docs: listen onScanResults
      _scanSub?.cancel();
      _scanSub = FlutterBluePlus.onScanResults.listen(
        (results) async {
          // Pick the most recently found devices first
          for (final r in results.reversed) {
            final name = r.device.platformName; // may be empty on some devices
            final advName = r.advertisementData.advName;

            final candidateName = advName.isNotEmpty ? advName : name;

            final match = deviceNamePrefix.isEmpty
                ? candidateName.isNotEmpty
                : candidateName.startsWith(deviceNamePrefix);

            if (!match) continue;

            _setStatus(BleStatus.connecting, 'Connecting to $candidateName…');
            _device = r.device;

            // Stop scan early
            await FlutterBluePlus.stopScan();

            await _connectAndSetup(_device!);
            return;
          }
        },
        onError: (e) {
          // onScanResults is the one stream that can emit errors per docs
          onError?.call(e, StackTrace.current);
        },
      );

      // Start scanning
      await FlutterBluePlus.startScan(
        withServices: [chessServiceUuid],
        timeout: scanTimeout,
        // If Android 11+ and you need it:
        // androidUsesFineLocation: true,
      );

      // Wait for scan to stop (timeout)
      await FlutterBluePlus.isScanning.where((v) => v == false).first;
      _setStatus(BleStatus.idle, 'Scan finished');
    } catch (e, st) {
      _handleError(e, st);
    }
  }

  Future<void> disconnect() async {
    try {
      _notifySub?.cancel();
      _notifySub = null;

      _connSub?.cancel();
      _connSub = null;

      _scanSub?.cancel();
      _scanSub = null;

      final d = _device;
      _device = null;

      _moveChar = null;
      _cmdChar = null;

      if (d != null) {
        await d.disconnect();
      }

      _setStatus(BleStatus.disconnected, 'Disconnected');
    } catch (e, st) {
      _handleError(e, st);
    }
  }

  /// Optional: send ASCII command to device if commandCharacteristicUuid is present.
  Future<void> sendAsciiCommand(String command, {bool withoutResponse = true}) async {
    try {
      final c = _cmdChar;
      if (c == null) {
        throw StateError('Command characteristic not available');
      }
      final s = command.endsWith('\n') ? command : '$command\n';
      await c.write(utf8.encode(s), withoutResponse: withoutResponse);
    } catch (e, st) {
      _handleError(e, st);
    }
  }

  // ---------------- Connect & Setup ----------------

  Future<void> _ensureAdapterOn() async {
    // Wait until adapter on
    await FlutterBluePlus.adapterState.where((s) => s == BluetoothAdapterState.on).first;
  }

  Future<void> _connectAndSetup(BluetoothDevice device) async {
    // Listen disconnection
    _connSub?.cancel();
    _connSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) {
        _setStatus(BleStatus.disconnected, 'Disconnected');
      }
    });

    // ✅ FIX: license is required by connect() in flutter_blue_plus 2.x
    await device.connect(
      license: License.free, // or License.commercial if you purchased it
      autoConnect: false,
      // mtu: 512, // optional
      // timeout: const Duration(seconds: 35),
    );

    _setStatus(BleStatus.connected, 'Connected');

    _setStatus(BleStatus.connected, 'Discovering services…');
    final services = await device.discoverServices();

    final chessService = services.firstWhere(
      (s) => s.uuid == chessServiceUuid,
      orElse: () => throw StateError('Chess service not found: $chessServiceUuid'),
    );

    _moveChar = chessService.characteristics.firstWhere(
      (c) => c.uuid == moveCharacteristicUuid,
      orElse: () => throw StateError('Move characteristic not found: $moveCharacteristicUuid'),
    );

    if (commandCharacteristicUuid != null) {
      try {
        _cmdChar = chessService.characteristics.firstWhere(
          (c) => c.uuid == commandCharacteristicUuid,
        );
      } catch (_) {
        _cmdChar = null; // optional
      }
    }

    _setStatus(BleStatus.subscribing, 'Subscribing to moves…');
    await _moveChar!.setNotifyValue(true);

    _notifySub?.cancel();
    _notifySub = _moveChar!.lastValueStream.listen((data) {
      try {
        final move = _decodeMove(data);
        if (move != null) onMove?.call(move);
      } catch (e, st) {
        _handleError(e, st);
      }
    });

    _setStatus(BleStatus.ready, 'Ready');
  }

  // ---------------- Decoding ----------------

  /// Supports:
  /// 1) ASCII: "e2e4" or "e7e8q" (promotion optional) with optional newline
  /// 2) Binary: [from(0-63), to(0-63)] optionally [promotion ascii]
  BleChessMove? _decodeMove(List<int> data) {
    if (data.isEmpty) return null;

    final isLikelyAscii = data.every((b) => b == 10 || b == 13 || (b >= 32 && b <= 126));
    if (isLikelyAscii) {
      final s = utf8.decode(data).trim();
      if (s.length < 4) return null;

      final from = s.substring(0, 2);
      final to = s.substring(2, 4);
      String? promo = s.length >= 5 ? s[4].toLowerCase() : null;

      if (!_isSquare(from) || !_isSquare(to)) return null;
      if (promo != null && !_isPromotion(promo)) promo = null;

      return BleChessMove(from: from, to: to, promotion: promo);
    }

    // Binary format
    if (data.length >= 2) {
      final fromIdx = data[0];
      final toIdx = data[1];
      if (fromIdx < 0 || fromIdx > 63 || toIdx < 0 || toIdx > 63) return null;

      String? promo;
      if (data.length >= 3) {
        final p = String.fromCharCode(data[2]).toLowerCase();
        if (_isPromotion(p)) promo = p;
      }

      return BleChessMove(
        from: _idxToSquare(fromIdx),
        to: _idxToSquare(toIdx),
        promotion: promo,
      );
    }

    return null;
  }

  bool _isSquare(String s) {
    if (s.length != 2) return false;
    final f = s.codeUnitAt(0);
    final r = s.codeUnitAt(1);
    return (f >= 97 && f <= 104) && (r >= 49 && r <= 56); // a-h, 1-8
  }

  bool _isPromotion(String p) => p == 'q' || p == 'r' || p == 'b' || p == 'n';

  /// idx 0..63 -> "a1".."h8" (a1=0, b1=1 ... a2=8 ... h8=63)
  String _idxToSquare(int idx) {
    final file = idx % 8;
    final rank = idx ~/ 8;
    final fileChar = String.fromCharCode('a'.codeUnitAt(0) + file);
    final rankChar = String.fromCharCode('1'.codeUnitAt(0) + rank);
    return '$fileChar$rankChar';
  }

  // ---------------- Helpers ----------------

  void _setStatus(BleStatus s, String msg) {
    _status = s;
    onStatus?.call(s, msg);
  }

  void _handleError(Object e, StackTrace st) {
    onError?.call(e, st);
    _setStatus(_status, 'Error: $e');
  }
}
