import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import '../engine/engine.dart';

/// Persists solved puzzle IDs across back-navigation and app restarts.
class SolvedPuzzleStore extends ChangeNotifier {
  SolvedPuzzleStore._();

  static final SolvedPuzzleStore instance = SolvedPuzzleStore._();
  static const MethodChannel channel = MethodChannel('com.othellopro.othello_pro/prefs');
  static const String _storageKey = 'solved_puzzle_ids_v1';

  final Set<String> _solvedIds = <String>{};
  bool _loaded = false;

  Set<String> get solvedIds => Set<String>.unmodifiable(_solvedIds);

  bool isSolved(String id) => _solvedIds.contains(id);

  int countSolved(Iterable<OthelloPuzzle> puzzles) =>
      puzzles.where((p) => _solvedIds.contains(p.id)).length;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final saved = await channel.invokeMethod<List<dynamic>>(
        'getStringList',
        {'key': _storageKey},
      );
      if (saved != null) {
        _solvedIds.addAll(saved.whereType<String>());
      }
    } catch (_) {
      // Fallback to in-memory store when platform channels are unavailable in tests.
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> markSolved(String id) async {
    final added = _solvedIds.add(id);
    if (!added) return;
    notifyListeners();
    try {
      await channel.invokeMethod<bool>(
        'setStringList',
        {
          'key': _storageKey,
          'values': _solvedIds.toList()..sort(),
        },
      );
    } catch (_) {
      // Ignore storage write errors in headless test environments.
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _solvedIds.clear();
    _loaded = false;
    notifyListeners();
  }
}

class LessonStep {
  const LessonStep({
    required this.heading,
    required this.body,
    this.movesFromStart = const [],
    this.targetMoves = const [],
    this.avoidMoves = const [],
    this.hint,
  });

  final String heading;
  final String body;
  final List<String> movesFromStart;
  final List<String> targetMoves;
  final List<String> avoidMoves;
  final String? hint;
}

class InteractiveLesson {
  const InteractiveLesson({
    required this.id,
    required this.title,
    required this.summary,
    required this.steps,
  });

  final String id;
  final String title;
  final String summary;
  final List<LessonStep> steps;
}

class OthelloPuzzle {
  const OthelloPuzzle({
    required this.id,
    required this.title,
    required this.category,
    required this.empties,
    required this.transcript,
    required this.timeLimitSec,
  });

  final String id;
  final String title;
  final String category;
  final int empties;
  final List<String> transcript;
  final int timeLimitSec;
}

class EndgameTier {
  const EndgameTier({
    required this.id,
    required this.title,
    required this.empties,
    required this.assetPath,
    required this.timeLimitSec,
  });

  final String id;
  final String title;
  final int empties;
  final String assetPath;
  final int timeLimitSec;
}

const List<EndgameTier> kEndgameTiers = [
  EndgameTier(id: 'b2', title: '2 Empty Squares', empties: 2, assetPath: 'assets/puzzles/endgame_b2.txt', timeLimitSec: 30),
  EndgameTier(id: 'b3', title: '3 Empty Squares', empties: 3, assetPath: 'assets/puzzles/endgame_b3.txt', timeLimitSec: 30),
  EndgameTier(id: 'b4a', title: '4 Empty Squares (Set A)', empties: 4, assetPath: 'assets/puzzles/endgame_b4a.txt', timeLimitSec: 30),
  EndgameTier(id: 'b4b', title: '4 Empty Squares (Set B)', empties: 4, assetPath: 'assets/puzzles/endgame_b4b.txt', timeLimitSec: 30),
  EndgameTier(id: 'b5a', title: '5 Empty Squares (Set A)', empties: 5, assetPath: 'assets/puzzles/endgame_b5a.txt', timeLimitSec: 35),
  EndgameTier(id: 'b5b', title: '5 Empty Squares (Set B)', empties: 5, assetPath: 'assets/puzzles/endgame_b5b.txt', timeLimitSec: 35),
  EndgameTier(id: 'b6a', title: '6 Empty Squares (Set A)', empties: 6, assetPath: 'assets/puzzles/endgame_b6a.txt', timeLimitSec: 40),
  EndgameTier(id: 'b6b', title: '6 Empty Squares (Set B)', empties: 6, assetPath: 'assets/puzzles/endgame_b6b.txt', timeLimitSec: 40),
  EndgameTier(id: 'b7', title: '7 Empty Squares', empties: 7, assetPath: 'assets/puzzles/endgame_b7.txt', timeLimitSec: 45),
  EndgameTier(id: 'b8', title: '8 Empty Squares', empties: 8, assetPath: 'assets/puzzles/endgame_b8.txt', timeLimitSec: 45),
  EndgameTier(id: 'b9', title: '9 Empty Squares (Pro+)', empties: 9, assetPath: 'assets/puzzles/endgame_b9.txt', timeLimitSec: 60),
  EndgameTier(id: 'b10', title: '10 Empty Squares (Master)', empties: 10, assetPath: 'assets/puzzles/endgame_b10.txt', timeLimitSec: 75),
  EndgameTier(id: 'b11', title: '11 Empty Squares (Master+)', empties: 11, assetPath: 'assets/puzzles/endgame_b11.txt', timeLimitSec: 80),
  EndgameTier(id: 'b12', title: '12 Empty Squares (Grandmaster)', empties: 12, assetPath: 'assets/puzzles/endgame_b12.txt', timeLimitSec: 90),
];

Future<List<OthelloPuzzle>> loadTierPuzzles(EndgameTier tier) async {
  final raw = await rootBundle.loadString(tier.assetPath);
  final lines = raw.split('\n').where((l) => l.trim().isNotEmpty).toList();
  return [
    for (var i = 0; i < lines.length; i++)
      OthelloPuzzle(
        id: '${tier.id}_${i + 1}',
        title: '${tier.title} #${i + 1}',
        category: 'endgame',
        empties: tier.empties,
        transcript: lines[i].split(';').where((s) => s.trim().isNotEmpty).toList(),
        timeLimitSec: tier.timeLimitSec,
      ),
  ];
}

({BigInt black, BigInt white, PlayerColor turn, int? lastMove}) replayTranscript(
  OthelloEngine engine,
  List<String> moves,
) {
  var black = kInitialBlack;
  var white = kInitialWhite;
  var turn = PlayerColor.black;
  int? lastMove;

  for (final raw in moves) {
    final m = raw.trim().toUpperCase();
    if (m == '-' || m == 'PASS') {
      turn = turn.opposite;
      continue;
    }
    final sq = parseSquareName(m);
    if (sq < 0) continue;
    var me = turn == PlayerColor.black ? black : white;
    var opp = turn == PlayerColor.black ? white : black;
    if (engine.legalMoves(me, opp) == BigInt.zero) {
      turn = turn.opposite;
      me = turn == PlayerColor.black ? black : white;
      opp = turn == PlayerColor.black ? white : black;
    }
    final res = engine.applyMove(me, opp, sq);
    if (res.flips != BigInt.zero) {
      if (turn == PlayerColor.black) {
        black = res.nextMe;
        white = res.nextOpp;
      } else {
        white = res.nextMe;
        black = res.nextOpp;
      }
      lastMove = sq;
      turn = turn.opposite;
      final nextMe = turn == PlayerColor.black ? black : white;
      final nextOpp = turn == PlayerColor.black ? white : black;
      if (engine.legalMoves(nextMe, nextOpp) == BigInt.zero &&
          engine.legalMoves(nextOpp, nextMe) != BigInt.zero) {
        turn = turn.opposite;
      }
    }
  }
  return (black: black, white: white, turn: turn, lastMove: lastMove);
}

const List<InteractiveLesson> kInteractiveLessons = [
  InteractiveLesson(
    id: 'corners',
    title: '1. Corners & X-Squares',
    summary: 'Never gift corners via early X-squares; seize open corners cleanly.',
    steps: [
      LessonStep(
        heading: 'Why Corners Decide Games',
        body:
            'A disc placed in A1, H1, A8, or H8 can never be flipped back. Conversely, playing on an X-square (B2, G2, B7, G7) while the adjacent corner is empty usually hands the corner away.',
        movesFromStart: ['E6', 'F4', 'E3', 'D6', 'C5', 'F6', 'E7'],
        targetMoves: ['C4', 'D3', 'F5'],
        avoidMoves: ['G7', 'B2'],
        hint: 'Play a quiet central/diagonal move rather than touching an X-square.',
      ),
      LessonStep(
        heading: 'Take the Available Corner',
        body:
            'White played onto G2 (an X-square!). Tap the best move to lock in the H1 corner permanently.',
        movesFromStart: ['E6', 'F4', 'E3', 'F6', 'F5', 'G5', 'G4', 'G2'],
        targetMoves: ['H1', 'F3'],
        hint: 'Look at the top-right corner or central follow-up.',
      ),
    ],
  ),
  InteractiveLesson(
    id: 'quiet',
    title: '2. Quiet Moves & Mobility',
    summary: 'Fewer discs early means more legal moves and fewer frontier discs.',
    steps: [
      LessonStep(
        heading: 'Minimize Frontier Discs',
        body:
            'Flipping many outer discs early runs out of safe moves later. Find a quiet move that flips only one interior disc and keeps your options open.',
        movesFromStart: ['F5', 'D6', 'C5', 'F4', 'E3'],
        targetMoves: ['C4', 'D3'],
        hint: 'Look at C4 or D3 to stay compact in the center.',
      ),
    ],
  ),
  InteractiveLesson(
    id: 'edges',
    title: '3. Edge Control & Tempo',
    summary: 'Avoid creating unbalanced 5-disc edge traps.',
    steps: [
      LessonStep(
        heading: 'Build Safe Connections',
        body:
            'Before touching C-squares (A2, B1, G1, H2, etc.), check whether your opponent can wedge in or steal the corner.',
        movesFromStart: ['E6', 'F6', 'F5', 'D6', 'C6', 'F4'],
        targetMoves: ['E3', 'G5', 'C5'],
        hint: 'Contest the center before exposing an outer edge.',
      ),
    ],
  ),
  InteractiveLesson(
    id: 'parity',
    title: '4. Endgame Parity',
    summary: 'Play last in odd-numbered empty regions to maximize final flips.',
    steps: [
      LessonStep(
        heading: 'Wait for the Last Flip',
        body:
            'In the endgame, making the final move in an isolated region swings multiple discs with no reply possible. Practice solving exact endgames in the Puzzle tab!',
        movesFromStart: ['E6', 'F4', 'C3', 'C4', 'D3'],
        targetMoves: ['D2', 'E3', 'F5'],
        hint: 'Choose a solid continuation that preserves tempo.',
      ),
    ],
  ),
];

final List<OthelloPuzzle> kEndgamePuzzles = [
  OthelloPuzzle(
    id: 'end_2',
    title: '2-Empty Precision',
    category: 'endgame',
    empties: 2,
    transcript: 'D3;C3;E6;F4;F3;F2;C4;C6;C5;E3;G2;F5;G5;B6;B5;E7;D7;H1;G4;C7;F1;D6;A6;G1;D2;E1;F6;G3;E8;D8;C8;G7;E2;H6;H2;F8;D1;B8;B4;B2;G6;B7;C2;H7;A1;A7;F7;H4;A8;A5;H5;H3;H8;C1;B1;A2;A4;B3'.split(';'),
    timeLimitSec: 30,
  ),
  OthelloPuzzle(
    id: 'end_4',
    title: '4-Empty Sweep',
    category: 'endgame',
    empties: 4,
    transcript: 'C4;E3;F4;C5;D6;F3;C3;D3;C6;F6;F2;C7;C8;G4;E2;D2;F5;G6;E6;G5;D1;F1;G2;G3;H2;C1;H5;E7;E1;H1;G1;H3;F7;B3;B4;D7;E8;H6;H7;B6;A3;A2;A7;A4;C2;A6;G7;B8;B7;B5;A5;F8;B1;B2;A1;A8'.split(';'),
    timeLimitSec: 30,
  ),
  OthelloPuzzle(
    id: 'end_6',
    title: '6-Empty Parity',
    category: 'endgame',
    empties: 6,
    transcript: 'C4;C3;D3;C5;C6;F4;B5;A5;A4;B3;A6;D2;F3;F5;C2;B6;G4;F2;D1;B2;B4;C1;D6;C7;E2;G2;B1;A1;A2;H5;C8;B7;H4;G3;A8;E3;E7;E6;H6;F8;G5;D8;F6;B8;G1;G7;F7;G6;H7;H2;E8;E1;D7;H8'.split(';'),
    timeLimitSec: 30,
  ),
  OthelloPuzzle(
    id: 'end_8',
    title: '8-Empty Endgame',
    category: 'endgame',
    empties: 8,
    transcript: 'D3;E3;F4;C5;D6;C3;B6;F6;D2;G3;B4;B2;G4;B5;G2;F2;C6;D7;B3;A7;A1;A3;B7;H4;E6;E1;C4;E7;A4;A8;E2;A5;D1;A6;F1;G1;G7;C1;H2;G6;F3;F5;D8;H1;H6;G5;C7;G8;H8;F7;H3;C2'.split(';'),
    timeLimitSec: 45,
  ),
];

final List<OthelloPuzzle> kDailyPuzzles = [
  OthelloPuzzle(
    id: 'daily_easy',
    title: 'Daily Easy (4 empties)',
    category: 'daily_easy',
    empties: 4,
    transcript: 'E6;F6;G6;D6;C3;H6;C6;B6;B7;C4;C7;A8;B4;C8;A6;C5;B8;B2;E3;B3;A1;B5;A4;E2;F7;A7;F4;A3;A5;F8;G8;C1;D2;H8;E1;E8;C2;A2;E7;D7;D3;F3;F2;G2;D1;G4;H5;B1;H1;F5;D8;H4;H3;F1;G7;H2'.split(';'),
    timeLimitSec: 60,
  ),
  OthelloPuzzle(
    id: 'daily_med',
    title: 'Daily Medium (6 empties)',
    category: 'daily_medium',
    empties: 6,
    transcript: 'C4;C3;D3;E3;C2;B3;A4;B1;D2;E2;F4;C5;B4;F3;F6;F5;F1;E1;F2;G5;C1;G4;H4;G7;B6;A2;A1;A5;B5;A3;A6;B2;D6;H3;E7;E6;H2;H6;D7;H5;H7;F8;F7;H8;C6;B7;G6;D8;E8;D1;C7;G3;G8;H1'.split(';'),
    timeLimitSec: 90,
  ),
  OthelloPuzzle(
    id: 'daily_hard',
    title: 'Daily Hard (8 empties)',
    category: 'daily_hard',
    empties: 8,
    transcript: 'D3;C5;B6;F3;F5;C6;E3;D2;C3;G5;C7;C2;G3;B2;C1;D1;E1;F4;C4;B1;G4;F1;D6;G2;H1;A7;H3;E7;H6;B5;G6;H7;E2;F6;B4;H5;H4;F2;G7;C8;D8;F7;H8;E6;A2;G1;B8;A5;A4;G8;F8;E8'.split(';'),
    timeLimitSec: 120,
  ),
];
