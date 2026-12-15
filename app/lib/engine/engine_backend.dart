import 'othello_types.dart';

abstract class OthelloEngine {
  String get backendName;
  BigInt legalMoves(BigInt me, BigInt opp);
  ({BigInt flips, BigInt nextMe, BigInt nextOpp}) applyMove(
    BigInt me,
    BigInt opp,
    int sq,
  );
  int evaluateHeuristic(BigInt black, BigInt white, PlayerColor turn);
  EngineSearchResult search(
    BigInt black,
    BigInt white,
    PlayerColor turn,
    int level, {
    int maxTimeMs = 400,
  });
  Map<int, int> analyzeMoves(
    BigInt black,
    BigInt white,
    PlayerColor turn, {
    int depth = 4,
  });
  XotOpening generateXot({int seed = 0, int plies = 8});
  void clearTable();
  void cancelSearches();
  int searchGen();
}
