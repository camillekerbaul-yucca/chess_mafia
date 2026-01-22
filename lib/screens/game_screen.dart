import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/chess_game.dart';
import '../widgets/chess_clock.dart';
import '../services/ble_service.dart';
import 'export_screen.dart';
import 'time_control_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final ChessGame game = ChessGame();
  final GlobalKey<ChessClockState> _clockKey = GlobalKey<ChessClockState>();

  late final BleService ble;

  bool whiteTurn = true;

  // ✅ Start paused (clock should NOT auto-start)
  bool isPaused = true;

  // Default time control
  Duration whiteBase = const Duration(minutes: 10);
  Duration blackBase = const Duration(minutes: 10);
  int whiteIncSeconds = 0;
  int blackIncSeconds = 0;

  int moveCount = 0;

  BleStatus bleStatus = BleStatus.idle;
  String bleMessage = 'Not connected';

  @override
  void initState() {
    super.initState();

    ble = BleService(
      deviceNamePrefix: 'XIAO',
      chessServiceUuid: Guid.fromString(
        '6E400001-B5A3-F393-E0A9-E50E24DCCA9E',
      ),
      moveCharacteristicUuid: Guid.fromString(
        '6E400003-B5A3-F393-E0A9-E50E24DCCA9E',
      ),
      onMove: _onBleMove,
      onStatus: (s, msg) {
        if (!mounted) return;
        setState(() {
          bleStatus = s;
          bleMessage = msg;
        });
      },
      onError: (e, st) {
        debugPrint('BLE error: $e');
      },
    );
  }

  @override
  void dispose() {
    ble.disconnect();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // BLE + GAME LOGIC
  // ─────────────────────────────────────────────

  void _onBleMove(BleChessMove m) {
    debugPrint('GAME MOVE: ${m.from} -> ${m.to}');

    final ok = game.makeMove(m.from, m.to);
    if (!ok) return;

    setState(() {
      moveCount++;
      whiteTurn = game.isWhiteTurn;
    });

    // Force clock to match game turn
    _clockKey.currentState?.switchTurn(whiteTurn);

    if (game.isGameOver) _endGame();
  }

  Future<bool> _ensureBlePermissions() async {
    final scan = await Permission.bluetoothScan.request();
    final connect = await Permission.bluetoothConnect.request();
    await Permission.locationWhenInUse.request(); // OEM safety
    return scan.isGranted && connect.isGranted;
  }

  Future<void> _connectOrDisconnect() async {
    final connected = bleStatus == BleStatus.connected ||
        bleStatus == BleStatus.subscribing ||
        bleStatus == BleStatus.ready;

    if (connected) {
      await ble.disconnect();
      return;
    }

    final ok = await _ensureBlePermissions();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bluetooth permissions are required')),
      );
      return;
    }

    await ble.startScanAndConnect();
  }

  bool get _isBleBusy =>
      bleStatus == BleStatus.scanning ||
      bleStatus == BleStatus.connecting ||
      bleStatus == BleStatus.subscribing;

  // ─────────────────────────────────────────────
  // TIMER / UI ACTIONS
  // ─────────────────────────────────────────────

  void _resetTimers() {
    setState(() => isPaused = true);
    _clockKey.currentState?.resetTimers();
  }

  void _togglePause() {
    setState(() => isPaused = !isPaused);
    _clockKey.currentState?.togglePause(isPaused);
  }

  Future<void> _editTime() async {
    final res = await Navigator.push<TimeControlResult>(
      context,
      MaterialPageRoute(builder: (_) => const TimeControlScreen()),
    );

    if (!mounted || res == null) return;

    setState(() {
      whiteBase = Duration(seconds: res.p1BaseSeconds);
      blackBase = Duration(seconds: res.p2BaseSeconds);
      whiteIncSeconds = res.p1IncrementSeconds;
      blackIncSeconds = res.p2IncrementSeconds;

      // ✅ after editing time, stay paused
      isPaused = true;
    });

    _clockKey.currentState?.setTimeControls(
      whiteBase: whiteBase,
      blackBase: blackBase,
      whiteIncrementSeconds: whiteIncSeconds,
      blackIncrementSeconds: blackIncSeconds,
      reset: true,
    );
  }

  void _endGame() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ExportScreen(
          pgn: game.pgn,
          useFakePgn: true, // DEV ONLY
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // UI
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            ChessClock(
              key: _clockKey,
              whiteBaseTime: whiteBase,
              blackBaseTime: blackBase,
              whiteIncrementSeconds: whiteIncSeconds,
              blackIncrementSeconds: blackIncSeconds,
              whiteTurn: whiteTurn,
              onTimeout: _endGame,
              onTurnChanged: (v) => setState(() => whiteTurn = v),
              rotateTop: true,
            ),

            Align(
              alignment: Alignment.center,
              child: Container(
                height: 80,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2B2B2B),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _IconButton(Icons.refresh, _resetTimers),
                    _IconButton(
                      isPaused ? Icons.play_arrow : Icons.pause,
                      _togglePause,
                    ),
                    _IconButton(Icons.timer, _editTime),
                    _BluetoothButton(
                      status: bleStatus,
                      message: bleMessage,
                      isBusy: _isBleBusy,
                      onTap: _connectOrDisconnect,
                    ),
                    _EndGameButton(_endGame),
                  ],
                ),
              ),
            ),

            Positioned(
              top: 12,
              left: 12,
              child: Text(
                '$bleMessage   •   Moves: $moveCount',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// WIDGETS
// ─────────────────────────────────────────────

class _IconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconButton(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 52,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF3A3A3A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.white),
        ),
      ),
    );
  }
}

class _BluetoothButton extends StatelessWidget {
  final BleStatus status;
  final String message;
  final bool isBusy;
  final VoidCallback onTap;

  const _BluetoothButton({
    required this.status,
    required this.message,
    required this.isBusy,
    required this.onTap,
  });

  bool get _looksLikeError {
    final m = message.toLowerCase();
    return m.contains('error') ||
        m.contains('failed') ||
        m.contains('permission') ||
        m.contains('denied') ||
        m.contains('not supported');
  }

  @override
  Widget build(BuildContext context) {
    IconData icon = Icons.bluetooth;
    Color color = Colors.white;

    // Busy states
    if (status == BleStatus.scanning ||
        status == BleStatus.connecting ||
        status == BleStatus.subscribing) {
      icon = Icons.bluetooth_searching;
      color = Colors.orange;
    } else if (status == BleStatus.connected || status == BleStatus.ready) {
      icon = Icons.bluetooth_connected;
      color = const Color(0xFF6FA84C);
    } else if (_looksLikeError) {
      icon = Icons.warning_amber_rounded;
      color = Colors.redAccent;
    } else {
      icon = Icons.bluetooth;
      color = Colors.white;
    }

    return Opacity(
      opacity: isBusy ? 0.6 : 1.0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: InkWell(
          onTap: isBusy ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 52,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF3A3A3A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: color.withOpacity(0.6),
                width: 1.5,
              ),
            ),
            child: Icon(icon, color: color),
          ),
        ),
      ),
    );
  }
}

class _EndGameButton extends StatelessWidget {
  final VoidCallback onTap;
  const _EndGameButton(this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF6D6D6D),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: const Text(
            'END',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
