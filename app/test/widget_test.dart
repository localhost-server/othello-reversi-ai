import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:othello_pro/data/study_content.dart';
import 'package:othello_pro/engine/engine.dart';
import 'package:othello_pro/main.dart';
import 'package:othello_pro/theme/app_theme_store.dart';
import 'package:othello_pro/ui/screens/game_screen.dart';
import 'package:othello_pro/ui/screens/study_screens.dart';
import 'package:othello_pro/ui/widgets/othello_board.dart';

void main() {
  test('Rust FFI engine loads and handles rules, Unbeatable search, XOT, and puzzles', () {
    final engine = createOthelloEngine();
    expect(engine.backendName, contains('Rust Native FFI'));

    final legal = engine.legalMoves(kInitialBlack, kInitialWhite);
    expect(popCount64(legal), 4);

    // Level 8 (Unbeatable v1), Level 9 (Unbeatable v2), and Level 10 (Omni) all return legal moves
    for (final lvl in [8, 9, 10]) {
      final res = engine.search(
        kInitialBlack,
        kInitialWhite,
        PlayerColor.black,
        lvl,
        maxTimeMs: 300,
      );
      expect(res.bestMove, greaterThanOrEqualTo(0));
      expect(hasBit(legal, res.bestMove), isTrue);
    }

    // XOT balanced opening produces 12 discs (8 plies)
    final xot = engine.generateXot(seed: 1234, plies: 8);
    expect(popCount64(xot.black | xot.white), 12);

    // Endgame & daily puzzles replay cleanly with a verified winning move and at least one non-winning move.
    for (final p in [...kEndgamePuzzles, ...kDailyPuzzles]) {
      final st = replayTranscript(engine, p.transcript);
      final me = st.turn == PlayerColor.black ? st.black : st.white;
      final opp = st.turn == PlayerColor.black ? st.white : st.black;
      expect(engine.legalMoves(me, opp) != BigInt.zero, isTrue);
      final analysis = engine.analyzeMoves(st.black, st.white, st.turn, depth: 8);
      expect(analysis.values.any((v) => v >= 500000), isTrue, reason: '${p.id} must be winnable');
      expect(analysis.values.any((v) => v < 500000), isTrue, reason: '${p.id} must have a refutation');
    }
  });

  testWidgets('Othello Pro renders vs AI screen and navigates to Practice', (tester) async {
    final engine = createOthelloEngine();
    await tester.pumpWidget(OthelloProApp(engine: engine));

    expect(find.text('Player vs AI'), findsOneWidget);
    expect(find.textContaining('Rust'), findsNothing);
    expect(find.textContaining('18-ply'), findsNothing);
    expect(find.textContaining('Lazy SMP'), findsNothing);
    expect(find.text('Omni'), findsOneWidget);
    expect(find.text('Unbeatable'), findsOneWidget);
    expect(find.text('Legend'), findsOneWidget);
    expect(find.text('Start Match vs AI'), findsOneWidget);
    expect(find.text('Seedling'), findsNothing);
    expect(find.text('Greedy'), findsNothing);
    expect(find.text('Novice'), findsNothing);
    expect(find.text('Apprentice'), findsNothing);

    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();
    expect(find.text('Interactive Strategy Lessons'), findsOneWidget);
    expect(find.text('1. Corners & X-Squares'), findsOneWidget);

    await tester.tap(find.text('vs AI'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Club'), 200);
    await tester.tap(find.text('Club'));
    await tester.pumpAndSettle();
    expect(find.text('vs Club (Lv.1)'), findsOneWidget);
    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);

    // Opponent score card sits above board; player's score card and Restart button sit below board.
    final oppDy = tester.getTopLeft(find.textContaining('AI (')).dy;
    final boardDy = tester.getTopLeft(find.byType(OthelloBoardWidget)).dy;
    final youDy = tester.getTopLeft(find.textContaining('You (')).dy;
    final restartDy = tester.getTopLeft(find.byTooltip('Restart')).dy;
    expect(oppDy, lessThan(boardDy));
    expect(boardDy, lessThan(youDy));
    expect(restartDy, greaterThan(boardDy));
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byTooltip('Restart')),
      findsNothing,
    );
    expect(tester.getSize(find.byType(AppBar)).height, lessThanOrEqualTo(40));
  });

  testWidgets('Undo reverts move and allows replaying another move', (tester) async {
    final engine = createOthelloEngine();
    await tester.pumpWidget(OthelloProApp(engine: engine));

    await tester.tap(find.text('2P Local'));
    await tester.pumpAndSettle();
    expect(find.text('Black to move'), findsOneWidget);

    final grid = find.byType(GridView);
    expect(grid, findsOneWidget);
    final cells = find.descendant(of: grid, matching: find.byType(GestureDetector));
    await tester.tap(cells.at(19));
    await tester.pumpAndSettle();
    expect(find.text('White to move'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Black to move'), findsOneWidget);
  });

  test('SolvedPuzzleStore persists solved IDs across reloads and b2 has 350 puzzles', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final mockPrefs = <String, List<String>>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SolvedPuzzleStore.channel, (call) async {
      final args = call.arguments as Map<Object?, Object?>;
      final key = args['key']! as String;
      if (call.method == 'getStringList') {
        return mockPrefs[key] ?? <String>[];
      }
      if (call.method == 'setStringList') {
        mockPrefs[key] = (args['values']! as List<Object?>).cast<String>();
        return true;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SolvedPuzzleStore.channel, null);
    });

    SolvedPuzzleStore.instance.resetForTesting();
    await SolvedPuzzleStore.instance.ensureLoaded();
    expect(SolvedPuzzleStore.instance.isSolved('b2_1'), isFalse);

    await SolvedPuzzleStore.instance.markSolved('b2_1');
    expect(SolvedPuzzleStore.instance.isSolved('b2_1'), isTrue);

    // Simulate app restart by resetting in-memory cache and reloading from prefs.
    SolvedPuzzleStore.instance.resetForTesting();
    await SolvedPuzzleStore.instance.ensureLoaded();
    expect(SolvedPuzzleStore.instance.isSolved('b2_1'), isTrue);

    expect(kEndgameTiers.length, 14);
    for (final tier in kEndgameTiers) {
      final list = await loadTierPuzzles(tier);
      expect(list.length, 350, reason: '${tier.id} should have 350 puzzles');
    }
    final b2Puzzles = await loadTierPuzzles(kEndgameTiers.first);

    // Ensure puzzle #10 has both a winning move and at least one non-winning move.
    final engine = createOthelloEngine();
    final s10 = replayTranscript(engine, b2Puzzles[9].transcript);
    final a10 = engine.analyzeMoves(s10.black, s10.white, s10.turn, depth: 8);
    expect(a10.values.any((v) => v >= 500000), isTrue);
    expect(a10.values.any((v) => v < 500000), isTrue);
  });

  testWidgets('PuzzleRunnerScreen shows Next Puzzle, auto-advances, and persists solved state across back navigation',
      (tester) async {
    SolvedPuzzleStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    final b2Puzzles =
        (await tester.runAsync(() => loadTierPuzzles(kEndgameTiers.first)))!;
    final p1 = b2Puzzles[0];
    final state = replayTranscript(engine, p1.transcript);
    final bestRes = engine.search(state.black, state.white, state.turn, 8, maxTimeMs: 300);
    expect(bestRes.bestMove, greaterThanOrEqualTo(0));

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TierPuzzlesScreen(
                      engine: engine,
                      tier: kEndgameTiers.first,
                    ),
                  ),
                ),
                child: const Text('Open Tier'),
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> pumpRouteTransition() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.tap(find.text('Open Tier'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await pumpRouteTransition();
    expect(find.text('0 / 350 solved'), findsOneWidget);

    await tester.tap(find.text('#1'));
    await pumpRouteTransition();
    expect(find.text(p1.title), findsOneWidget);
    expect(find.text('Next Puzzle'), findsOneWidget);
    expect(find.textContaining('Time:'), findsNothing);

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(bestRes.bestMove));
    await tester.pump();
    await tester.tap(cells.at(bestRes.bestMove));
    await tester.pump();
    // Wait for any milestone FX hold + 1-second AI reply (or 1-second PASS banner) in Practice mode
    for (var step = 0; step < 3; step++) {
      if (find.text('PASS').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 1100));
      } else if (find.textContaining('AI replying').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.textContaining('AI replying'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 600));
      } else if (find.textContaining('Solved!').evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 1400));
      } else {
        break;
      }
    }
    if (find.textContaining('Solved!').evaluate().isEmpty) {
      final otherEmpty = List<int>.generate(64, (i) => i).firstWhere(
        (sq) => !hasBit(state.black | state.white, sq) && sq != bestRes.bestMove,
      );
      await tester.ensureVisible(cells.at(otherEmpty));
      await tester.pump();
      await tester.tap(cells.at(otherEmpty));
      await tester.pump();
      if (find.textContaining('AI replying').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 1100));
      }
    }

    expect(find.textContaining('Solved!'), findsOneWidget);
    expect(find.text('VICTORY!'), findsNothing);
    expect(find.text('DEFEAT'), findsNothing);
    expect(SolvedPuzzleStore.instance.isSolved(p1.id), isTrue);

    // Auto-advances to puzzle #2 after 1.2s delay with a freshly mounted board (zero stale FX).
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(b2Puzzles[1].title), findsOneWidget);
    expect(find.text('VICTORY!'), findsNothing);
    expect(find.text('BOARD SPLIT!'), findsNothing);
    expect(find.text('EDGE DOMINATED!'), findsNothing);

    // Back to TierPuzzlesScreen shows solved checkmark & counter.
    await tester.pageBack();
    await pumpRouteTransition();
    expect(find.text('1 / 350 solved'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);

    // Pop TierPuzzlesScreen and re-enter: solved state still persists.
    await tester.pageBack();
    await pumpRouteTransition();
    await tester.tap(find.text('Open Tier'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await pumpRouteTransition();
    expect(find.text('1 / 350 solved'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('PuzzleRunnerScreen allows losing move with mistake warning so user can see refutation chain',
      (tester) async {
    SolvedPuzzleStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    final b2Puzzles =
        (await tester.runAsync(() => loadTierPuzzles(kEndgameTiers.first)))!;
    final p8 = b2Puzzles[7]; // 2 Empty Squares #8
    final state = replayTranscript(engine, p8.transcript);
    final analysis = engine.analyzeMoves(state.black, state.white, state.turn, depth: 8);
    // Find a losing/non-winning legal move and the winning move dynamically.
    final losingSq = analysis.entries.firstWhere((e) => e.value < 500000).key;
    final winningSq = analysis.entries.firstWhere((e) => e.value >= 500000).key;

    await tester.pumpWidget(
      MaterialApp(
        home: PuzzleRunnerScreen(
          engine: engine,
          puzzle: p8,
          timed: false,
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Time:'), findsNothing);
    final aiTopY = tester.getTopLeft(find.textContaining('AI (')).dy;
    final boardTopY = tester.getTopLeft(find.byType(OthelloBoardWidget)).dy;
    final youTopY = tester.getTopLeft(find.textContaining('You (')).dy;
    expect(aiTopY, lessThan(boardTopY));
    expect(youTopY, greaterThan(boardTopY));

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(losingSq));
    await tester.pump();
    await tester.tap(cells.at(losingSq));
    await tester.pump();
    // Practice mode enforces 1-second gap before AI replies!
    if (find.textContaining('AI replying').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('AI replying'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
    } else if (find.text('PASS').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 1100));
    }

    // Move was allowed to play out: game ended with mistake warning, Undo, and Retry button (no DEFEAT/VICTORY banner).
    expect(find.textContaining('Mistake on ${squareName(losingSq)}'), findsOneWidget);
    expect(find.textContaining('Mistakes: 1'), findsOneWidget);
    expect(find.text('DEFEAT'), findsNothing);
    expect(find.text('VICTORY!'), findsNothing);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(SolvedPuzzleStore.instance.isSolved(p8.id), isFalse);

    // Retry resets board and playing the winning move solves it.
    await tester.ensureVisible(find.text('Retry'));
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.textContaining('Mistakes: 0'), findsOneWidget);

    await tester.ensureVisible(cells.at(winningSq));
    await tester.pump();
    await tester.tap(cells.at(winningSq));
    await tester.pump();
    if (find.text('PASS').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 1100));
    } else if (find.textContaining('AI replying').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 1100));
    }
    // Wait for any milestone FX hold + PASS / AI reply before final forced move.
    for (var step = 0; step < 3; step++) {
      if (find.text('PASS').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 1100));
      } else if (find.textContaining('AI replying').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 1100));
      } else if (find.textContaining('Solved!').evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 1400));
      } else {
        break;
      }
    }
    // If opponent passes with 1 empty square left, play the final forced move.
    if (find.textContaining('Solved!').evaluate().isEmpty) {
      await tester.ensureVisible(cells.at(losingSq));
      await tester.pump();
      await tester.tap(cells.at(losingSq));
      await tester.pump();
      if (find.textContaining('AI replying').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 1100));
      }
    }
    expect(find.textContaining('Solved!'), findsOneWidget);
    expect(SolvedPuzzleStore.instance.isSolved(p8.id), isTrue);
  });

  testWidgets('GameScreen shows PASS banner and holds 1 second on forced pass', (tester) async {
    final engine = createOthelloEngine();
    final b2Puzzles =
        (await tester.runAsync(() => loadTierPuzzles(kEndgameTiers.first)))!;

    late ({BigInt black, BigInt white, PlayerColor turn, int? lastMove}) passState;
    int? passMoveSq;
    for (final p in b2Puzzles) {
      final st = replayTranscript(engine, p.transcript);
      final me = st.turn == PlayerColor.black ? st.black : st.white;
      final opp = st.turn == PlayerColor.black ? st.white : st.black;
      var legal = engine.legalMoves(me, opp);
      while (legal != BigInt.zero) {
        final sq = legal.bitLength - 1;
        legal &= ~(BigInt.one << sq);
        final app = engine.applyMove(me, opp, sq);
        final nextB = st.turn == PlayerColor.black ? app.nextMe : app.nextOpp;
        final nextW = st.turn == PlayerColor.black ? app.nextOpp : app.nextMe;
        final hasMilestone = totalBlockingFxMs(detectBoardFxSequence(
              oldBlack: st.black,
              oldWhite: st.white,
              newBlack: nextB,
              newWhite: nextW,
              moveSq: sq,
              gameFinished: false,
            )) >
            0;
        if (!hasMilestone &&
            engine.legalMoves(app.nextOpp, app.nextMe) == BigInt.zero &&
            engine.legalMoves(app.nextMe, app.nextOpp) != BigInt.zero) {
          passState = st;
          passMoveSq = sq;
          break;
        }
      }
      if (passMoveSq != null) break;
    }
    expect(passMoveSq, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.vsCpu,
          format: GameFormat.standard5m,
          humanColor: passState.turn,
          initialBlack: passState.black,
          initialWhite: passState.white,
          initialTurn: passState.turn,
        ),
      ),
    );
    await tester.pump();

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(passMoveSq!));
    await tester.pump();
    await tester.tap(cells.at(passMoveSq));
    await tester.pump();

    // PASS banner shows immediately and holds through 500ms, clearing after 1s.
    expect(find.text('PASS'), findsOneWidget);
    expect(find.textContaining('Pass!'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('PASS'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('PASS'), findsNothing);
  });

  testWidgets('GameScreen enforces 0.75s AI gap, never rewinds clock on Undo, and pauses clock in background',
      (tester) async {
    final engine = createOthelloEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.vsCpu,
          format: GameFormat.standard5m,
          cpuLevel: 1, // Club
          humanColor: PlayerColor.black,
          timeControl: const TimeControl(baseMs: 3000, incrementMs: 0),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('0:03'), findsNWidgets(2));

    // Spend 1.0s on Black's clock (3000ms -> 2000ms = 0:02) before making a move.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('0:02'), findsOneWidget);
    expect(find.text('0:03'), findsOneWidget);

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    // Play Black's first move on C4 (sq 19).
    await tester.ensureVisible(cells.at(19));
    await tester.pump();
    await tester.tap(cells.at(19));
    await tester.pump();

    // AI should still be holding at 400ms (0.75s gap) before replying.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('AI thinking...'), findsOneWidget);

    // After 0.75s gap completes, AI plays move 2 (triggers a 1.55s opening animation that freezes clocks).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(find.text('AI thinking...'), findsNothing);
    expect(find.text('0:02'), findsOneWidget); // Black spent 1s -> 2.0s (0:02)

    // Wait for the move-2 opening animation hold (1610ms) to complete; clocks stay frozen during it!
    await tester.pump(const Duration(milliseconds: 1650));
    expect(find.text('0:02'), findsOneWidget); // Still 0:02 because clocks froze during opening FX!

    // Spend another 1.0s on Black's clock (2000ms -> 1000ms = 0:01).
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('0:01'), findsOneWidget);

    // Tapping Undo reverts the board moves WITHOUT rewinding Black's clock back to 0:03!
    await tester.ensureVisible(find.byTooltip('Undo'));
    await tester.pump();
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(find.text('0:01'), findsOneWidget); // Black clock did NOT roll back!

    // Backgrounding the app must pause the clock completely (even after 5 full seconds).
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('0:01'), findsOneWidget);
    expect(find.text('White wins on time'), findsNothing);

    // Returning to foreground resumes the clock; after 1.25s Black times out.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 1250));
    expect(find.text('White wins on time'), findsOneWidget);

    // After a timeout loss, Undo is disabled and cannot rewind the expired clock.
    await tester.ensureVisible(find.byTooltip('Undo'));
    await tester.pump();
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(find.text('White wins on time'), findsOneWidget);
  });

  testWidgets('Omni AI Assistant skips symmetric Move 1, recommends on Move 2+, and toggles cleanly',
      (tester) async {
    final engine = createOthelloEngine();
    // 1. Standard 4-disc start: all 4 opening moves are symmetric, so Assistant stays off on Move 1.
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.vsCpu,
          format: GameFormat.standard5m,
          cpuLevel: 1, // Club
          humanColor: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();
    expect(find.byTooltip('AI Assistant'), findsOneWidget);
    expect(find.byIcon(Icons.smart_toy), findsOneWidget);
    expect(find.text('Assistant'), findsNothing);
    expect(find.text('Resign'), findsNothing);
    expect(find.textContaining('Red dot on board'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<OthelloBoardWidget>(find.byType(OthelloBoardWidget)).assistMoveSq, isNull);

    // 2. Move 3 (after 1. F5 2. D6 Perpendicular Opening): Assistant highlights a legal move in red.
    final m1 = engine.applyMove(kInitialBlack, kInitialWhite, parseSquareName('F5'));
    final m2 = engine.applyMove(m1.nextOpp, m1.nextMe, parseSquareName('D6'));
    final postBlack = m2.nextOpp;
    final postWhite = m2.nextMe;

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          key: const ValueKey('assist_move3'),
          engine: engine,
          mode: MatchMode.vsCpu,
          format: GameFormat.standard5m,
          cpuLevel: 1, // Club
          humanColor: PlayerColor.black,
          initialBlack: postBlack,
          initialWhite: postWhite,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();

    for (var i = 0; i < 60; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      final bw = tester.widget<OthelloBoardWidget>(find.byType(OthelloBoardWidget));
      if (bw.assistMoveSq != null) break;
    }

    final boardWidget = tester.widget<OthelloBoardWidget>(find.byType(OthelloBoardWidget));
    expect(boardWidget.assistMoveSq, isNotNull);
    final legal = engine.legalMoves(postBlack, postWhite);
    expect(hasBit(legal, boardWidget.assistMoveSq!), isTrue);

    await tester.ensureVisible(find.byTooltip('AI Assistant'));
    await tester.pump();
    await tester.tap(find.byTooltip('AI Assistant'));
    await tester.pump();
    expect(find.byIcon(Icons.smart_toy_outlined), findsOneWidget);
    final boardOff = tester.widget<OthelloBoardWidget>(find.byType(OthelloBoardWidget));
    expect(boardOff.assistMoveSq, isNull);
  });

  testWidgets('Settings tab replaces Modes & Arena, switches themes live, and shows About & Support',
      (tester) async {
    AppThemeStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    await tester.pumpWidget(OthelloProApp(engine: engine));

    expect(find.text('Modes & Arena'), findsNothing);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Cyberpunk Overdrive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cyberpunk Overdrive'));
    await tester.pumpAndSettle();
    expect(AppThemeStore.instance.boardTheme, BoardThemeId.cyberpunkNeon);
    expect(AppThemeStore.instance.discTheme, DiscThemeId.cyberpunkGlass);

    await tester.ensureVisible(find.text('Preview Corner FX'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview Corner FX'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('CORNER LOCKED!'), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Support Development'));
    expect(find.textContaining('ko-fi.com/kaliansh'), findsOneWidget);
    await tester.ensureVisible(find.text('Built by @localhost-server'));
    expect(find.text('More Open-Source Projects'), findsNothing);
    expect(find.text('Contact Developer'), findsNothing);

    AppThemeStore.instance.resetForTesting();
  });

  testWidgets('Corner capture freezes both clocks and holds opponent turn until animation finishes',
      (tester) async {
    AppThemeStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    // Position where Black can capture corner A1 (sq 0) by flipping White at B1 (sq 1) against Black at C1 (sq 2),
    // and White has a legal reply at D1 (sq 3) so the game stays live.
    final initBlack = bitAt(2) | bitAt(10) | bitAt(28);
    final initWhite = bitAt(1) | bitAt(11) | bitAt(27);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.passAndPlay,
          format: GameFormat.standard5m,
          timeControl: const TimeControl(baseMs: 3000, incrementMs: 0),
          initialBlack: initBlack,
          initialWhite: initWhite,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('0:03'), findsNWidgets(2));

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(0)); // Corner A1
    await tester.pump();
    await tester.tap(cells.at(0));
    await tester.pump();

    // Corner animation is active, clocks are frozen at 0:03, and White cannot move yet!
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('CORNER LOCKED!'), findsOneWidget);
    expect(find.text('0:03'), findsNWidgets(2));
    final bwDuringFx = tester.widget<OthelloBoardWidget>(board);
    expect(bwDuringFx.interactive, isFalse);

    // Wait past the 1150ms + 40ms animation hold -> turn unlocks cleanly & White's clock resumes.
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('CORNER LOCKED!'), findsNothing);
    final bwAfterFx = tester.widget<OthelloBoardWidget>(board);
    expect(bwAfterFx.interactive, isTrue);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('0:02'), findsOneWidget); // White's clock now ticks down cleanly
    expect(find.text('0:03'), findsOneWidget); // Black's clock untouched
  });

  testWidgets('Completing an end-to-end interior horizontal row triggers BOARD SPLIT animation and holds turn',
      (tester) async {
    AppThemeStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    // Row 4 (row idx 3: sq 24..31): Black on 24..28, White on 29..30; Black plays H4 (sq 31) to own all 8!
    // Give White an extra disc on 36 (E5) and Black on 44 (E6) so White has a legal reply after.
    final initBlack = bitAt(24) | bitAt(25) | bitAt(26) | bitAt(27) | bitAt(28) | bitAt(44);
    final initWhite = bitAt(29) | bitAt(30) | bitAt(36);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.passAndPlay,
          format: GameFormat.standard5m,
          timeControl: const TimeControl(baseMs: 3000, incrementMs: 0),
          initialBlack: initBlack,
          initialWhite: initWhite,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(31)); // H4 completes Row 4 end-to-end
    await tester.pump();
    await tester.tap(cells.at(31));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('BOARD SPLIT!'), findsOneWidget);
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isFalse);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('BOARD SPLIT!'), findsNothing);
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isTrue);
  });

  testWidgets('Simultaneous horizontal + vertical interior board split triggers HYPER BEAM and holds turn',
      (tester) async {
    AppThemeStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    // Intersection E4 (sq 28 = row 3, col 4):
    // Row 4 (24..31): Black on 24..26, 30..31; White on 27, 29.
    // Col E (4,12,20,28,36,44,52,60): Black on 4, 12, 44, 52, 60; White on 20, 36.
    // Playing E4 (sq 28) flips 27, 29, 20, 36 -> owns ALL 8 of Row 4 AND ALL 8 of Col E at once!
    // Add White on 35 (D5) so White has a legal reply at C5 (sq 34) / C4 etc.
    final initBlack = bitAt(24) |
        bitAt(25) |
        bitAt(26) |
        bitAt(30) |
        bitAt(31) |
        bitAt(4) |
        bitAt(12) |
        bitAt(44) |
        bitAt(52) |
        bitAt(60);
    final initWhite = bitAt(27) | bitAt(29) | bitAt(20) | bitAt(36) | bitAt(35);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.passAndPlay,
          format: GameFormat.standard5m,
          timeControl: const TimeControl(baseMs: 3000, incrementMs: 0),
          initialBlack: initBlack,
          initialWhite: initWhite,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(28)); // E4 completes Row 4 + Col E simultaneously!
    await tester.pump();
    await tester.tap(cells.at(28));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('HYPER BEAM!'), findsOneWidget);
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isFalse);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('HYPER BEAM!'), findsNothing);
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isTrue);
  });

  testWidgets('Multi-milestone move plays animations one by one in sequence while keeping clocks frozen',
      (tester) async {
    AppThemeStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    // Black plays corner A1 (sq 0), flipping White at B1 (sq 1) against Black on C1..H1 (sq 2..7),
    // simultaneously achieving BOTH:
    //   1) CORNER LOCKED! (1150ms)
    //   2) EDGE DOMINATED! (1250ms, all 8 squares of Top Edge A1..H1)
    // Give White an extra disc at E5 (36) and Black at E6 (44) so White has a legal reply after.
    final initBlack = bitAt(2) | bitAt(3) | bitAt(4) | bitAt(5) | bitAt(6) | bitAt(7) | bitAt(44);
    final initWhite = bitAt(1) | bitAt(36);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.passAndPlay,
          format: GameFormat.standard5m,
          timeControl: const TimeControl(baseMs: 4000, incrementMs: 0),
          initialBlack: initBlack,
          initialWhite: initWhite,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('0:04'), findsNWidgets(2));

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(0)); // A1: Corner + Full Top Edge combo!
    await tester.pump();
    await tester.tap(cells.at(0));
    await tester.pump();

    // Step 1 of combo: CORNER LOCKED! + COMBO 1/2, clocks frozen & board locked
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('COMBO 1/2'), findsOneWidget);
    expect(find.text('CORNER LOCKED!'), findsOneWidget);
    expect(find.text('0:04'), findsNWidgets(2));
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isFalse);

    // Step 2 of combo (after 1150ms): EDGE DOMINATED! + COMBO 2/2, clocks STILL frozen & board locked
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('COMBO 2/2'), findsOneWidget);
    expect(find.text('EDGE DOMINATED!'), findsOneWidget);
    expect(find.text('0:04'), findsNWidgets(2));
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isFalse);

    // After full combo completes: badges clear & turn unlocks cleanly
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.text('EDGE DOMINATED!'), findsNothing);
    expect(tester.widget<OthelloBoardWidget>(board).interactive, isTrue);
  });

  testWidgets('Losing against AI shows DEFEAT instead of VICTORY', (tester) async {
    AppThemeStore.instance.resetForTesting();
    final engine = createOthelloEngine();
    // 63 discs on board: White leads 50-13; Black (You) plays the final empty square sq 63 (H8),
    // flipping 1 disc (sq 62) so final score is White 49 - Black 15 -> human loses!
    final allExcept63 = (BigInt.one << 63) - BigInt.one;
    final initBlack = bitAt(61); // 1 black disc at F8
    final initWhite = allExcept63 ^ initBlack; // 62 white discs including G8 (62)

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.vsCpu,
          format: GameFormat.standard5m,
          cpuLevel: 1,
          humanColor: PlayerColor.black,
          initialBlack: initBlack,
          initialWhite: initWhite,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(63));
    await tester.pump();
    await tester.tap(cells.at(63));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 2500));
    // After any corner/edge combo clears, finale must be DEFEAT and NEVER VICTORY!
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('VICTORY!'), findsNothing);
    expect(find.textContaining('White wins'), findsOneWidget);
    // Also verify detectBoardFxSequence directly returns defeatPulse for this loss
    final seq = detectBoardFxSequence(
      oldBlack: initBlack,
      oldWhite: initWhite,
      newBlack: initBlack | bitAt(62) | bitAt(63),
      newWhite: initWhite ^ bitAt(62),
      moveSq: 63,
      gameFinished: true,
      humanColor: PlayerColor.black,
    );
    expect(seq.last.kind, BoardFxKind.defeatPulse);
    expect(seq.last.label, 'DEFEAT');
  });

  test('Opening book entries are all legal, unique, symmetry-invariant, and support transpositions', () {
    final engine = createOthelloEngine();
    final map = buildOpeningLookupMap(engine);
    expect(map.length, kOthelloOpenings.length);

    OthelloOpening? replayLookup(String moves) {
      var b = kInitialBlack;
      var w = kInitialWhite;
      var turn = PlayerColor.black;
      for (var i = 0; i + 1 < moves.length; i += 2) {
        final sq = parseSquareName(moves.substring(i, i + 2));
        final me = turn == PlayerColor.black ? b : w;
        final opp = turn == PlayerColor.black ? w : b;
        final app = engine.applyMove(me, opp, sq);
        expect(app.flips != BigInt.zero, isTrue, reason: 'Illegal move $moves at $i');
        if (turn == PlayerColor.black) {
          b = app.nextMe;
          w = app.nextOpp;
        } else {
          w = app.nextMe;
          b = app.nextOpp;
        }
        turn = turn.opposite;
      }
      return lookupOpeningAtPosition(engine, b, w, turn);
    }

    // All 4 rotations/mirrors of Perpendicular (including user screenshot E6 F4 & D3 C5)
    for (final seq in ['f5d6', 'e6f4', 'd3c5', 'c4e3']) {
      expect(replayLookup(seq)?.name, 'Perpendicular', reason: seq);
    }
    // Diagonal & Parallel symmetries
    expect(replayLookup('f5f6')?.name, 'Diagonal');
    expect(replayLookup('c4c3')?.name, 'Diagonal');
    expect(replayLookup('f5f4')?.name, 'Parallel');
    // Verify complete 121-opening catalog size, uniqueness, and no 'OPENING' suffix in any banner
    expect(kOthelloOpenings.length, 121);
    for (final op in kOthelloOpenings) {
      expect(op.bannerTitle.contains('OPENING'), isFalse, reason: op.bannerTitle);
    }
    // Exact Rabbit (Move 5), Rose (Move 10), Wild Rabbit (Move 3), Dragon (Move 4)
    expect(replayLookup('f5d6c5f4e3')?.name, 'Rabbit');
    expect(replayLookup('c4e3f4c5d6f3e6c3d3e2')?.name, 'Rose');
    expect(replayLookup('f5d6c5f4e3c6d3f6e6d7')?.name, 'Rose');
    expect(replayLookup('f5d6c6')?.name, 'Wild Rabbit');
    expect(replayLookup('f5d6c3f4')?.name, 'Dragon');
    expect(replayLookup('f5d6c3f4f6d3f3b3')?.name, 'Fuujin');
    // Move-3 Cat Category & Move-4 Tiger Dog Category
    expect(replayLookup('d3c5e6')?.name, 'Cat Category');
    expect(replayLookup('d3c5f6f3')?.name, 'Tiger Dog Category');
    expect(replayLookup('f5d6c3f3')?.name, 'Tiger Dog Category');
    // Horse, Mouse, Shrimp, Crayfish, Swallow
    expect(replayLookup('f5d6c5f4d3')?.name, 'Horse');
    expect(replayLookup('c4c5d6c3e6')?.name, 'Mouse');
    expect(replayLookup('f5f4e3f6d3')?.name, 'Mouse');
    expect(replayLookup('c4c5d6c3e6')?.emblemAsset, 'assets/images/openings/opening_mouse.png');
    expect(replayLookup('f5d6c3d3c6')?.name, 'Shrimp');
    expect(replayLookup('f5d6c3d3c5')?.name, 'Crayfish');
    expect(replayLookup('c4e3f5b4f3')?.name, 'Swallow');
    // Tiger (Many Blacks), Mako Tiger, Banana, Tama Plaza, Logistello
    expect(replayLookup('f5d6c3d3c4f4c5')?.name, 'Tiger(Many Blacks)');
    expect(replayLookup('d3c5f6f5e6e3d6')?.name, 'Tiger(Many Blacks)');
    expect(replayLookup('f5d6c3d3c4f4c5b5')?.name, 'Mako Tiger');
    expect(replayLookup('f5d6c3d3c4f4c5b4')?.name, 'Banana');
    expect(replayLookup('f5d6c3d3c4f4c5b4')?.emblemAsset, 'assets/images/openings/opening_banana.png');
    expect(replayLookup('f5d6c3d3c4f4f6f3e6e7f7')?.name, 'Tama Plaza');
    expect(replayLookup('f5d6c3d3c4f4f6f3e6e7c6')?.name, 'Logistello');
    // No Rabbit, Crane, Owaku, Mimura, Ralle
    expect(replayLookup('f5d6c5b4')?.name, 'No Rabbit');
    expect(replayLookup('f5d6c5f4d7')?.name, 'Crane');
    expect(replayLookup('c4e3f4c5e2')?.name, 'Crane');
    expect(replayLookup('f5d6c5f4d7')?.emblemAsset, 'assets/images/openings/opening_crane.png');
    expect(replayLookup('f5d6c5f4e3f6f3')?.name, 'Owaku');
    expect(replayLookup('f5d6c5f4e3d3')?.name, 'Mimura');
    expect(replayLookup('c4e3f4c5d6e6')?.name, 'Mimura');
    expect(replayLookup('f5d6c5f4e3c6d3f3')?.name, 'Ralle');
    expect(replayLookup('c4e3f4c5d6f3e6c6')?.name, 'Ralle');
    // Diagonal lines: Rose-v-Toth, Aircraft/Feldborg, Sailboat, Bat (Kling), Tank, Sand Snake
    expect(replayLookup('c4c3d3c5d6f4f5')?.name, 'Rose-v-Toth');
    expect(replayLookup('f5f6e6f4e3c5c4')?.name, 'Rose-v-Toth');
    expect(replayLookup('c4c3d3c5d6f4f5d2b5')?.name, 'Aircraft/Feldborg');
    expect(replayLookup('c4c3d3c5d6f4f5d2b5')?.emblemAsset, 'assets/images/openings/opening_aircraft.png');
    expect(replayLookup('c4c3d3c5d6f4f5d2g4d7')?.name, 'Sailboat');
    expect(replayLookup('c4c3d3c5d6f4f5d2g4d7')?.emblemAsset, 'assets/images/openings/opening_sailboat.png');
    expect(replayLookup('c4c3d3c5d6f4b4e3b3')?.name, 'Bat (Kling Alternative)');
    expect(replayLookup('c4c3d3c5d6f4b4c6b5b3b6e3c2a4a5a6d2')?.name, 'Bat (Kling Continuation)');
    expect(replayLookup('f5f6e6f4e3c5c6d6e7')?.name, 'Tank');
    expect(replayLookup('f5f6e6f4e3c5c6d6e7')?.emblemAsset, 'assets/images/openings/opening_tank.png');
    expect(replayLookup('c4c3d3c5b3f4c6')?.name, 'Sand Snake');
    expect(replayLookup('f5f6e6d6f7e3c6')?.name, 'Sand Snake');
    // Deepest 21-ply F.A.T. Draw + Chicken + Tiger transposition
    expect(replayLookup('c4e3f6e6f5c5c3c6d3d2e2b3c1c2b4a3a5b5a6a4a2')?.name, 'F.A.T. Draw');
    expect(replayLookup('c4e3f6e6f5c5f4g6f7d6')?.name, 'Chicken');
    expect(replayLookup('c4e3f6e6f5c5f4g6f7d6')?.emblemAsset, 'assets/images/openings/opening_chicken.png');
    expect(replayLookup('f5d6c4d3c3')?.name, 'Tiger');
    expect(replayLookup('c4c3d3c5d6')?.name, 'Cow');
    expect(replayLookup('c4c3d3c5f6')?.name, 'Buffalo/Kenichi Variation');
    expect(replayLookup('c4c3d3c5b3')?.name, 'Snake/Peasant');
    expect(replayLookup('f5d6c3d3c4f4c5b3c2')?.name, 'Rose-Bill');
  });

  testWidgets('GameScreen triggers live Perpendicular and Tiger hologram animations with no lingering bottom pill',
      (tester) async {
    final engine = createOthelloEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.passAndPlay,
          format: GameFormat.standard5m,
        ),
      ),
    );
    await tester.pump();

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));

    Future<void> play(String sqName) async {
      final sq = parseSquareName(sqName);
      await tester.ensureVisible(cells.at(sq));
      await tester.pump();
      await tester.tap(cells.at(sq));
      await tester.pump();
    }

    // Play 1. E6 2. F4 -> Perpendicular (exact line from screenshot!)
    await play('E6');
    await play('F4');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('PERPENDICULAR'), findsOneWidget);
    expect(find.text('Perpendicular'), findsNothing); // No bottom pill!

    // Mid-animation, taps must be held so the next move cannot cut off the opening animation.
    await play('C3');
    expect(find.text('TIGER CATEGORY'), findsNothing);
    expect(find.text('PERPENDICULAR'), findsOneWidget);

    // Let opening banner & hold (1550+60ms) settle cleanly -> nothing remains on screen.
    await tester.pump(const Duration(milliseconds: 1450));
    expect(find.text('PERPENDICULAR'), findsNothing);
    expect(find.text('Perpendicular'), findsNothing);

    // Continue canonical Tiger (E6 F4 C3 C4 D3)
    await play('C3'); // Tiger Category
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('TIGER CATEGORY'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1450));
    expect(find.text('TIGER CATEGORY'), findsNothing);

    await play('C4');
    await play('D3'); // Tiger!
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('TIGER'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1650));
    expect(find.text('TIGER'), findsNothing);
    expect(find.text('Perpendicular · Tiger'), findsNothing);
  });

  testWidgets('PASS banner waits strictly until Hyper Beam animation finishes before appearing',
      (tester) async {
    final engine = createOthelloEngine();
    // Row 4 (r=3: sq 24..31) and Col D (c=3: sq 3,11,19,27,35,43,51,59) intersect at D4 (sq 27).
    // Top row A1..F1 (sq 0..5) are Black and G1(6) is White with H1(7) empty:
    // White has 0 legal moves (G1 only borders Black on F1..A1 hitting the edge),
    // while Black still has a legal move at H1(7) -> triggers BOTH HYPER BEAM! and forced PASS!
    BigInt black = bitAt(24) | bitAt(25) | bitAt(28) | bitAt(29) | bitAt(30) | bitAt(31) |
        bitAt(3) | bitAt(11) | bitAt(35) | bitAt(43) | bitAt(51) | bitAt(59) |
        bitAt(0) | bitAt(1) | bitAt(2) | bitAt(4) | bitAt(5);
    BigInt white = bitAt(26) | bitAt(19) | bitAt(6);
    // Verify Black at D4(27) flips C4+D3, leaving White with 0 legal moves and Black with legal moves.
    final app = engine.applyMove(black, white, 27);
    expect(app.flips != BigInt.zero, isTrue);
    expect(engine.legalMoves(app.nextOpp, app.nextMe), BigInt.zero);
    expect(engine.legalMoves(app.nextMe, app.nextOpp) != BigInt.zero, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.passAndPlay,
          format: GameFormat.standard5m,
          initialBlack: black,
          initialWhite: white,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();

    final board = find.byType(OthelloBoardWidget);
    final cells = find.descendant(of: board, matching: find.byType(GestureDetector));
    await tester.ensureVisible(cells.at(27));
    await tester.pump();
    await tester.tap(cells.at(27));
    await tester.pump();

    // During HYPER BEAM! (1450ms), PASS must NOT appear behind or on top of it!
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('HYPER BEAM!'), findsOneWidget);
    expect(find.text('PASS'), findsNothing);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('HYPER BEAM!'), findsOneWidget);
    expect(find.text('PASS'), findsNothing);

    // Strictly AFTER Hyper Beam finishes (1450+60ms), PASS appears cleanly!
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('HYPER BEAM!'), findsNothing);
    expect(find.text('PASS'), findsOneWidget);

    // PASS clears cleanly after 1 second.
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('PASS'), findsNothing);
  });

  testWidgets('Hint Heatmap and AI Assistant use unified Omni analysis and always agree on best move',
      (tester) async {
    final engine = createOthelloEngine();
    // Play 2 moves from standard start so we have a real mid-opening decision with multiple moves.
    final m1 = engine.applyMove(kInitialBlack, kInitialWhite, 19); // Black C4
    final m2 = engine.applyMove(m1.nextOpp, m1.nextMe, 18); // White C3
    final b = m2.nextOpp;
    final w = m2.nextMe;

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          engine: engine,
          mode: MatchMode.vsCpu,
          format: GameFormat.standard5m,
          cpuLevel: 7,
          humanColor: PlayerColor.black,
          initialBlack: b,
          initialWhite: w,
          initialTurn: PlayerColor.black,
        ),
      ),
    );
    await tester.pump();

    // Open Board Tools menu and enable Hint Heatmap.
    await tester.tap(find.byTooltip('Board Tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show Hint Heatmap'));
    await tester.pump();

    // Let unified Omni isolate finish.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2400)));
    await tester.pump();

    final board = tester.widget<OthelloBoardWidget>(find.byType(OthelloBoardWidget));
    expect(board.showHeatmap, isTrue);
    expect(board.moveScores, isNotNull);
    expect(board.moveScores!.isNotEmpty, isTrue);
    expect(board.assistMoveSq, isNotNull);
    expect(board.bestMoveHint, equals(board.assistMoveSq));

    final maxScore = board.moveScores!.values.reduce((x, y) => x >= y ? x : y);
    expect(board.moveScores![board.assistMoveSq!], equals(maxScore));
  });
}
