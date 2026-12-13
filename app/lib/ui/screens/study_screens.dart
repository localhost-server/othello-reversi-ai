import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../../data/study_content.dart';
import '../../engine/engine.dart';
import '../../theme/app_theme_store.dart';
import '../../theme/sound_effects.dart';
import '../widgets/othello_board.dart';

Widget _practicePlayerCard({
  required String title,
  required int count,
  required bool isBlack,
  required bool isTurn,
  String? trailingText,
  Color? trailingColor,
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
            margin: EdgeInsets.only(right: trailingText != null && trailingText.isNotEmpty ? 10 : 0),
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
        if (trailingText != null && trailingText.isNotEmpty)
          Text(
            trailingText,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: trailingColor ?? const Color(0xFF9BB4BE),
            ),
          ),
      ],
    ),
  );
}

class LessonRunnerScreen extends StatefulWidget {
  const LessonRunnerScreen({
    super.key,
    required this.engine,
    required this.lesson,
    this.aiReplyDelay = const Duration(seconds: 1),
  });

  final OthelloEngine engine;
  final InteractiveLesson lesson;
  final Duration aiReplyDelay;

  @override
  State<LessonRunnerScreen> createState() => _LessonRunnerScreenState();
}

class _LessonRunnerScreenState extends State<LessonRunnerScreen> {
  int _stepIdx = 0;
  late BigInt _black;
  late BigInt _white;
  late PlayerColor _turn;
  int? _lastMove;
  String _feedback = '';
  bool _stepSolved = false;
  bool _aiWaiting = false;
  Timer? _aiDelayTimer;

  @override
  void initState() {
    super.initState();
    _loadStep();
  }

  @override
  void dispose() {
    _aiDelayTimer?.cancel();
    super.dispose();
  }

  void _loadStep() {
    _aiDelayTimer?.cancel();
    final step = widget.lesson.steps[_stepIdx];
    final state = replayTranscript(widget.engine, step.movesFromStart);
    _black = state.black;
    _white = state.white;
    _turn = state.turn;
    _lastMove = state.lastMove;
    _feedback = '';
    _stepSolved = false;
    _aiWaiting = false;
  }

  void _handleTap(int sq) {
    if (_stepSolved || _aiWaiting) return;
    final step = widget.lesson.steps[_stepIdx];
    final name = squareName(sq);
    final me = _turn == PlayerColor.black ? _black : _white;
    final opp = _turn == PlayerColor.black ? _white : _black;
    final applied = widget.engine.applyMove(me, opp, sq);
    if (applied.flips == BigInt.zero) return;

    if (step.targetMoves.contains(name)) {
      final moverColor = _turn;
      final nextBlack = moverColor == PlayerColor.black ? applied.nextMe : applied.nextOpp;
      final nextWhite = moverColor == PlayerColor.black ? applied.nextOpp : applied.nextMe;
      final oppColor = moverColor.opposite;
      final oppMe = oppColor == PlayerColor.black ? nextBlack : nextWhite;
      final oppOpp = oppColor == PlayerColor.black ? nextWhite : nextBlack;
      final oppHasMoves = widget.engine.legalMoves(oppMe, oppOpp) != BigInt.zero;

      setState(() {
        _black = nextBlack;
        _white = nextWhite;
        _lastMove = sq;
        _stepSolved = true;
        _aiWaiting = oppHasMoves;
        _feedback = oppHasMoves
            ? 'Great move ($name)! AI replying in 1s...'
            : 'Great move ($name)! That preserves stability and tempo.';
      });

      if (oppHasMoves) {
        _aiDelayTimer?.cancel();
        _aiDelayTimer = Timer(widget.aiReplyDelay, () {
          if (!mounted) return;
          final res = widget.engine.search(_black, _white, oppColor, 10, maxTimeMs: 350);
          if (!mounted) return;
          setState(() {
            _aiWaiting = false;
            if (res.bestMove >= 0) {
              final rMe = oppColor == PlayerColor.black ? _black : _white;
              final rOpp = oppColor == PlayerColor.black ? _white : _black;
              final rApp = widget.engine.applyMove(rMe, rOpp, res.bestMove);
              if (rApp.flips != BigInt.zero) {
                if (oppColor == PlayerColor.black) {
                  _black = rApp.nextMe;
                  _white = rApp.nextOpp;
                } else {
                  _white = rApp.nextMe;
                  _black = rApp.nextOpp;
                }
                _lastMove = res.bestMove;
                _feedback =
                    'Great move ($name)! AI replied ${squareName(res.bestMove)} — stability and tempo preserved.';
                return;
              }
            }
            _feedback = 'Great move ($name)! That preserves stability and tempo.';
          });
        });
      }
    } else if (step.avoidMoves.contains(name)) {
      setState(() {
        _feedback = '$name is a trap/X-square here! Try another square.';
      });
    } else {
      setState(() {
        _feedback = '$name is legal, but ${step.hint ?? "there is a stronger move."}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.lesson.steps[_stepIdx];
    final legal = _stepSolved
        ? BigInt.zero
        : widget.engine.legalMoves(
            _turn == PlayerColor.black ? _black : _white,
            _turn == PlayerColor.black ? _white : _black,
          );

    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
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
                      Text(
                        'Step ${_stepIdx + 1}/${widget.lesson.steps.length}: ${step.heading}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(step.body, style: const TextStyle(color: Colors.white70, height: 1.35)),
                      const SizedBox(height: 10),
                      _practicePlayerCard(
                        title: 'AI (${_turn.opposite.label})',
                        count: _turn.opposite == PlayerColor.black
                            ? popCount64(_black)
                            : popCount64(_white),
                        isBlack: _turn.opposite == PlayerColor.black,
                        isTurn: _aiWaiting,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                OthelloBoardWidget(
                  key: ValueKey('lesson:${widget.lesson.id}:$_stepIdx'),
                  black: _black,
                  white: _white,
                  legalMask: legal,
                  lastMove: _lastMove,
                  interactive: !_stepSolved && !_aiWaiting,
                  suppressSpecialFx: _aiWaiting,
                  onSquareTap: _handleTap,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _practicePlayerCard(
                        title: 'You (${_turn.label})',
                        count: _turn == PlayerColor.black
                            ? popCount64(_black)
                            : popCount64(_white),
                        isBlack: _turn == PlayerColor.black,
                        isTurn: !_stepSolved && !_aiWaiting,
                      ),
                      const SizedBox(height: 10),
                      if (_feedback.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _stepSolved
                                ? Colors.teal.withValues(alpha: 0.25)
                                : Colors.amber.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_feedback),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed: () => setState(_loadStep),
                            child: const Text('Reset Board'),
                          ),
                          const Spacer(),
                          if (_stepIdx + 1 < widget.lesson.steps.length)
                            FilledButton(
                              onPressed: () => setState(() {
                                _stepIdx++;
                                _loadStep();
                              }),
                              child: const Text('Next Step'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TierPuzzlesScreen extends StatefulWidget {
  const TierPuzzlesScreen({
    super.key,
    required this.engine,
    required this.tier,
  });

  final OthelloEngine engine;
  final EndgameTier tier;

  @override
  State<TierPuzzlesScreen> createState() => _TierPuzzlesScreenState();
}

class _TierPuzzlesScreenState extends State<TierPuzzlesScreen> {
  List<OthelloPuzzle>? _puzzles;

  @override
  void initState() {
    super.initState();
    SolvedPuzzleStore.instance.ensureLoaded();
    loadTierPuzzles(widget.tier).then((list) {
      if (mounted) setState(() => _puzzles = list);
    });
  }

  @override
  Widget build(BuildContext context) {
    final puzzles = _puzzles;
    return ListenableBuilder(
      listenable: SolvedPuzzleStore.instance,
      builder: (context, _) {
        final solvedCount =
            puzzles == null ? 0 : SolvedPuzzleStore.instance.countSolved(puzzles);
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.tier.title),
            actions: [
              if (puzzles != null)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: Text(
                      '$solvedCount / ${puzzles.length} solved',
                      style: const TextStyle(
                        color: Colors.tealAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: puzzles == null
              ? const Center(child: CircularProgressIndicator())
              : GridView.builder(
                  padding: const EdgeInsets.all(14),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.2,
                  ),
                  itemCount: puzzles.length,
                  itemBuilder: (context, i) {
                    final p = puzzles[i];
                    final solved = SolvedPuzzleStore.instance.isSolved(p.id);
                    return FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: solved ? const Color(0xFF154734) : null,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PuzzleRunnerScreen(
                              engine: widget.engine,
                              puzzle: p,
                              puzzles: puzzles,
                              initialIndex: i,
                              timed: false,
                            ),
                          ),
                        );
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('#${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          if (solved) const Icon(Icons.check, size: 16, color: Colors.tealAccent),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class PuzzleRunnerScreen extends StatefulWidget {
  const PuzzleRunnerScreen({
    super.key,
    required this.engine,
    required this.puzzle,
    this.puzzles,
    this.initialIndex = 0,
    this.timed = false,
    this.autoAdvanceDelay = const Duration(milliseconds: 1200),
    this.passHoldDuration = const Duration(seconds: 1),
    this.aiReplyDelay = const Duration(seconds: 1),
    this.onSolved,
  });

  final OthelloEngine engine;
  final OthelloPuzzle puzzle;
  final List<OthelloPuzzle>? puzzles;
  final int initialIndex;
  final bool timed;
  final Duration autoAdvanceDelay;
  final Duration passHoldDuration;
  final Duration aiReplyDelay;
  final void Function(int elapsedSec, int mistakes)? onSolved;

  @override
  State<PuzzleRunnerScreen> createState() => _PuzzleRunnerScreenState();
}

class _PuzzleRunnerScreenState extends State<PuzzleRunnerScreen> with WidgetsBindingObserver {
  late int _currentIndex;
  late BigInt _black;
  late BigInt _white;
  late PlayerColor _turn;
  late PlayerColor _solverColor;
  int? _lastMove;
  int _mistakes = 0;
  int _elapsedSec = 0;
  bool _finished = false;
  bool _won = false;
  bool _holdingPass = false;
  bool _holdingFx = false;
  bool _appInBackground = false;
  bool _aiThinking = false;
  bool _lastMoveWasUser = false;
  int _boardGeneration = 0;
  bool _showHint = false;
  Map<int, int>? _scores;
  String _message = '';
  String? _lastMistakeSquare;
  String? _passBanner;
  Timer? _timer;
  Timer? _autoAdvanceTimer;
  Timer? _passTimer;
  Timer? _aiDelayTimer;
  Timer? _fxHoldTimer;
  final List<({BigInt black, BigInt white, PlayerColor turn, int? lastMove, int mistakes})>
      _snapshots = [];

  OthelloPuzzle get _currentPuzzle {
    final list = widget.puzzles;
    if (list != null && _currentIndex >= 0 && _currentIndex < list.length) {
      return list[_currentIndex];
    }
    return widget.puzzle;
  }

  bool get _hasNextPuzzle {
    final list = widget.puzzles;
    return list != null && _currentIndex + 1 < list.length;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex;
    SolvedPuzzleStore.instance.ensureLoaded();
    _initPuzzle();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInBackground = state != AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _autoAdvanceTimer?.cancel();
    _passTimer?.cancel();
    _aiDelayTimer?.cancel();
    _fxHoldTimer?.cancel();
    super.dispose();
  }

  void _initPuzzle() {
    _timer?.cancel();
    _autoAdvanceTimer?.cancel();
    _passTimer?.cancel();
    _aiDelayTimer?.cancel();
    _fxHoldTimer?.cancel();
    _holdingPass = false;
    _holdingFx = false;
    _aiThinking = false;
    _lastMoveWasUser = false;
    _boardGeneration++;
    _passBanner = null;
    _snapshots.clear();
    final current = _currentPuzzle;
    final state = replayTranscript(widget.engine, current.transcript);
    _black = state.black;
    _white = state.white;
    _turn = state.turn;
    _solverColor = state.turn;
    _lastMove = state.lastMove;
    _mistakes = 0;
    _elapsedSec = 0;
    _finished = false;
    _won = false;
    _scores = _showHint
        ? widget.engine.analyzeMoves(_black, _white, _turn, depth: 8)
        : null;
    _lastMistakeSquare = null;
    _message = 'Win as ${_solverColor.label} from this position!';

    if (widget.timed) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_finished || _holdingPass || _holdingFx || _appInBackground || !mounted) return;
        setState(() {
          _elapsedSec++;
          if (_elapsedSec >= _currentPuzzle.timeLimitSec) {
            _finished = true;
            _won = false;
            _message = 'Time expired! Try again.';
          }
        });
      });
    }
  }

  void _goToNextPuzzle() {
    if (!_hasNextPuzzle) return;
    _autoAdvanceTimer?.cancel();
    setState(() {
      _currentIndex++;
      _initPuzzle();
    });
  }

  void _undoMove() {
    if (_snapshots.isEmpty || _aiThinking || _holdingPass || _holdingFx) return;
    _autoAdvanceTimer?.cancel();
    _passTimer?.cancel();
    _aiDelayTimer?.cancel();
    _fxHoldTimer?.cancel();
    final snap = _snapshots.removeLast();
    setState(() {
      _black = snap.black;
      _white = snap.white;
      _turn = snap.turn;
      _lastMove = snap.lastMove;
      _mistakes = snap.mistakes;
      _finished = false;
      _won = false;
      _holdingPass = false;
      _holdingFx = false;
      _aiThinking = false;
      _lastMoveWasUser = false;
      _boardGeneration++;
      _passBanner = null;
      _lastMistakeSquare = null;
      _message = 'Undid move — try another square as ${_solverColor.label}.';
      _scores = _showHint
          ? widget.engine.analyzeMoves(_black, _white, _turn, depth: 8)
          : null;
    });
  }

  void _tap(int sq) {
    if (_finished || _holdingPass || _holdingFx || _aiThinking || _turn != _solverColor) return;
    final me = _turn == PlayerColor.black ? _black : _white;
    final opp = _turn == PlayerColor.black ? _white : _black;

    final analysis = widget.engine.analyzeMoves(_black, _white, _turn, depth: 8);
    final bestVal = analysis.values.isEmpty
        ? 0
        : analysis.values.reduce((a, b) => a > b ? a : b);
    final chosenVal = analysis[sq] ?? 0;

    final applied = widget.engine.applyMove(me, opp, sq);
    if (applied.flips == BigInt.zero) return;

    final isMistake = bestVal >= 500000 && chosenVal < 500000;

    final prevBlack = _black;
    final prevWhite = _white;
    setState(() {
      _snapshots.add((
        black: _black,
        white: _white,
        turn: _turn,
        lastMove: _lastMove,
        mistakes: _mistakes,
      ));
      if (isMistake) {
        _mistakes++;
        _lastMistakeSquare = squareName(sq);
        _message = 'Mistake: ${squareName(sq)} misses the win (+1 mistake).';
        SoundEffects.play('mistake', volume: 0.75);
      } else {
        _message = 'Good move (${squareName(sq)})! Keep going as ${_solverColor.label}.';
      }
      if (_turn == PlayerColor.black) {
        _black = applied.nextMe;
        _white = applied.nextOpp;
      } else {
        _white = applied.nextMe;
        _black = applied.nextOpp;
      }
      _lastMove = sq;
      _lastMoveWasUser = true;
      _scores = null;
      final userFxHoldMs = totalBlockingFxMs(
        detectBoardFxSequence(
          oldBlack: prevBlack,
          oldWhite: prevWhite,
          newBlack: _black,
          newWhite: _white,
          moveSq: sq,
          gameFinished: false,
        ),
      );
      _advanceTurn(fxHoldMs: userFxHoldMs);
    });
  }

  void _advanceTurn({int fxHoldMs = 0}) {
    final next = _turn.opposite;
    final me = next == PlayerColor.black ? _black : _white;
    final opp = next == PlayerColor.black ? _white : _black;
    if (widget.engine.legalMoves(me, opp) == BigInt.zero) {
      if (widget.engine.legalMoves(opp, me) == BigInt.zero) {
        _finishPuzzle();
        return;
      }
      void showPass() {
        _holdingPass = true;
        _passBanner = '${next.label} has no legal moves';
        _message = 'Pass! ${next.label} has no legal moves.';
        SoundEffects.play('pass', volume: 0.78);
        _passTimer?.cancel();
        _passTimer = Timer(widget.passHoldDuration, () {
          if (!mounted || _finished) return;
          setState(() {
            _holdingPass = false;
            _passBanner = null;
            _turn = next.opposite;
            _continueAfterTurnSet();
          });
        });
      }
      if (fxHoldMs > 0) {
        _holdingFx = true;
        _fxHoldTimer?.cancel();
        _fxHoldTimer = Timer(Duration(milliseconds: fxHoldMs + 60), () {
          if (!mounted || _finished) return;
          setState(() {
            _holdingFx = false;
            showPass();
          });
        });
      } else {
        showPass();
      }
      return;
    }
    _turn = next;
    _continueAfterTurnSet();
  }

  void _continueAfterTurnSet() {
    if (_turn != _solverColor) {
      _aiThinking = true;
      _aiDelayTimer?.cancel();
      _aiDelayTimer = Timer(widget.aiReplyDelay, () {
        if (!mounted || _finished || _turn == _solverColor) return;
        final res = widget.engine.search(_black, _white, _turn, 10, maxTimeMs: 400);
        if (!mounted || _finished) return;
        setState(() {
          _aiThinking = false;
          if (res.bestMove >= 0) {
            final cMe = _turn == PlayerColor.black ? _black : _white;
            final cOpp = _turn == PlayerColor.black ? _white : _black;
            final app = widget.engine.applyMove(cMe, cOpp, res.bestMove);
            if (_turn == PlayerColor.black) {
              _black = app.nextMe;
              _white = app.nextOpp;
            } else {
              _white = app.nextMe;
              _black = app.nextOpp;
            }
            _lastMove = res.bestMove;
            _lastMoveWasUser = false;
            _advanceTurn();
          }
        });
      });
    } else if (_showHint && !_finished && !_holdingPass) {
      _scores = widget.engine.analyzeMoves(_black, _white, _turn, depth: 8);
    }
  }

  void _finishPuzzle() {
    _timer?.cancel();
    _finished = true;
    final b = popCount64(_black);
    final w = popCount64(_white);
    final myDiscs = _solverColor == PlayerColor.black ? b : w;
    final oppDiscs = _solverColor == PlayerColor.black ? w : b;
    _won = myDiscs > oppDiscs;
    if (_won) {
      final current = _currentPuzzle;
      SolvedPuzzleStore.instance.markSolved(current.id);
      widget.onSolved?.call(_elapsedSec, _mistakes);
      if (_hasNextPuzzle) {
        _message = 'Solved! Final score $myDiscs – $oppDiscs · Next puzzle...';
        _autoAdvanceTimer?.cancel();
        _autoAdvanceTimer = Timer(widget.autoAdvanceDelay, () {
          if (mounted) _goToNextPuzzle();
        });
      } else {
        _message = 'Solved! Final score $myDiscs – $oppDiscs · Tier complete!';
      }
    } else {
      final mistakePrefix =
          _lastMistakeSquare != null ? 'Mistake on $_lastMistakeSquare · ' : '';
      _message = '${mistakePrefix}Ended $myDiscs – $oppDiscs (needs a win)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentPuzzle;
    final legal = (!_finished && !_holdingPass && !_holdingFx && !_aiThinking && _turn == _solverColor)
        ? widget.engine.legalMoves(
            _turn == PlayerColor.black ? _black : _white,
            _turn == PlayerColor.black ? _white : _black,
          )
        : BigInt.zero;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 36,
        leadingWidth: 40,
        titleSpacing: 4,
        iconTheme: const IconThemeData(size: 20),
        title: Text(
          current.title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Live Butterfly Score Numbers',
            iconSize: 20,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 34),
            visualDensity: VisualDensity.compact,
            icon: Icon(
              _showHint ? Icons.lightbulb : Icons.lightbulb_outline,
              color: _showHint ? Colors.amberAccent : null,
            ),
            onPressed: _finished
                ? null
                : () {
                    setState(() {
                      _showHint = !_showHint;
                      _scores = (_showHint && !_aiThinking && _turn == _solverColor)
                          ? widget.engine.analyzeMoves(_black, _white, _turn, depth: 8)
                          : null;
                    });
                  },
          ),
          IconButton(
            iconSize: 20,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 34),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(_initPuzzle),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _practicePlayerCard(
                    title: 'AI (${_solverColor.opposite.label})',
                    count: _solverColor.opposite == PlayerColor.black
                        ? popCount64(_black)
                        : popCount64(_white),
                    isBlack: _solverColor.opposite == PlayerColor.black,
                    isTurn: !_finished && (_turn != _solverColor || _aiThinking),
                    trailingText: widget.timed
                        ? 'Time: ${current.timeLimitSec - _elapsedSec}s'
                        : null,
                    trailingColor: Colors.amberAccent,
                  ),
                ),
                const SizedBox(height: 8),
                OthelloBoardWidget(
                  key: ValueKey('${current.id}:$_boardGeneration'),
                  black: _black,
                  white: _white,
                  legalMask: legal,
                  lastMove: _lastMove,
                  moveScores: _scores,
                  showHeatmap: _showHint,
                  interactive:
                      !_finished && !_holdingPass && !_holdingFx && !_aiThinking && _turn == _solverColor,
                  passBanner: _passBanner,
                  gameFinished: false,
                  humanColor: _solverColor,
                  suppressSpecialFx: !_lastMoveWasUser,
                  onSquareTap: _tap,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _practicePlayerCard(
                        title: 'You (${_solverColor.label})',
                        count: _solverColor == PlayerColor.black
                            ? popCount64(_black)
                            : popCount64(_white),
                        isBlack: _solverColor == PlayerColor.black,
                        isTurn: !_finished && !_aiThinking && _turn == _solverColor,
                        trailingText: 'Mistakes: $_mistakes',
                        trailingColor: Colors.amberAccent,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _aiThinking ? '$_message · AI replying...' : _message,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _finished ? (_won ? Colors.tealAccent : Colors.redAccent) : Colors.white,
                        ),
                      ),
                      if (_hasNextPuzzle || (_finished && !_won) || _snapshots.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (_snapshots.isNotEmpty && !_won) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: (_aiThinking || _holdingPass) ? null : _undoMove,
                                  icon: const Icon(Icons.undo),
                                  label: const Text('Undo'),
                                ),
                              ),
                              if ((_finished && !_won) || _hasNextPuzzle) const SizedBox(width: 10),
                            ],
                            if (_finished && !_won)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => setState(_initPuzzle),
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Retry'),
                                ),
                              ),
                            if (_finished && !_won && _hasNextPuzzle)
                              const SizedBox(width: 10),
                            if (_hasNextPuzzle)
                              Expanded(
                                child: _won
                                    ? FilledButton.icon(
                                        onPressed: _goToNextPuzzle,
                                        icon: const Icon(Icons.arrow_forward),
                                        label: const Text('Next Puzzle'),
                                      )
                                    : OutlinedButton.icon(
                                        onPressed: _goToNextPuzzle,
                                        icon: const Icon(Icons.arrow_forward),
                                        label: const Text('Next Puzzle'),
                                      ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
