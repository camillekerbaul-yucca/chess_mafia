import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

class ChessClock extends StatefulWidget {
  /// Base times
  final Duration whiteBaseTime;
  final Duration blackBaseTime;

  /// Increments in seconds (Fischer increment)
  final int whiteIncrementSeconds;
  final int blackIncrementSeconds;

  /// Whose clock is running right now (true = white clock running)
  final bool whiteTurn;

  /// Called when a timer reaches 0
  final VoidCallback onTimeout;

  /// Called whenever turn changes (true = white clock running)
  final ValueChanged<bool> onTurnChanged;

  /// Optional: rotate the top clock 180° (looks like real chess clocks)
  final bool rotateTop;

  const ChessClock({
    super.key,
    required this.whiteBaseTime,
    required this.blackBaseTime,
    required this.whiteIncrementSeconds,
    required this.blackIncrementSeconds,
    required this.whiteTurn,
    required this.onTimeout,
    required this.onTurnChanged,
    this.rotateTop = true,
  });

  /// Backward compatible constructor (old code used `initialTime`)
  factory ChessClock.simple({
    Key? key,
    required Duration initialTime,
    required bool whiteTurn,
    required VoidCallback onTimeout,
    required ValueChanged<bool> onTurnChanged,
    bool rotateTop = true,
  }) {
    return ChessClock(
      key: key,
      whiteBaseTime: initialTime,
      blackBaseTime: initialTime,
      whiteIncrementSeconds: 0,
      blackIncrementSeconds: 0,
      whiteTurn: whiteTurn,
      onTimeout: onTimeout,
      onTurnChanged: onTurnChanged,
      rotateTop: rotateTop,
    );
  }

  @override
  ChessClockState createState() => ChessClockState();
}

class ChessClockState extends State<ChessClock> with SingleTickerProviderStateMixin {
  late Duration _whiteLeft;
  late Duration _blackLeft;

  late Duration _whiteBase;
  late Duration _blackBase;

  int _whiteInc = 0;
  int _blackInc = 0;

  bool _runningWhite = true;
  bool _paused = true; // ✅ start paused (do NOT auto-start)
  bool _ended = false;

  Timer? _tick;

  late final AnimationController _barAnim;

  @override
  void initState() {
    super.initState();

    _whiteBase = widget.whiteBaseTime;
    _blackBase = widget.blackBaseTime;
    _whiteInc = widget.whiteIncrementSeconds;
    _blackInc = widget.blackIncrementSeconds;

    _whiteLeft = _whiteBase;
    _blackLeft = _blackBase;

    _runningWhite = widget.whiteTurn;

    _barAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _startTick();
  }

  @override
  void didUpdateWidget(covariant ChessClock oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Keep in sync if parent forces the turn
    if (oldWidget.whiteTurn != widget.whiteTurn) {
      _runningWhite = widget.whiteTurn;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _barAnim.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // Public API (called via GlobalKey)
  // ─────────────────────────────────────────────

  /// Reset to base times and PAUSE (so it doesn't auto-run)
  void resetTimers() {
    setState(() {
      _ended = false;
      _paused = true; // ✅ reset -> paused
      _whiteLeft = _whiteBase;
      _blackLeft = _blackBase;
    });
  }

  /// Pause/resume (true = pause)
  void togglePause(bool paused) {
    setState(() {
      _paused = paused;
    });
  }

  /// Backward compatible: set both base times to the same value, inc unchanged.
  void setInitialTime(Duration t) {
    setTimeControls(
      whiteBase: t,
      blackBase: t,
      whiteIncrementSeconds: _whiteInc,
      blackIncrementSeconds: _blackInc,
      reset: true,
    );
  }

  /// New: set base + increments (optionally reset clocks)
  void setTimeControls({
    required Duration whiteBase,
    required Duration blackBase,
    required int whiteIncrementSeconds,
    required int blackIncrementSeconds,
    bool reset = true,
  }) {
    setState(() {
      _whiteBase = whiteBase;
      _blackBase = blackBase;
      _whiteInc = whiteIncrementSeconds;
      _blackInc = blackIncrementSeconds;

      if (reset) {
        _ended = false;
        _paused = true; // ✅ after editing, stay paused until user starts
        _whiteLeft = _whiteBase;
        _blackLeft = _blackBase;
      }
    });
  }

  /// Force which side is running (useful when BLE provides the truth)
  void switchTurn(bool whiteToMove) {
    if (_ended) return;
    setState(() => _runningWhite = whiteToMove);
    widget.onTurnChanged(_runningWhite);
  }

  // ─────────────────────────────────────────────
  // Internal ticking
  // ─────────────────────────────────────────────

  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      if (_paused || _ended) return;

      setState(() {
        if (_runningWhite) {
          _whiteLeft -= const Duration(milliseconds: 100);
          if (_whiteLeft <= Duration.zero) {
            _whiteLeft = Duration.zero;
            _endByTimeout();
          }
        } else {
          _blackLeft -= const Duration(milliseconds: 100);
          if (_blackLeft <= Duration.zero) {
            _blackLeft = Duration.zero;
            _endByTimeout();
          }
        }
      });
    });
  }

  void _endByTimeout() {
    if (_ended) return;
    _ended = true;
    _paused = true;
    widget.onTimeout();
  }

  // ─────────────────────────────────────────────
  // Turn switching + increment + start-on-tap
  // ─────────────────────────────────────────────

  void _onTapClock() {
    if (_ended) return;

    // ✅ If paused: just start (no switch, no increment)
    if (_paused) {
      setState(() => _paused = false);
      return;
    }

    // Fischer increment: add increment to the player who JUST moved
    // i.e. the one whose clock was running before switch.
    setState(() {
      if (_runningWhite) {
        if (_whiteInc > 0) _whiteLeft += Duration(seconds: _whiteInc);
      } else {
        if (_blackInc > 0) _blackLeft += Duration(seconds: _blackInc);
      }

      _runningWhite = !_runningWhite;
    });

    widget.onTurnChanged(_runningWhite);
  }

  // ─────────────────────────────────────────────
  // UI
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // top = black, bottom = white (like your screenshot)
    final topIsRunning = !_runningWhite;
    final bottomIsRunning = _runningWhite;

    return Column(
      children: [
        Expanded(
          child: _ClockHalf(
            rotate: widget.rotateTop,
            active: topIsRunning && !_paused && !_ended,
            paused: _paused || _ended,
            time: _blackLeft,
            barAnim: _barAnim,
            onTap: _onTapClock,
          ),
        ),
        Expanded(
          child: _ClockHalf(
            rotate: false,
            active: bottomIsRunning && !_paused && !_ended,
            paused: _paused || _ended,
            time: _whiteLeft,
            barAnim: _barAnim,
            onTap: _onTapClock,
          ),
        ),
      ],
    );
  }
}

class _ClockHalf extends StatelessWidget {
  final bool rotate;
  final bool active;
  final bool paused;
  final Duration time;
  final AnimationController barAnim;
  final VoidCallback onTap;

  const _ClockHalf({
    required this.rotate,
    required this.active,
    required this.paused,
    required this.time,
    required this.barAnim,
    required this.onTap,
  });

  String _format(Duration d) {
    final totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = (totalSeconds ~/ 60).toString().padLeft(1, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Active: green background with white text
    // Paused: grey background with black text
    final bg = active ? const Color(0xFF6FA84C) : const Color(0xFF8F8F8F);
    final fg = active ? Colors.white : Colors.black;

    final content = InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        color: bg,
        child: Stack(
          children: [
            // Animated moving bar at the bottom (only when active)
            if (active)
              Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  height: 10,
                  width: double.infinity,
                  child: AnimatedBuilder(
                    animation: barAnim,
                    builder: (context, _) {
                      final t = barAnim.value; // 0..1
                      return CustomPaint(
                        painter: _MovingBarPainter(phase: t),
                      );
                    },
                  ),
                ),
              ),
            Center(
              child: Text(
                _format(time),
                style: TextStyle(
                  color: fg,
                  fontSize: 72,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!rotate) return content;

    return Transform.rotate(
      angle: math.pi,
      child: content,
    );
  }
}

class _MovingBarPainter extends CustomPainter {
  final double phase; // 0..1
  _MovingBarPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    // Base darker bar
    final basePaint = Paint()..color = const Color(0xFF5F9341);
    canvas.drawRect(Offset.zero & size, basePaint);

    // Moving stripe
    final stripeWidth = size.width * 0.25;
    final x = (size.width + stripeWidth) * phase - stripeWidth;

    final stripePaint = Paint()..color = const Color(0xFF4F7F35).withOpacity(0.9);
    canvas.drawRect(Rect.fromLTWH(x, 0, stripeWidth, size.height), stripePaint);

    // Subtle highlight
    final highlightPaint = Paint()..color = Colors.white.withOpacity(0.15);
    canvas.drawRect(
      Rect.fromLTWH(x + stripeWidth * 0.6, 0, stripeWidth * 0.12, size.height),
      highlightPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MovingBarPainter oldDelegate) {
    return oldDelegate.phase != phase;
  }
}
