import 'dart:math';

import 'engine_backend.dart';
import 'othello_types.dart';

class PureDartOthelloEngine implements OthelloEngine {
  static const List<int> _posWeights = [
    120, -25, 20, 5, 5, 20, -25, 120,
    -25, -45, -5, -5, -5, -5, -45, -25,
    20, -5, 15, 3, 3, 15, -5, 20,
    5, -5, 3, 3, 3, 3, -5, 5,
    5, -5, 3, 3, 3, 3, -5, 5,
    20, -5, 15, 3, 3, 15, -5, 20,
    -25, -45, -5, -5, -5, -5, -45, -25,
    120, -25, 20, 5, 5, 20, -25, 120,
  ];

  static const List<(int, int)> _dirs = [
    (0, 1),
    (0, -1),
    (1, 0),
    (-1, 0),
    (1, 1),
    (1, -1),
    (-1, 1),
    (-1, -1),
  ];

  static const int _inf = 10000000;
  static const int _exactWinBase = 500000;

  @override
  String get backendName => 'Pure Dart Fallback';

  BigInt _flipsFor(BigInt me, BigInt opp, int sq) {
    if (sq < 0 || sq >= 64) return BigInt.zero;
    if (hasBit(me | opp, sq)) return BigInt.zero;
    final r0 = sq ~/ 8;
    final c0 = sq % 8;
    var total = BigInt.zero;
    for (final (dr, dc) in _dirs) {
      var r = r0 + dr;
      var c = c0 + dc;
      var line = BigInt.zero;
      while (r >= 0 && r < 8 && c >= 0 && c < 8) {
        final idx = r * 8 + c;
        if (hasBit(opp, idx)) {
          line |= bitAt(idx);
        } else if (hasBit(me, idx)) {
          total |= line;
          break;
        } else {
          break;
        }
        r += dr;
        c += dc;
      }
    }
    return total;
  }

  @override
  BigInt legalMoves(BigInt me, BigInt opp) {
    var mask = BigInt.zero;
    final occ = me | opp;
    for (var sq = 0; sq < 64; sq++) {
      if (!hasBit(occ, sq) && _flipsFor(me, opp, sq) != BigInt.zero) {
        mask |= bitAt(sq);
      }
    }
    return mask;
  }

  @override
  ({BigInt flips, BigInt nextMe, BigInt nextOpp}) applyMove(
    BigInt me,
    BigInt opp,
    int sq,
  ) {
    final flips = _flipsFor(me, opp, sq);
    if (flips == BigInt.zero) {
      return (flips: BigInt.zero, nextMe: me, nextOpp: opp);
    }
    return (
      flips: flips,
      nextMe: me | bitAt(sq) | flips,
      nextOpp: opp ^ flips,
    );
  }

  int _evalPos(BigInt me, BigInt opp) {
    final myM = popCount64(legalMoves(me, opp));
    final oppM = popCount64(legalMoves(opp, me));
    if (myM == 0 && oppM == 0) {
      final diff = popCount64(me) - popCount64(opp);
      if (diff > 0) return _exactWinBase + diff * 1000;
      if (diff < 0) return -_exactWinBase + diff * 1000;
      return 0;
    }
    var pos = 0;
    var corners = 0;
    for (var sq = 0; sq < 64; sq++) {
      if (hasBit(me, sq)) {
        pos += _posWeights[sq];
        if (sq == 0 || sq == 7 || sq == 56 || sq == 63) corners++;
      } else if (hasBit(opp, sq)) {
        pos -= _posWeights[sq];
        if (sq == 0 || sq == 7 || sq == 56 || sq == 63) corners--;
      }
    }
    return corners * 450 + (myM - oppM) * 24 + pos * 3;
  }

  @override
  int evaluateHeuristic(BigInt black, BigInt white, PlayerColor turn) {
    return turn == PlayerColor.black
        ? _evalPos(black, white)
        : _evalPos(white, black);
  }

  List<int> _moveList(BigInt mask) {
    final list = <int>[];
    for (var sq = 0; sq < 64; sq++) {
      if (hasBit(mask, sq)) list.add(sq);
    }
    list.sort((a, b) => _posWeights[b].compareTo(_posWeights[a]));
    return list;
  }

  int _negamax(BigInt me, BigInt opp, int depth, int alpha, int beta, List<int> nodes) {
    nodes[0]++;
    if (depth <= 0) return _evalPos(me, opp);
    final moves = legalMoves(me, opp);
    if (moves == BigInt.zero) {
      if (legalMoves(opp, me) == BigInt.zero) {
        final diff = popCount64(me) - popCount64(opp);
        if (diff > 0) return _exactWinBase + diff * 1000;
        if (diff < 0) return -_exactWinBase + diff * 1000;
        return 0;
      }
      return -_negamax(opp, me, depth, -beta, -alpha, nodes);
    }
    var best = -_inf;
    var a = alpha;
    for (final sq in _moveList(moves)) {
      final res = applyMove(me, opp, sq);
      final v = -_negamax(res.nextOpp, res.nextMe, depth - 1, -beta, -a, nodes);
      if (v > best) best = v;
      if (v > a) a = v;
      if (a >= beta) break;
    }
    return best;
  }

  @override
  EngineSearchResult search(
    BigInt black,
    BigInt white,
    PlayerColor turn,
    int level, {
    int maxTimeMs = 400,
  }) {
    final me = turn == PlayerColor.black ? black : white;
    final opp = turn == PlayerColor.black ? white : black;
    final moves = _moveList(legalMoves(me, opp));
    if (moves.isEmpty) {
      return EngineSearchResult(
        bestMove: -1,
        scoreCp: _evalPos(me, opp),
        exactDiff: 0,
        isExact: false,
        depthReached: 0,
        nodesSearched: 1,
      );
    }
    if (level <= 1) {
      var bestSq = moves.first;
      var bestFlips = -1;
      for (final sq in moves) {
        final fl = popCount64(_flipsFor(me, opp, sq));
        if (fl > bestFlips) {
          bestFlips = fl;
          bestSq = sq;
        }
      }
      return EngineSearchResult(
        bestMove: bestSq,
        scoreCp: bestFlips * 20,
        exactDiff: 0,
        isExact: false,
        depthReached: 1,
        nodesSearched: moves.length,
      );
    }

    final depth = switch (level) {
      2 => 1,
      3 => 2,
      4 => 3,
      5 => 4,
      6 => 5,
      _ => 6,
    };
    final nodes = [0];
    var bestSq = moves.first;
    var bestVal = -_inf;
    var alpha = -_inf;
    for (final sq in moves) {
      final res = applyMove(me, opp, sq);
      final v = -_negamax(res.nextOpp, res.nextMe, depth - 1, -_inf, -alpha, nodes);
      if (v > bestVal) {
        bestVal = v;
        bestSq = sq;
      }
      if (v > alpha) alpha = v;
    }
    final isExact = bestVal.abs() >= _exactWinBase;
    final exactDiff = !isExact
        ? 0
        : (bestVal > 0
            ? (bestVal - _exactWinBase) ~/ 1000
            : (bestVal + _exactWinBase) ~/ 1000);
    return EngineSearchResult(
      bestMove: bestSq,
      scoreCp: bestVal,
      exactDiff: exactDiff,
      isExact: isExact,
      depthReached: depth,
      nodesSearched: nodes[0],
    );
  }

  @override
  Map<int, int> analyzeMoves(
    BigInt black,
    BigInt white,
    PlayerColor turn, {
    int depth = 4,
  }) {
    final me = turn == PlayerColor.black ? black : white;
    final opp = turn == PlayerColor.black ? white : black;
    final moves = _moveList(legalMoves(me, opp));
    final out = <int, int>{};
    final nodes = [0];
    final d = depth.clamp(1, 5);
    for (final sq in moves) {
      final res = applyMove(me, opp, sq);
      out[sq] = -_negamax(res.nextOpp, res.nextMe, d - 1, -_inf, _inf, nodes);
    }
    return out;
  }

  @override
  XotOpening generateXot({int seed = 0, int plies = 8}) {
    final rng = Random(seed == 0 ? DateTime.now().microsecondsSinceEpoch : seed);
    var black = kInitialBlack;
    var white = kInitialWhite;
    var turn = PlayerColor.black;
    final recorded = <int>[];
    for (var i = 0; i < plies; i++) {
      final me = turn == PlayerColor.black ? black : white;
      final opp = turn == PlayerColor.black ? white : black;
      final moves = _moveList(legalMoves(me, opp));
      if (moves.isEmpty) break;
      final nonX = moves.where((m) => m != 9 && m != 14 && m != 49 && m != 54).toList();
      final pool = nonX.isNotEmpty ? nonX : moves;
      final sq = pool[rng.nextInt(pool.length)];
      final res = applyMove(me, opp, sq);
      if (turn == PlayerColor.black) {
        black = res.nextMe;
        white = res.nextOpp;
      } else {
        white = res.nextMe;
        black = res.nextOpp;
      }
      recorded.add(sq);
      turn = turn.opposite;
    }
    return XotOpening(black: black, white: white, turn: turn, moves: recorded);
  }

  @override
  void clearTable() {}

  @override
  void cancelSearches() {}

  @override
  int searchGen() => 0;
}

OthelloEngine createOthelloEngine() => PureDartOthelloEngine();
