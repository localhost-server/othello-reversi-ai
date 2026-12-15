import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/engine.dart';
import '../../theme/app_theme_store.dart';
import '../../theme/compute_boost.dart';
import '../../theme/sound_effects.dart';
import '../widgets/accuracy_chart.dart';
import '../widgets/opening_fx_overlay.dart';
import '../widgets/othello_board.dart';

enum MatchMode { vsCpu, passAndPlay, online }

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.engine,
    required this.mode,
    required this.format,
    this.cpuLevel = 7,
    this.humanColor = PlayerColor.black,
    this.timeControl = const TimeControl(),
    this.initialOnlineState,
    this.onOnlineMove,
    this.onOnlineResign,
    this.passHoldDuration = const Duration(seconds: 1),
    this.cpuMoveDelay = const Duration(milliseconds: 750),
    this.initialBlack,
    this.initialWhite,
    this.initialTurn,
  });

  final OthelloEngine engine;
  final MatchMode mode;
  final GameFormat format;
  final int cpuLevel;
  final PlayerColor humanColor;
  final TimeControl timeControl;
  final Map<String, dynamic>? initialOnlineState;
  final ValueChanged<int>? onOnlineMove;
  final VoidCallback? onOnlineResign;
  final Duration passHoldDuration;
  final Duration cpuMoveDelay;
  final BigInt? initialBlack;
  final BigInt? initialWhite;
  final PlayerColor? initialTurn;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late BigInt _black;
  late BigInt _white;
  late PlayerColor _turn;
  late int _blackTimeMs;
  late int _whiteTimeMs;
  int? _lastMove;
  bool _finished = false;
  bool _resigned = false;
  PlayerColor? _resignWinner;
  bool _cpuThinking = false;
  bool _holdingPass = false;
  bool _holdingFx = false;
  bool _appInBackground = false;
  String? _passBanner;
  bool _showHeatmap = false;
  bool _showEvalBar = true;
  bool _omniAssistEnabled = true;
  int? _assistMoveSq;
  int _evalBlackCp = 0;
  int? _bestHintSq;
  Map<int, int>? _moveScores;
  String _statusNote = '';
  int _matchGeneration = 0;
  int _analysisGeneration = 0;
  OthelloOpening? _activeOpening;
  OthelloOpening? _openingFx;
  int _openingFxSerial = 0;
  int _openingFxDelayMs = 0;
  bool _precachedOpenings = false;

  final List<({BigInt black, BigInt white, PlayerColor turn, int? lastMove})> _snapshots = [];
  final List<MoveHistoryEntry> _history = [];
  int? _reviewIndex;
  Timer? _clockTimer;
  Timer? _passTimer;
  Timer? _fxHoldTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resetGame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precachedOpenings) {
      _precachedOpenings = true;
      for (final kind in OpeningVisualKind.values) {
        final sample = kOthelloOpenings.cast<OthelloOpening?>().firstWhere(
              (o) => o?.visual == kind && o?.emblemAsset != null,
              orElse: () => null,
            );
        if (sample?.emblemAsset != null) {
          precacheImage(AssetImage(sample!.emblemAsset!), context);
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInBackground = state != AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _passTimer?.cancel();
    _fxHoldTimer?.cancel();
    super.dispose();
  }

  void _resetGame() {
    _clockTimer?.cancel();
    _passTimer?.cancel();
    _fxHoldTimer?.cancel();
    _matchGeneration++;
    _cpuThinking = false;
    _holdingPass = false;
    _holdingFx = false;
    _passBanner = null;
    _history.clear();
    _snapshots.clear();
    _reviewIndex = null;
    _finished = false;
    _resigned = false;
    _resignWinner = null;
    _showHeatmap = false;
    _bestHintSq = null;
    _assistMoveSq = null;
    _moveScores = null;
    _activeOpening = null;
    _openingFx = null;
    _blackTimeMs = widget.format == GameFormat.blitz1m
        ? 60000
        : widget.timeControl.baseMs;
    _whiteTimeMs = _blackTimeMs;

    if (widget.initialBlack != null && widget.initialWhite != null) {
      _black = widget.initialBlack!;
      _white = widget.initialWhite!;
      _turn = widget.initialTurn ?? PlayerColor.black;
      _lastMove = null;
      _statusNote = '';
    } else if (widget.format == GameFormat.xot) {
      final xot = widget.engine.generateXot(
        seed: DateTime.now().microsecondsSinceEpoch,
        plies: 8,
      );
      _black = xot.black;
      _white = xot.white;
      _turn = xot.turn;
      _lastMove = xot.moves.isNotEmpty ? xot.moves.last : null;
      _statusNote = 'XOT balanced start (${xot.moves.map(squareName).join(" ")})';
    } else {
      _black = kInitialBlack;
      _white = kInitialWhite;
      _turn = PlayerColor.black;
      _lastMove = null;
      _statusNote = '';
    }

    _snapshots.add((
      black: _black,
      white: _white,
      turn: _turn,
      lastMove: _lastMove,
    ));
    _updateEval();
    _startClock();
    _maybeTriggerCpu();
    _maybeComputeOmniAssist();
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_finished || _holdingPass || _holdingFx || _appInBackground || !mounted) {
        return;
      }
      setState(() {
        if (_turn == PlayerColor.black) {
          _blackTimeMs = (_blackTimeMs - 250).clamp(0, 3600000);
          if (_blackTimeMs == 0) {
            _finished = true;
            _resignWinner = PlayerColor.white;
            _statusNote = 'Black ran out of time';
            _clockTimer?.cancel();
          }
        } else {
          _whiteTimeMs = (_whiteTimeMs - 250).clamp(0, 3600000);
          if (_whiteTimeMs == 0) {
            _finished = true;
            _resignWinner = PlayerColor.black;
            _statusNote = 'White ran out of time';
            _clockTimer?.cancel();
          }
        }
      });
    });
  }

  void _updateEval() {
    final raw = widget.engine.evaluateHeuristic(_black, _white, _turn);
    _evalBlackCp = _turn == PlayerColor.black ? raw : -raw;
  }

  bool get _timedOut => _finished && !_resigned && _resignWinner != null;

  bool get _canModifyHistory =>
      widget.mode != MatchMode.online &&
      !_timedOut &&
      !_cpuThinking &&
      !_holdingPass &&
      !_holdingFx &&
      _snapshots.length > 1;

  bool get _isHumanTurn {
    if (_cpuThinking || _holdingPass || _holdingFx || widget.mode == MatchMode.online) return false;
    if (_reviewIndex != null) {
      final snap = _snapshots[_reviewIndex!];
      if (widget.mode == MatchMode.passAndPlay) return true;
      return snap.turn == widget.humanColor;
    }
    if (_finished) return false;
    if (widget.mode == MatchMode.passAndPlay) return true;
    if (widget.mode == MatchMode.vsCpu) return _turn == widget.humanColor;
    return false;
  }

  void _resumeFromSnapshot(int targetIdx, {bool triggerCpu = true}) {
    final idx = targetIdx.clamp(0, _snapshots.length - 1);
    final snap = _snapshots[idx];
    _snapshots.removeRange(idx + 1, _snapshots.length);
    if (_history.length > idx) {
      _history.removeRange(idx, _history.length);
    }
    _black = snap.black;
    _white = snap.white;
    _turn = snap.turn;
    _lastMove = snap.lastMove;
    // Never rewind either player's clock on Undo — spent thinking time stays spent.
    _matchGeneration++;
    _cpuThinking = false;
    _passTimer?.cancel();
    _fxHoldTimer?.cancel();
    _holdingPass = false;
    _holdingFx = false;
    _passBanner = null;
    _finished = false;
    _resigned = false;
    _resignWinner = null;
    _reviewIndex = null;
    _moveScores = null;
    _bestHintSq = null;
    _assistMoveSq = null;
    _statusNote = '';
    _openingFx = null;
    _activeOpening = detectOpeningForSnapshots(widget.engine, _snapshots)?.opening;
    _updateEval();
    _startClock();
    if (triggerCpu) {
      _maybeTriggerCpu();
    }
    _maybeComputeOmniAssist();
  }

  void _undoMove() {
    if (!_canModifyHistory) return;
    if (_reviewIndex != null && _reviewIndex! < _snapshots.length - 1) {
      _resumeFromSnapshot(_reviewIndex!);
      return;
    }
    if (widget.mode == MatchMode.passAndPlay) {
      _resumeFromSnapshot(_snapshots.length - 2);
      return;
    }
    // In vsCpu, step back to the human player's most recent decision point
    for (var i = _snapshots.length - 2; i >= 0; i--) {
      if (_snapshots[i].turn == widget.humanColor) {
        _resumeFromSnapshot(i);
        return;
      }
    }
    _resumeFromSnapshot(0);
  }

  Future<void> _maybeTriggerCpu() async {
    if (widget.mode != MatchMode.vsCpu ||
        _finished ||
        _holdingPass ||
        _holdingFx ||
        _turn == widget.humanColor) {
      return;
    }
    final gen = _matchGeneration;
    setState(() {
      _cpuThinking = true;
    });

    final b = _black;
    final w = _white;
    final t = _turn;
    final profile = kCpuProfiles.firstWhere(
      (p) => p.level == widget.cpuLevel,
      orElse: () => kCpuProfiles.last,
    );
    final lvl = profile.engineLevel;
    final eng = widget.engine;

    final delayFuture = Future<void>.delayed(widget.cpuMoveDelay);
    final searchFuture = ComputeBoost.withBoost(
      () => compute(_runSearchIsolate, (
        black: b,
        white: w,
        turn: t,
        level: lvl,
        eng: eng,
      )),
    );

    final res = await searchFuture;
    await delayFuture;

    if (!mounted || _finished || gen != _matchGeneration) return;
    setState(() {
      _cpuThinking = false;
      if (res.bestMove >= 0) {
        _applySquare(res.bestMove, engineEval: res.scoreCp);
      }
    });
  }

  static int _exactToScore(int diff) {
    if (diff > 0) return 500000 + diff * 1000;
    if (diff < 0) return -500000 + diff * 1000;
    return 0;
  }

  static int _searchResultToScore(EngineSearchResult res) =>
      res.isExact ? _exactToScore(res.exactDiff) : res.scoreCp;

  Future<void> _maybeComputeOmniAssist() async {
    final wantAssist = _omniAssistEnabled && _isHumanTurn;
    final wantHeatmap = _showHeatmap;
    if ((!wantAssist && !wantHeatmap) ||
        _finished ||
        _holdingPass ||
        _holdingFx ||
        _cpuThinking ||
        widget.mode == MatchMode.online) {
      return;
    }
    final gen = _matchGeneration;
    final analysisGen = ++_analysisGeneration;
    final b = _black;
    final w = _white;
    final t = _turn;
    final me = t == PlayerColor.black ? b : w;
    final opp = t == PlayerColor.black ? w : b;
    final legalMask = widget.engine.legalMoves(me, opp);
    if (legalMask == BigInt.zero) return;

    // On Move 1 (standard 4-disc start), all 4 legal moves (D3, C4, E6, F5) are
    // 100% mathematically identical by 8-way symmetry — let the player pick freely!
    final isOpeningMove1 = b == kInitialBlack && w == kInitialWhite;
    if (isOpeningMove1 && !wantHeatmap) {
      if (mounted) {
        setState(() {
          _assistMoveSq = null;
        });
      }
      return;
    }

    // If only 1 forced move exists and heatmap isn't needed, highlight it instantly.
    if ((legalMask & (legalMask - BigInt.one)) == BigInt.zero && !wantHeatmap) {
      final onlySq = legalMask.bitLength - 1;
      if (mounted) {
        setState(() {
          _assistMoveSq = onlySq;
        });
      }
      return;
    }

    final deepMode = AppThemeStore.instance.deepAssistEnabled;
    final includeAssist = wantAssist && !isOpeningMove1;

    if (mounted) {
      setState(() {
        if (wantAssist) _assistMoveSq = null;
      });
    }

    // Stage 1: Fast unified Omni NNUE analysis (all-core Lazy SMP + shared Lock-Free TT).
    final fast = await ComputeBoost.withBoost(
      () => compute(_runUnifiedAnalysisIsolate, (
        black: b,
        white: w,
        turn: t,
        maxTimeMs: deepMode ? 280 : 650,
        includeAssist: includeAssist,
        includeHeatmap: wantHeatmap,
        heatmapDepth: wantHeatmap ? (deepMode ? 8 : 9) : 8,
      )),
    );

    if (!mounted || _finished || gen != _matchGeneration || analysisGen != _analysisGeneration) {
      return;
    }
    if (b != _black || w != _white || t != _turn) return;

    setState(() {
      if (_showHeatmap && fast.scores != null && fast.scores!.isNotEmpty) {
        _moveScores = fast.scores;
        _bestHintSq = fast.bestMove;
      }
      if (_omniAssistEnabled && !isOpeningMove1 && fast.bestMove != null && fast.bestMove! >= 0) {
        _assistMoveSq = fast.bestMove;
      }
      if (fast.bestScore != null) {
        _evalBlackCp = t == PlayerColor.black ? fast.bestScore! : -fast.bestScore!;
      }
    });

    // Stage 2: Full-strength 1800ms + guaranteed Depth-14+ All-Core Lazy SMP refinement
    // (skipped automatically when Stage 1 already proved an exact endgame win/draw/loss).
    final alreadyExact = (fast.search?.isExact ?? false) ||
        (fast.bestScore != null && fast.bestScore!.abs() >= 500000);
    if (!deepMode || alreadyExact || (!includeAssist && !_showHeatmap)) return;
    if (isOpeningMove1) return;

    final deep = await ComputeBoost.withBoost(
      () => compute(_runUnifiedAnalysisIsolate, (
        black: b,
        white: w,
        turn: t,
        maxTimeMs: 1800,
        includeAssist: includeAssist || _showHeatmap,
        includeHeatmap: _showHeatmap,
        heatmapDepth: 10,
      )),
    );

    if (!mounted || _finished || gen != _matchGeneration || analysisGen != _analysisGeneration) {
      return;
    }
    if (b != _black || w != _white || t != _turn) return;

    setState(() {
      if (_showHeatmap && deep.scores != null && deep.scores!.isNotEmpty) {
        _moveScores = deep.scores;
        _bestHintSq = deep.bestMove;
        // When heatmap is visible, always keep red AI Assistant locked to the
        // exact highest-scoring Omni move so numbers and highlight never conflict.
        if (_omniAssistEnabled && deep.bestMove != null && deep.bestMove! >= 0) {
          _assistMoveSq = deep.bestMove;
        }
      } else if (_omniAssistEnabled && deep.search != null) {
        final fastMove = fast.search?.bestMove ?? -1;
        final fastCp = fast.search?.scoreCp ?? -999999;
        final meaningfullyBetter = fastMove < 0 ||
            deep.search!.isExact ||
            deep.search!.scoreCp > fastCp + 15;
        if (deep.search!.bestMove >= 0 && meaningfullyBetter) {
          _assistMoveSq = deep.search!.bestMove;
        }
      }
      if (deep.bestScore != null) {
        _evalBlackCp = t == PlayerColor.black ? deep.bestScore! : -deep.bestScore!;
      }
    });
  }

  static ({
    EngineSearchResult? search,
    Map<int, int>? scores,
    int? bestMove,
    int? bestScore,
  }) _runUnifiedAnalysisIsolate(
    ({
      BigInt black,
      BigInt white,
      PlayerColor turn,
      int maxTimeMs,
      bool includeAssist,
      bool includeHeatmap,
      int heatmapDepth,
    }) args,
  ) {
    final e = createOthelloEngine();
    EngineSearchResult? search;
    if (args.includeAssist) {
      // Always powered by Omni (level 10) across 6-Core Lock-Free Lazy SMP
      search = e.search(args.black, args.white, args.turn, 10, maxTimeMs: args.maxTimeMs);
    }
    if (!args.includeHeatmap) {
      final sc = search != null ? _searchResultToScore(search) : null;
      return (
        search: search,
        scores: null,
        bestMove: search?.bestMove,
        bestScore: sc,
      );
    }

    // Heatmap uses the same Omni NNUE model & warm Lock-Free SharedTT.
    final scores = Map<int, int>.from(
      e.analyzeMoves(args.black, args.white, args.turn, depth: args.heatmapDepth),
    );
    if (scores.isEmpty) {
      return (
        search: search,
        scores: scores,
        bestMove: search?.bestMove,
        bestScore: search != null ? _searchResultToScore(search) : null,
      );
    }

    if (search != null && search.bestMove >= 0 && scores.containsKey(search.bestMove)) {
      final assistSq = search.bestMove;
      final assistScore = _searchResultToScore(search);
      scores[assistSq] = assistScore;

      // Re-evaluate any move that scored higher at shallower heatmap depth than
      // Omni's deeper SMP bestMove so every top contender is verified at deep Omni strength.
      final me = args.turn == PlayerColor.black ? args.black : args.white;
      final opp = args.turn == PlayerColor.black ? args.white : args.black;
      final contenders = scores.entries
          .where((entry) => entry.key != assistSq && entry.value > assistScore)
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final entry in contenders.take(4)) {
        final applied = e.applyMove(me, opp, entry.key);
        if (applied.flips == BigInt.zero) continue;
        final nextB = args.turn == PlayerColor.black ? applied.nextMe : applied.nextOpp;
        final nextW = args.turn == PlayerColor.black ? applied.nextOpp : applied.nextMe;
        if (e.legalMoves(applied.nextOpp, applied.nextMe) != BigInt.zero) {
          final reply = e.search(
            nextB,
            nextW,
            args.turn.opposite,
            10,
            maxTimeMs: 260,
          );
          scores[entry.key] = -_searchResultToScore(reply);
        } else if (e.legalMoves(applied.nextMe, applied.nextOpp) != BigInt.zero) {
          final cont = e.search(nextB, nextW, args.turn, 10, maxTimeMs: 260);
          scores[entry.key] = _searchResultToScore(cont);
        } else {
          final diff = popCount64(applied.nextMe) - popCount64(applied.nextOpp);
          scores[entry.key] = _exactToScore(diff);
        }
      }
    }

    final bestEntry = scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return (
      search: search,
      scores: scores,
      bestMove: bestEntry.key,
      bestScore: bestEntry.value,
    );
  }

  static EngineSearchResult _runSearchIsolate(
    ({BigInt black, BigInt white, PlayerColor turn, int level, OthelloEngine eng}) args,
  ) {
    final e = createOthelloEngine();
    return e.search(
      args.black,
      args.white,
      args.turn,
      args.level,
      maxTimeMs: args.level >= 10 ? 1800 : (args.level == 9 ? 1500 : (args.level == 8 ? 1400 : 1200)),
    );
  }

  void _applySquare(int sq, {int? engineEval}) {
    final prevBlack = _black;
    final prevWhite = _white;
    final me = _turn == PlayerColor.black ? _black : _white;
    final opp = _turn == PlayerColor.black ? _white : _black;
    final applied = widget.engine.applyMove(me, opp, sq);
    if (applied.flips == BigInt.zero) return;

    // Evaluate move quality for accuracy chart (lightweight depth 3)
    var lossCp = 0;
    var bestSq = sq;
    if (widget.mode != MatchMode.online && popCount64(_black | _white) < 58) {
      final scores = widget.engine.analyzeMoves(_black, _white, _turn, depth: 3);
      if (scores.isNotEmpty) {
        final bestEntry = scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
        bestSq = bestEntry.key;
        final playedScore = scores[sq] ?? bestEntry.value;
        lossCp = (bestEntry.value - playedScore).clamp(0, 3000);
      }
    }

    if (_turn == PlayerColor.black) {
      _black = applied.nextMe;
      _white = applied.nextOpp;
      _blackTimeMs += widget.timeControl.incrementMs;
    } else {
      _white = applied.nextMe;
      _black = applied.nextOpp;
      _whiteTimeMs += widget.timeControl.incrementMs;
    }

    final mover = _turn;
    _lastMove = sq;

    var forcedPass = false;
    String? pendingPassBanner;
    String? pendingPassStatus;
    var nextTurn = _turn.opposite;
    final nextMe = nextTurn == PlayerColor.black ? _black : _white;
    final nextOpp = nextTurn == PlayerColor.black ? _white : _black;

    if (widget.engine.legalMoves(nextMe, nextOpp) == BigInt.zero) {
      if (widget.engine.legalMoves(nextOpp, nextMe) == BigInt.zero) {
        _finished = true;
        _clockTimer?.cancel();
        _statusNote = 'Game complete';
      } else {
        final passedWho = widget.mode == MatchMode.vsCpu
            ? (nextTurn == widget.humanColor ? 'You' : 'AI')
            : nextTurn.label;
        pendingPassBanner = '$passedWho (${nextTurn.label}) has no legal moves';
        pendingPassStatus = 'Pass! $passedWho (${nextTurn.label}) has no legal moves';
        nextTurn = _turn;
        forcedPass = true;
      }
    } else {
      _statusNote = '';
    }

    _turn = nextTurn;
    _moveScores = null;
    _bestHintSq = null;
    _assistMoveSq = null;
    _updateEval();
    _snapshots.add((
      black: _black,
      white: _white,
      turn: _turn,
      lastMove: _lastMove,
    ));
    var triggeredOpening = false;
    if (widget.format != GameFormat.xot) {
      final detected = detectOpeningForSnapshots(widget.engine, _snapshots);
      if (detected != null) {
        final isNewOpening = detected.snapshotIndex == _snapshots.length - 1 &&
            _activeOpening?.name != detected.opening.name;
        _activeOpening = detected.opening;
        if (isNewOpening && AppThemeStore.instance.fxEnabled) {
          triggeredOpening = true;
          _openingFx = detected.opening;
          _openingFxSerial++;
          SoundEffects.play(
            detected.opening.isRootFamily ? 'edge' : 'corner',
            volume: 0.55,
          );
        }
      }
    }
    _history.add(MoveHistoryEntry(
      sq: sq,
      mover: mover,
      evalBlackCp: engineEval != null
          ? (mover == PlayerColor.black ? engineEval : -engineEval)
          : _evalBlackCp,
      bestSq: bestSq,
      evalLossCp: lossCp,
    ));

    if (!_finished) {
      final fxSequence = detectBoardFxSequence(
        oldBlack: prevBlack,
        oldWhite: prevWhite,
        newBlack: _black,
        newWhite: _white,
        moveSq: sq,
        gameFinished: false,
      );
      final boardHoldMs = totalBlockingFxMs(fxSequence);
      // Chain any newly triggered opening hologram AFTER board milestone FX (zero overlap)
      // and hold BOTH clocks & the next player's/AI's turn until every animation finishes!
      _openingFxDelayMs = triggeredOpening ? boardHoldMs : 0;
      final totalHoldMs = boardHoldMs + (triggeredOpening ? kOpeningFxDurationMs : 0);

      void continueTurn() {
        if (forcedPass) {
          _holdingPass = true;
          _passBanner = pendingPassBanner;
          _statusNote = pendingPassStatus ?? '';
          SoundEffects.play('pass', volume: 0.78);
          _passTimer?.cancel();
          _passTimer = Timer(widget.passHoldDuration, () {
            if (!mounted || _finished) return;
            setState(() {
              _holdingPass = false;
              _passBanner = null;
            });
            _maybeTriggerCpu();
            _maybeComputeOmniAssist();
          });
        } else {
          _maybeTriggerCpu();
          _maybeComputeOmniAssist();
        }
      }

      if (totalHoldMs > 0) {
        // Freeze both clocks & hold the next player's turn (and any forced PASS banner!)
        // until EVERY milestone combo & opening hologram animation finishes completely.
        _holdingFx = true;
        _fxHoldTimer?.cancel();
        _fxHoldTimer = Timer(Duration(milliseconds: totalHoldMs + 60), () {
          if (!mounted || _finished) return;
          setState(() {
            _holdingFx = false;
            continueTurn();
          });
        });
      } else {
        continueTurn();
      }
    }
  }

  String _formatClock(int ms) {
    final totalSec = (ms / 1000).ceil();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final shown = _reviewIndex != null ? _snapshots[_reviewIndex!] : null;
    final dispBlack = shown?.black ?? _black;
    final dispWhite = shown?.white ?? _white;
    final dispTurn = shown?.turn ?? _turn;
    final dispLast = shown?.lastMove ?? _lastMove;

    final bCount = popCount64(dispBlack);
    final wCount = popCount64(dispWhite);
    final legal = _isHumanTurn
        ? widget.engine.legalMoves(
            dispTurn == PlayerColor.black ? dispBlack : dispWhite,
            dispTurn == PlayerColor.black ? dispWhite : dispBlack,
          )
        : BigInt.zero;

    final profile = kCpuProfiles.firstWhere(
      (p) => p.level == widget.cpuLevel,
      orElse: () => kCpuProfiles.last,
    );

    String resultText = '';
    if (_finished) {
      if (_resigned && _resignWinner != null) {
        resultText = '${_resignWinner!.label} wins by resignation';
      } else if (_resignWinner != null) {
        resultText = '${_resignWinner!.label} wins on time';
      } else if (bCount > wCount) {
        resultText = 'Black wins $bCount – $wCount';
      } else if (wCount > bCount) {
        resultText = 'White wins $wCount – $bCount';
      } else {
        resultText = 'Draw $bCount – $wCount';
      }
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 36,
        leadingWidth: 40,
        titleSpacing: 4,
        iconTheme: const IconThemeData(size: 20),
        title: Text(
          widget.mode == MatchMode.vsCpu
              ? 'vs ${profile.name} (Lv.${profile.level})'
              : widget.format.title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        actions: [
          ListenableBuilder(
            listenable: AppThemeStore.instance,
            builder: (context, _) {
              final sfxOn = AppThemeStore.instance.soundEnabled;
              return IconButton(
                tooltip: sfxOn ? 'Mute Sound Effects' : 'Unmute Sound Effects',
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 34),
                visualDensity: VisualDensity.compact,
                icon: Icon(sfxOn ? Icons.volume_up_outlined : Icons.volume_off_outlined),
                onPressed: () => AppThemeStore.instance.setSoundEnabled(!sfxOn),
              );
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'Board Tools',
            iconSize: 20,
            padding: EdgeInsets.zero,
            onSelected: (value) {
              if (value == 'heatmap' && !_finished) {
                setState(() {
                  _showHeatmap = !_showHeatmap;
                  _moveScores = null;
                  _bestHintSq = null;
                });
                if (_showHeatmap) {
                  _maybeComputeOmniAssist();
                }
              } else if (value == 'eval') {
                setState(() => _showEvalBar = !_showEvalBar);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'heatmap',
                enabled: !_finished,
                child: Row(
                  children: [
                    Icon(
                      _showHeatmap ? Icons.lightbulb : Icons.lightbulb_outline,
                      size: 18,
                      color: _showHeatmap ? Colors.amberAccent : null,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _showHeatmap ? 'Hide Hint Heatmap' : 'Show Hint Heatmap',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'eval',
                child: Row(
                  children: [
                    Icon(
                      _showEvalBar ? Icons.bar_chart : Icons.bar_chart_outlined,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _showEvalBar ? 'Hide Eval Bar' : 'Show Eval Bar',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _topPlayerCard(bCount, wCount, dispTurn),
                        if (_showEvalBar) ...[
                          const SizedBox(height: 8),
                          EvalBarWidget(evalBlackCp: _evalBlackCp),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  OthelloBoardWidget(
                    black: dispBlack,
                    white: dispWhite,
                    legalMask: legal,
                    lastMove: dispLast,
                    moveScores: _moveScores,
                    showHeatmap: _showHeatmap,
                    bestMoveHint: _bestHintSq,
                    assistMoveSq: (_reviewIndex == null && _omniAssistEnabled && _isHumanTurn)
                        ? _assistMoveSq
                        : null,
                    interactive: _isHumanTurn,
                    passBanner: _passBanner,
                    gameFinished: _finished,
                    humanColor: widget.mode == MatchMode.passAndPlay ? null : widget.humanColor,
                    openingFx: _reviewIndex == null ? _openingFx : null,
                    openingFxSerial: _openingFxSerial,
                    openingFxDelayMs: _openingFxDelayMs,
                    onSquareTap: (sq) => setState(() {
                      if (_reviewIndex != null) {
                        _resumeFromSnapshot(_reviewIndex!, triggerCpu: false);
                      }
                      _applySquare(sq);
                    }),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _bottomPlayerCard(bCount, wCount, dispTurn),
                        const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _finished
                              ? resultText
                              : (_cpuThinking
                                  ? 'AI thinking...'
                                  : (_statusNote.isNotEmpty
                                      ? _statusNote
                                      : '${dispTurn.label} to move')),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _finished ? Colors.amberAccent : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (!_finished && widget.mode == MatchMode.online)
                              OutlinedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _finished = true;
                                    _resigned = true;
                                    _resignWinner = widget.humanColor.opposite;
                                    _clockTimer?.cancel();
                                  });
                                },
                                icon: const Icon(Icons.flag_outlined, size: 18),
                                label: const Text('Resign'),
                              ),
                            if (_finished)
                              Tooltip(
                                message: 'Play Again',
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(44, 40),
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                  ),
                                  onPressed: () => setState(_resetGame),
                                  child: const Icon(Icons.replay, size: 20),
                                ),
                              ),
                            if (widget.mode != MatchMode.online && !_finished)
                              Tooltip(
                                message: 'AI Assistant',
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(44, 40),
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    foregroundColor: _omniAssistEnabled ? Colors.redAccent : null,
                                    side: _omniAssistEnabled
                                        ? const BorderSide(color: Colors.redAccent)
                                        : null,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _omniAssistEnabled = !_omniAssistEnabled;
                                      if (!_omniAssistEnabled) {
                                        _assistMoveSq = null;
                                      }
                                    });
                                    if (_omniAssistEnabled) {
                                      _maybeComputeOmniAssist();
                                    }
                                  },
                                  child: Icon(
                                    _omniAssistEnabled ? Icons.smart_toy : Icons.smart_toy_outlined,
                                    size: 20,
                                  ),
                                ),
                              ),
                            if (widget.mode != MatchMode.online)
                              Tooltip(
                                message: _reviewIndex != null && _reviewIndex! < _snapshots.length - 1
                                    ? 'Play Here'
                                    : 'Undo',
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(44, 40),
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                  ),
                                  onPressed: _canModifyHistory
                                      ? () => setState(_undoMove)
                                      : null,
                                  child: const Icon(Icons.undo, size: 20),
                                ),
                              ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.first_page),
                                  onPressed: _snapshots.length > 1
                                      ? () => setState(() => _reviewIndex = 0)
                                      : null,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.chevron_left),
                                  onPressed: _snapshots.length > 1
                                      ? () => setState(() {
                                            final cur = _reviewIndex ?? (_snapshots.length - 1);
                                            _reviewIndex = (cur - 1).clamp(0, _snapshots.length - 1);
                                          })
                                      : null,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.chevron_right),
                                  onPressed: _reviewIndex != null
                                      ? () => setState(() {
                                            if (_reviewIndex! + 1 >= _snapshots.length - 1) {
                                              _reviewIndex = null;
                                            } else {
                                              _reviewIndex = _reviewIndex! + 1;
                                            }
                                          })
                                      : null,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.last_page),
                                  onPressed: _reviewIndex != null
                                      ? () => setState(() => _reviewIndex = null)
                                      : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Restart',
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(44, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () => setState(_resetGame),
                          child: const Icon(Icons.refresh, size: 20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Accuracy & Advantage Graph (red dots = blunders)',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  AccuracyChart(history: _history),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topPlayerCard(int bCount, int wCount, PlayerColor active) {
    final topIsBlack = widget.mode == MatchMode.passAndPlay
        ? false
        : widget.humanColor == PlayerColor.white;
    final topColor = topIsBlack ? PlayerColor.black : PlayerColor.white;
    final title = switch (widget.mode) {
      MatchMode.vsCpu => 'AI (${topColor.label})',
      MatchMode.online => 'Opponent (${topColor.label})',
      MatchMode.passAndPlay => 'Player 2 (${topColor.label})',
    };
    return _playerCard(
      title: title,
      count: topIsBlack ? bCount : wCount,
      clock: _formatClock(topIsBlack ? _blackTimeMs : _whiteTimeMs),
      isBlack: topIsBlack,
      isTurn: !_finished && active == topColor,
    );
  }

  Widget _bottomPlayerCard(int bCount, int wCount, PlayerColor active) {
    final bottomIsBlack = widget.mode == MatchMode.passAndPlay
        ? true
        : widget.humanColor == PlayerColor.black;
    final bottomColor = bottomIsBlack ? PlayerColor.black : PlayerColor.white;
    final title = switch (widget.mode) {
      MatchMode.vsCpu => 'You (${bottomColor.label})',
      MatchMode.online => 'You (${bottomColor.label})',
      MatchMode.passAndPlay => 'Player 1 (${bottomColor.label})',
    };
    return _playerCard(
      title: title,
      count: bottomIsBlack ? bCount : wCount,
      clock: _formatClock(bottomIsBlack ? _blackTimeMs : _whiteTimeMs),
      isBlack: bottomIsBlack,
      isTurn: !_finished && active == bottomColor,
    );
  }

  Widget _playerCard({
    required String title,
    required int count,
    required String clock,
    required bool isBlack,
    required bool isTurn,
  }) {
    final spec = AppThemeStore.instance.boardSpec;
    final accent = isBlack ? spec.tertiaryAccent : spec.primaryAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: isTurn
            ? LinearGradient(
                colors: [
                  spec.cardActiveBg,
                  spec.cardBg,
                ],
              )
            : null,
        color: isTurn ? null : spec.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isTurn ? accent.withValues(alpha: 0.85) : spec.primaryAccent.withValues(alpha: 0.16),
          width: isTurn ? 1.4 : 1,
        ),
        boxShadow: isTurn
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.18),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          OmniDiscWidget(isBlack: isBlack, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Color(0xFF9BB4BE)),
                ),
                Text(
                  '$count discs',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          if (isTurn)
            Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: accent.withValues(alpha: 0.45), width: 0.8),
              ),
              child: Text(
                'Turn',
                style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w700),
              ),
            ),
          Text(
            clock,
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
              fontWeight: FontWeight.w600,
              color: Color(0xFFE6F8FC),
            ),
          ),
        ],
      ),
    );
  }
}
