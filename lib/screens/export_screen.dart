import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// ─────────────────────────────────────────────
/// DEV ONLY — FAKE PGN (SAFE TO DELETE LATER)
/// ─────────────────────────────────────────────
const String kFakePgnForDev = '''
[Event "rated bullet game"]
[Site "https://lichess.org/0dzkEW2H"]
[Date "2026.01.20"]
[Round "-"]
[White "shurtugal"]
[Black "camillek"]
[Result "0-1"]
[Variant "Standard"]
[TimeControl "120+1"]

1. e4 c6 2. Nf3 d5 3. exd5 cxd5 4. Bb5+ Nc6
5. Ne5 Bd7 6. Nxd7 Qxd7 7. O-O Nf6 8. Qf3 e6
9. Nc3 a6 10. Ba4 Bd6 11. d3 Rc8 12. Bg5 Be7
13. Rfe1 O-O 14. b4?? b5 15. Nxb5 axb5
16. Bxb5 Qc7 17. a4?! Nd4 18. Qd1 Nxb5
19. axb5 Qb6 20. d4 Qxb5 21. Qf3 Qxb4
22. Ra7?? Qxe1# 0-1
''';

class ExportScreen extends StatelessWidget {
  final String pgn;

  /// DEV flag — set to false when BLE board is connected
  final bool useFakePgn;

  const ExportScreen({
    super.key,
    required this.pgn,
    this.useFakePgn = true,
  });

  String get effectivePgn =>
      useFakePgn ? kFakePgnForDev.trim() : pgn.trim();

  /// Conservative limit to avoid URL-length issues
  static const int _maxPgnCharsForUrl = 1500;

  // ─────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────
  Future<void> _copyPgn(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: effectivePgn));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PGN copied to clipboard')),
    );
  }

  Future<void> _openInAppWebView({
    required BuildContext context,
    required Uri uri,
    required String label,
    required bool prefilled,
  }) async {
    // Always copy as fallback
    await Clipboard.setData(ClipboardData(text: effectivePgn));

    await launchUrl(
      uri,
      mode: LaunchMode.inAppWebView,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          prefilled
              ? '$label opened (PGN preloaded)'
              : '$label opened — paste PGN (already copied)',
        ),
      ),
    );
  }

  Future<void> _openExternalApp({
    required BuildContext context,
    required Uri uri,
    required String label,
  }) async {
    await Clipboard.setData(ClipboardData(text: effectivePgn));

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label opened — paste PGN')),
    );
  }

  // ─────────────────────────────────────────────
  // Chess.com
  // ─────────────────────────────────────────────
  Future<void> _openChessComWeb(BuildContext context) async {
    final bool prefilled = effectivePgn.length <= _maxPgnCharsForUrl;

    final Uri uri = prefilled
        ? Uri.parse('https://www.chess.com/analysis').replace(
            queryParameters: <String, String>{
              'pgn': effectivePgn,
            },
          )
        : Uri.parse('https://www.chess.com/analysis');

    await _openInAppWebView(
      context: context,
      uri: uri,
      label: 'Chess.com',
      prefilled: prefilled,
    );
  }

  Future<void> _openChessComApp(BuildContext context) async {
    await _openExternalApp(
      context: context,
      uri: Uri.parse('https://www.chess.com/analysis'),
      label: 'Chess.com app',
    );
  }

  // ─────────────────────────────────────────────
  // Lichess
  // ─────────────────────────────────────────────
  Future<void> _openLichessWeb(BuildContext context) async {
    final bool prefilled = effectivePgn.length <= _maxPgnCharsForUrl;

    final Uri uri = prefilled
        ? Uri.parse('https://lichess.org/analysis').replace(
            queryParameters: <String, String>{
              'pgn': effectivePgn,
            },
          )
        : Uri.parse('https://lichess.org/analysis');

    await _openInAppWebView(
      context: context,
      uri: uri,
      label: 'Lichess',
      prefilled: prefilled,
    );
  }

  Future<void> _openLichessApp(BuildContext context) async {
    // Best-effort: may open app or browser depending on Android settings
    await Clipboard.setData(ClipboardData(text: effectivePgn));

    final Uri uri = Uri.parse('https://lichess.org/analysis');

    final bool canOpen = await canLaunchUrl(uri);
    if (canOpen) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (ok) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lichess opened (app if available) — PGN copied'),
          ),
        );
        return;
      }
    }

    // Fallback → web in-app
    await launchUrl(uri, mode: LaunchMode.inAppWebView);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Lichess web opened — PGN copied'),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // UI
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Game Export'),
        backgroundColor: Colors.black,
      ),
      backgroundColor: Colors.black,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // COPY BUTTON
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy PGN to clipboard'),
                onPressed: () => _copyPgn(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3A3A3A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 4 ACTION BUTTONS
            _ExportButton(
              iconPath: 'assets/icons/chesscom.png',
              text: 'Open in browser',
              onTap: () => _openChessComWeb(context),
            ),
            const SizedBox(height: 12),
            _ExportButton(
              iconPath: 'assets/icons/chesscom.png',
              text: 'Open in App',
              onTap: () => _openChessComApp(context),
            ),
            const SizedBox(height: 12),
            _ExportButton(
              iconPath: 'assets/icons/lichess.png',
              text: 'Open in browser',
              onTap: () => _openLichessWeb(context),
            ),
            const SizedBox(height: 12),
            _ExportButton(
              iconPath: 'assets/icons/lichess.png',
              text: 'Open in App',
              onTap: () => _openLichessApp(context),
            ),

            if (useFakePgn) ...[
              const SizedBox(height: 12),
              const Text(
                'DEV MODE — using fake PGN',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// ─────────────────────────────────────────────
/// Reusable button widget
/// ─────────────────────────────────────────────
class _ExportButton extends StatelessWidget {
  final String iconPath;
  final String text;
  final VoidCallback onTap;

  const _ExportButton({
    required this.iconPath,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            Image.asset(
              iconPath,
              width: 28,
              height: 28,
            ),
            const SizedBox(width: 16),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
