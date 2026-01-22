import 'package:chess/chess.dart' as chess;

class ChessGame {
  final chess.Chess _game = chess.Chess();

  bool makeMove(String from, String to) {
    final move = _game.move({
      'from': from,
      'to': to,
      'promotion': 'q',
    });
    return move != null;
  }

  bool get isWhiteTurn => _game.turn == chess.Color.WHITE;

  String get pgn => _game.pgn();

  bool get isGameOver => _game.game_over;
}