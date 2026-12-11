enum PlayerColor {
  black,
  white;

  PlayerColor get opposite =>
      this == PlayerColor.black ? PlayerColor.white : PlayerColor.black;

  int get code => this == PlayerColor.black ? 0 : 1;

  String get label => this == PlayerColor.black ? 'Black' : 'White';
}

enum GameFormat {
  standard5m('reversi', 'Othello 5m', 300000),
  blitz1m('reversi1', 'Othello 1m', 60000),
  xot('reversix', 'Othello XOT', 300000);

  const GameFormat(this.id, this.title, this.defaultBaseMs);
  final String id;
  final String title;
  final int defaultBaseMs;
}

class TimeControl {
  const TimeControl({
    this.baseMs = 300000,
    this.incrementMs = 0,
    this.byoyomiMs = 0,
  });

  final int baseMs;
  final int incrementMs;
  final int byoyomiMs;

  String describe() {
    final mins = baseMs ~/ 60000;
    if (incrementMs > 0) return '${mins}m + ${incrementMs ~/ 1000}s';
    if (byoyomiMs > 0) return '${mins}m / ${byoyomiMs ~/ 1000}s byo';
    return '${mins}m';
  }
}

class CpuProfile {
  const CpuProfile(
    this.level,
    this.name,
    this.subtitle, {
    int? engineLevel,
  }) : engineLevel = engineLevel ?? level;

  final int level;
  final int engineLevel;
  final String name;
  final String subtitle;
}

const List<CpuProfile> kCpuProfiles = [
  CpuProfile(1, 'Club', 'Depth 4 + 6-empty exact solve', engineLevel: 4),
  CpuProfile(2, 'Advanced', 'Depth 6 + 10-empty exact solve', engineLevel: 5),
  CpuProfile(3, 'Master', 'Depth 9 + 14-empty exact solve', engineLevel: 6),
  CpuProfile(4, 'Grandmaster', 'Depth 12 + 16-empty exact solve', engineLevel: 7),
  CpuProfile(5, 'Unbeatable v1', '14-ply PVS + 18-empty exact solver', engineLevel: 8),
  CpuProfile(6, 'Unbeatable v2', '18-ply MPC+PVS + 20-empty exact / 24-WLD', engineLevel: 9),
  CpuProfile(7, 'Omni', '12-Stage Edax Neural + 6-Core Lazy SMP', engineLevel: 10),
];

class EngineSearchResult {
  const EngineSearchResult({
    required this.bestMove,
    required this.scoreCp,
    required this.exactDiff,
    required this.isExact,
    required this.depthReached,
    required this.nodesSearched,
  });

  final int bestMove; // 0..63 or -1
  final int scoreCp; // side-to-move centipawn-style eval
  final int exactDiff;
  final bool isExact;
  final int depthReached;
  final int nodesSearched;
}

class MoveHistoryEntry {
  const MoveHistoryEntry({
    required this.sq,
    required this.mover,
    required this.evalBlackCp,
    required this.bestSq,
    required this.evalLossCp,
  });

  final int sq;
  final PlayerColor mover;
  final int evalBlackCp;
  final int bestSq;
  final int evalLossCp;

  bool get isBlunder => evalLossCp >= 250;
  bool get isInaccuracy => evalLossCp >= 100 && evalLossCp < 250;
}

class XotOpening {
  const XotOpening({
    required this.black,
    required this.white,
    required this.turn,
    required this.moves,
  });

  final BigInt black;
  final BigInt white;
  final PlayerColor turn;
  final List<int> moves;
}

String squareName(int sq) {
  if (sq < 0 || sq >= 64) return 'PASS';
  final col = String.fromCharCode('A'.codeUnitAt(0) + (sq % 8));
  final row = (sq ~/ 8) + 1;
  return '$col$row';
}

int parseSquareName(String s) {
  final clean = s.trim().toUpperCase();
  if (clean.length < 2) return -1;
  final col = clean.codeUnitAt(0) - 'A'.codeUnitAt(0);
  final row = int.tryParse(clean.substring(1)) ?? -1;
  if (col < 0 || col >= 8 || row < 1 || row > 8) return -1;
  return (row - 1) * 8 + col;
}

int popCount64(BigInt b) {
  var v = b.toUnsigned(64);
  var count = 0;
  while (v > BigInt.zero) {
    v &= v - BigInt.one;
    count++;
  }
  return count;
}

BigInt bitAt(int sq) => BigInt.one << sq;

bool hasBit(BigInt board, int sq) => ((board >> sq) & BigInt.one) == BigInt.one;

final BigInt kInitialBlack = bitAt(28) | bitAt(35);
final BigInt kInitialWhite = bitAt(27) | bitAt(36);
