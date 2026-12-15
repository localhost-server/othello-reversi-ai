import 'dart:ffi' as ffi;
import 'dart:io';

import 'engine_backend.dart';
import 'othello_types.dart';

final class _OeSearchResult extends ffi.Struct {
  @ffi.Int32()
  external int bestMove;
  @ffi.Int32()
  external int scoreCp;
  @ffi.Int32()
  external int exactDiff;
  @ffi.Int32()
  external int isExact;
  @ffi.Int32()
  external int depthReached;
  @ffi.Int64()
  external int nodesSearched;
}

typedef _LegalMovesC = ffi.Uint64 Function(ffi.Uint64 me, ffi.Uint64 opp);
typedef _LegalMovesDart = int Function(int me, int opp);

typedef _ApplyMoveC = ffi.Uint64 Function(
  ffi.Uint64 me,
  ffi.Uint64 opp,
  ffi.Int32 move,
  ffi.Pointer<ffi.Uint64> outMe,
  ffi.Pointer<ffi.Uint64> outOpp,
);
typedef _ApplyMoveDart = int Function(
  int me,
  int opp,
  int move,
  ffi.Pointer<ffi.Uint64> outMe,
  ffi.Pointer<ffi.Uint64> outOpp,
);

typedef _EvalC = ffi.Int32 Function(
  ffi.Uint64 black,
  ffi.Uint64 white,
  ffi.Int32 turn,
);
typedef _EvalDart = int Function(int black, int white, int turn);

typedef _SearchC = _OeSearchResult Function(
  ffi.Uint64 black,
  ffi.Uint64 white,
  ffi.Int32 turn,
  ffi.Int32 level,
  ffi.Int32 maxTimeMs,
);
typedef _SearchDart = _OeSearchResult Function(
  int black,
  int white,
  int turn,
  int level,
  int maxTimeMs,
);

typedef _AnalyzeC = ffi.Int32 Function(
  ffi.Uint64 black,
  ffi.Uint64 white,
  ffi.Int32 turn,
  ffi.Int32 depth,
  ffi.Pointer<ffi.Int32> outScores64,
);
typedef _AnalyzeDart = int Function(
  int black,
  int white,
  int turn,
  int depth,
  ffi.Pointer<ffi.Int32> outScores64,
);

typedef _XotC = ffi.Int32 Function(
  ffi.Uint64 seed,
  ffi.Int32 plies,
  ffi.Pointer<ffi.Uint64> outBlack,
  ffi.Pointer<ffi.Uint64> outWhite,
  ffi.Pointer<ffi.Int32> outTurn,
  ffi.Pointer<ffi.Int32> outMoves,
  ffi.Pointer<ffi.Int32> outLen,
);
typedef _XotDart = int Function(
  int seed,
  int plies,
  ffi.Pointer<ffi.Uint64> outBlack,
  ffi.Pointer<ffi.Uint64> outWhite,
  ffi.Pointer<ffi.Int32> outTurn,
  ffi.Pointer<ffi.Int32> outMoves,
  ffi.Pointer<ffi.Int32> outLen,
);

typedef _ClearC = ffi.Void Function();
typedef _ClearDart = void Function();
typedef _SearchGenC = ffi.Uint64 Function();
typedef _SearchGenDart = int Function();

// Simple bump allocator over a tiny native buffer via DynamicLibrary? No, we can
// use ffi.Pointer.fromAddress? Better: pure dart doesn't ship pkg:ffi by default,
// so let's check if we need pkg:ffi or can use ffi.NativeCallable/calloc!
// Wait: let's add `ffi` package or use C `malloc`/`free` directly from process!
typedef _MallocC = ffi.Pointer<ffi.Void> Function(ffi.Size size);
typedef _MallocDart = ffi.Pointer<ffi.Void> Function(int size);
typedef _FreeC = ffi.Void Function(ffi.Pointer<ffi.Void> ptr);
typedef _FreeDart = void Function(ffi.Pointer<ffi.Void> ptr);

class RustFfiOthelloEngine implements OthelloEngine {
  RustFfiOthelloEngine._(ffi.DynamicLibrary lib)
      : _legalMoves = lib.lookupFunction<_LegalMovesC, _LegalMovesDart>('oe_legal_moves'),
        _applyMove = lib.lookupFunction<_ApplyMoveC, _ApplyMoveDart>('oe_apply_move'),
        _evaluate = lib.lookupFunction<_EvalC, _EvalDart>('oe_evaluate_heuristic'),
        _search = lib.lookupFunction<_SearchC, _SearchDart>('oe_search'),
        _analyze = lib.lookupFunction<_AnalyzeC, _AnalyzeDart>('oe_analyze_moves'),
        _generateXot = lib.lookupFunction<_XotC, _XotDart>('oe_generate_xot'),
        _clearTt = lib.lookupFunction<_ClearC, _ClearDart>('oe_clear_tt'),
        _cancelSearches = lib.lookupFunction<_ClearC, _ClearDart>('oe_cancel_searches'),
        _searchGen = lib.lookupFunction<_SearchGenC, _SearchGenDart>('oe_search_gen'),
        _malloc = ffi.DynamicLibrary.process().lookupFunction<_MallocC, _MallocDart>('malloc'),
        _free = ffi.DynamicLibrary.process().lookupFunction<_FreeC, _FreeDart>('free');

  final _LegalMovesDart _legalMoves;
  final _ApplyMoveDart _applyMove;
  final _EvalDart _evaluate;
  final _SearchDart _search;
  final _AnalyzeDart _analyze;
  final _XotDart _generateXot;
  final _ClearDart _clearTt;
  final _ClearDart _cancelSearches;
  final _SearchGenDart _searchGen;
  final _MallocDart _malloc;
  final _FreeDart _free;

  static ffi.DynamicLibrary? _tryOpen() {
    final candidates = [
      'libothello_engine.so',
      '${Directory.current.path}/libothello_engine.so',
      '/home/bro/othello_pro/rust_engine/target/release/libothello_engine.so',
      '/home/bro/othello_pro/rust_engine/target/debug/libothello_engine.so',
    ];
    for (final path in candidates) {
      try {
        return ffi.DynamicLibrary.open(path);
      } catch (_) {}
    }
    return null;
  }

  static int _toI64(BigInt b) => b.toSigned(64).toInt();
  static BigInt _fromI64(int v) => BigInt.from(v).toUnsigned(64);

  @override
  String get backendName => 'Rust Native FFI (libothello_engine.so)';

  @override
  BigInt legalMoves(BigInt me, BigInt opp) =>
      _fromI64(_legalMoves(_toI64(me), _toI64(opp)));

  @override
  ({BigInt flips, BigInt nextMe, BigInt nextOpp}) applyMove(
    BigInt me,
    BigInt opp,
    int sq,
  ) {
    final pMe = _malloc(8).cast<ffi.Uint64>();
    final pOpp = _malloc(8).cast<ffi.Uint64>();
    try {
      pMe.value = _toI64(me);
      pOpp.value = _toI64(opp);
      final flips = _fromI64(_applyMove(_toI64(me), _toI64(opp), sq, pMe, pOpp));
      return (
        flips: flips,
        nextMe: _fromI64(pMe.value),
        nextOpp: _fromI64(pOpp.value),
      );
    } finally {
      _free(pMe.cast());
      _free(pOpp.cast());
    }
  }

  @override
  int evaluateHeuristic(BigInt black, BigInt white, PlayerColor turn) =>
      _evaluate(_toI64(black), _toI64(white), turn.code);

  @override
  EngineSearchResult search(
    BigInt black,
    BigInt white,
    PlayerColor turn,
    int level, {
    int maxTimeMs = 400,
  }) {
    final r = _search(_toI64(black), _toI64(white), turn.code, level, maxTimeMs);
    return EngineSearchResult(
      bestMove: r.bestMove,
      scoreCp: r.scoreCp,
      exactDiff: r.exactDiff,
      isExact: r.isExact != 0,
      depthReached: r.depthReached,
      nodesSearched: r.nodesSearched,
    );
  }

  @override
  Map<int, int> analyzeMoves(
    BigInt black,
    BigInt white,
    PlayerColor turn, {
    int depth = 4,
  }) {
    final pScores = _malloc(64 * 4).cast<ffi.Int32>();
    try {
      _analyze(_toI64(black), _toI64(white), turn.code, depth, pScores);
      final out = <int, int>{};
      for (var sq = 0; sq < 64; sq++) {
        final v = pScores[sq];
        if (v > -2147483640) {
          out[sq] = v;
        }
      }
      return out;
    } finally {
      _free(pScores.cast());
    }
  }

  @override
  XotOpening generateXot({int seed = 0, int plies = 8}) {
    final pB = _malloc(8).cast<ffi.Uint64>();
    final pW = _malloc(8).cast<ffi.Uint64>();
    final pTurn = _malloc(4).cast<ffi.Int32>();
    final pLen = _malloc(4).cast<ffi.Int32>();
    final pMoves = _malloc(16 * 4).cast<ffi.Int32>();
    try {
      final s = seed == 0 ? DateTime.now().microsecondsSinceEpoch : seed;
      final ok = _generateXot(s, plies, pB, pW, pTurn, pMoves, pLen);
      if (ok == 0) {
        throw StateError('Native Rust engine failed to generate XOT opening');
      }
      final len = pLen.value;
      final moves = <int>[for (var i = 0; i < len; i++) pMoves[i]];
      return XotOpening(
        black: _fromI64(pB.value),
        white: _fromI64(pW.value),
        turn: pTurn.value == 0 ? PlayerColor.black : PlayerColor.white,
        moves: moves,
      );
    } finally {
      _free(pB.cast());
      _free(pW.cast());
      _free(pTurn.cast());
      _free(pLen.cast());
      _free(pMoves.cast());
    }
  }

  @override
  void clearTable() => _clearTt();

  @override
  void cancelSearches() => _cancelSearches();

  @override
  int searchGen() => _searchGen();
}

OthelloEngine createOthelloEngine() {
  final lib = RustFfiOthelloEngine._tryOpen();
  if (lib != null) {
    return RustFfiOthelloEngine._(lib);
  }
  throw StateError(
    'Failed to load native Rust engine (libothello_engine.so). '
    'Ensure the Android aarch64-linux-android library is bundled in jniLibs/arm64-v8a.',
  );
}
