import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/opening_book.dart';
import '../../engine/othello_types.dart';
import '../../theme/app_theme_store.dart';
import '../../theme/sound_effects.dart';
import 'opening_fx_overlay.dart';

enum BoardFxKind {
  flipGlow,
  cornerCapture,
  trapPunished,
  fourCornerCrown,
  fullEdge,
  fortress,
  powerLine,
  hyperBeam,
  diagonalSlash,
  crossfire,
  megaFlip,
  comebackSurge,
  bonusTurn,
  perfectDraw,
  victoryBurst,
  defeatPulse,
}

enum BoardEdge { top, bottom, left, right }

class BoardSpecialFx {
  const BoardSpecialFx({
    required this.kind,
    required this.originSq,
    required this.isBlackMover,
    this.flippedMask,
    this.edge,
    this.lineIsRow = true,
    this.lineIndex = 3,
    this.crossRow,
    this.crossCol,
    this.isMainDiag = true,
    this.label,
    this.flipCount = 0,
    this.durationMs = 450,
  });

  final BoardFxKind kind;
  final int originSq;
  final bool isBlackMover;
  final BigInt? flippedMask;
  final BoardEdge? edge;
  final bool lineIsRow;
  final int lineIndex;
  final int? crossRow;
  final int? crossCol;
  final bool isMainDiag;
  final String? label;
  final int flipCount;
  final int durationMs;

  /// Major tactical milestones freeze both clocks & hold the next turn until done.
  bool get blocksTurn => kind != BoardFxKind.flipGlow;
}

final BigInt _kTopEdgeMask = BigInt.parse('00000000000000FF', radix: 16);
final BigInt _kBottomEdgeMask = BigInt.parse('FF00000000000000', radix: 16);
final BigInt _kLeftEdgeMask = BigInt.parse('0101010101010101', radix: 16);
final BigInt _kRightEdgeMask = BigInt.parse('8080808080808080', radix: 16);
final BigInt _kAllCornersMask = bitAt(0) | bitAt(7) | bitAt(56) | bitAt(63);
final BigInt _kMainDiagMask =
    bitAt(0) | bitAt(9) | bitAt(18) | bitAt(27) | bitAt(36) | bitAt(45) | bitAt(54) | bitAt(63);
final BigInt _kAntiDiagMask =
    bitAt(7) | bitAt(14) | bitAt(21) | bitAt(28) | bitAt(35) | bitAt(42) | bitAt(49) | bitAt(56);

int? _newlyCompletedInteriorRow(BigInt oldSide, BigInt newSide) {
  for (var r = 1; r <= 6; r++) {
    final mask = _kTopEdgeMask << (r * 8);
    if ((oldSide & mask) != mask && (newSide & mask) == mask) {
      return r;
    }
  }
  return null;
}

int? _newlyCompletedInteriorCol(BigInt oldSide, BigInt newSide) {
  for (var c = 1; c <= 6; c++) {
    final mask = _kLeftEdgeMask << c;
    if ((oldSide & mask) != mask && (newSide & mask) == mask) {
      return c;
    }
  }
  return null;
}

int _countFlippedDirections(int originSq, BigInt flippedMask) {
  if (flippedMask == BigInt.zero) return 0;
  final r0 = originSq ~/ 8;
  final c0 = originSq % 8;
  const dirs = [
    (-1, -1),
    (-1, 0),
    (-1, 1),
    (0, -1),
    (0, 1),
    (1, -1),
    (1, 0),
    (1, 1),
  ];
  var count = 0;
  for (final (dr, dc) in dirs) {
    final nr = r0 + dr;
    final nc = c0 + dc;
    if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && hasBit(flippedMask, nr * 8 + nc)) {
      count++;
    }
  }
  return count;
}

int _countFullEdges(BigInt side) {
  var c = 0;
  if ((side & _kTopEdgeMask) == _kTopEdgeMask) c++;
  if ((side & _kBottomEdgeMask) == _kBottomEdgeMask) c++;
  if ((side & _kLeftEdgeMask) == _kLeftEdgeMask) c++;
  if ((side & _kRightEdgeMask) == _kRightEdgeMask) c++;
  return c;
}

List<BoardEdge> _newlyCompletedEdges(BigInt oldSide, BigInt newSide) {
  final edges = <(BoardEdge, BigInt)>[
    (BoardEdge.top, _kTopEdgeMask),
    (BoardEdge.bottom, _kBottomEdgeMask),
    (BoardEdge.left, _kLeftEdgeMask),
    (BoardEdge.right, _kRightEdgeMask),
  ];
  final out = <BoardEdge>[];
  for (final (edge, mask) in edges) {
    if ((oldSide & mask) != mask && (newSide & mask) == mask) {
      out.add(edge);
    }
  }
  return out;
}

/// Returns the total clock-freeze / turn-hold duration for all blocking
/// milestone animations in [sequence].
int totalBlockingFxMs(List<BoardSpecialFx> sequence) {
  var total = 0;
  for (final fx in sequence) {
    if (fx.blocksTurn) total += fx.durationMs;
  }
  return total;
}

/// Shared pure detector returning ALL special milestones achieved on a single
/// move in sequential combo order, used by both [GameScreen] (for exact total
/// clock freeze & turn hold) and [OthelloBoardWidget] (to play each animation
/// one by one).
List<BoardSpecialFx> detectBoardFxSequence({
  required BigInt oldBlack,
  required BigInt oldWhite,
  required BigInt newBlack,
  required BigInt newWhite,
  required int? moveSq,
  required bool gameFinished,
  PlayerColor? humanColor,
}) {
  if (!AppThemeStore.instance.fxEnabled) return const [];
  if (moveSq == null || moveSq < 0 || moveSq >= 64) return const [];

  final oldTotal = popCount64(oldBlack | oldWhite);
  final newTotal = popCount64(newBlack | newWhite);
  if (newTotal != oldTotal + 1) return const [];

  final blackMoved = hasBit(newBlack, moveSq) && !hasBit(oldBlack, moveSq);
  final whiteMoved = hasBit(newWhite, moveSq) && !hasBit(oldWhite, moveSq);
  if (!blackMoved && !whiteMoved) return const [];

  final oldMe = blackMoved ? oldBlack : oldWhite;
  final newMe = blackMoved ? newBlack : newWhite;
  final oldOpp = blackMoved ? oldWhite : oldBlack;
  final newOpp = blackMoved ? newWhite : newBlack;
  final flippedMask = oldOpp & newMe;
  final flipCount = popCount64(flippedMask);

  final seq = <BoardSpecialFx>[];

  // 1. Corner milestone (4-Corner Crown / Trap Punished / Corner Locked)
  final gotAll4Corners = (oldMe & _kAllCornersMask) != _kAllCornersMask &&
      (newMe & _kAllCornersMask) == _kAllCornersMask;
  final isCorner = moveSq == 0 || moveSq == 7 || moveSq == 56 || moveSq == 63;
  if (gotAll4Corners) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.fourCornerCrown,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: flippedMask,
      label: '4-CORNER CROWN!',
      flipCount: flipCount,
      durationMs: 1450,
    ));
  } else if (isCorner) {
    final adjX = switch (moveSq) {
      0 => 9,
      7 => 14,
      56 => 49,
      _ => 54,
    };
    final punishedTrap = hasBit(oldOpp, adjX);
    seq.add(BoardSpecialFx(
      kind: punishedTrap ? BoardFxKind.trapPunished : BoardFxKind.cornerCapture,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: flippedMask,
      label: punishedTrap ? 'TRAP PUNISHED!' : 'CORNER LOCKED!',
      flipCount: flipCount,
      durationMs: punishedTrap ? 1250 : 1150,
    ));
  }

  // 2. Full Edge(s) milestone (even if a corner move completes 2 edges at once!)
  final completedEdges = _newlyCompletedEdges(oldMe, newMe);
  if (completedEdges.isNotEmpty) {
    final totalEdges = _countFullEdges(newMe);
    for (var i = 0; i < completedEdges.length; i++) {
      final isFortress = totalEdges >= 2 && i == completedEdges.length - 1;
      seq.add(BoardSpecialFx(
        kind: isFortress ? BoardFxKind.fortress : BoardFxKind.fullEdge,
        originSq: moveSq,
        isBlackMover: blackMoved,
        flippedMask: seq.isEmpty ? flippedMask : null,
        edge: completedEdges[i],
        label: isFortress ? 'FORTRESS LOCKED!' : 'EDGE DOMINATED!',
        flipCount: flipCount,
        durationMs: isFortress ? 1350 : 1250,
      ));
    }
  }

  // 3. Interior end-to-end horizontal row (2..7) and/or vertical column (B..G)
  final completedRow = _newlyCompletedInteriorRow(oldMe, newMe);
  final completedCol = _newlyCompletedInteriorCol(oldMe, newMe);
  if (completedRow != null && completedCol != null) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.hyperBeam,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: seq.isEmpty ? flippedMask : null,
      crossRow: completedRow,
      crossCol: completedCol,
      label: 'HYPER BEAM!',
      flipCount: flipCount,
      durationMs: 1450,
    ));
  } else if (completedRow != null || completedCol != null) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.powerLine,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: seq.isEmpty ? flippedMask : null,
      lineIsRow: completedRow != null,
      lineIndex: completedRow ?? completedCol!,
      label: 'BOARD SPLIT!',
      flipCount: flipCount,
      durationMs: 1250,
    ));
  }

  // 4. Full 8-square Main and/or Anti-Diagonal secured
  final newMainDiag = (oldMe & _kMainDiagMask) != _kMainDiagMask &&
      (newMe & _kMainDiagMask) == _kMainDiagMask;
  final newAntiDiag = (oldMe & _kAntiDiagMask) != _kAntiDiagMask &&
      (newMe & _kAntiDiagMask) == _kAntiDiagMask;
  if (newMainDiag) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.diagonalSlash,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: seq.isEmpty ? flippedMask : null,
      isMainDiag: true,
      label: 'DIAGONAL SLASH!',
      flipCount: flipCount,
      durationMs: 1250,
    ));
  }
  if (newAntiDiag) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.diagonalSlash,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: seq.isEmpty ? flippedMask : null,
      isMainDiag: false,
      label: 'DIAGONAL SLASH!',
      flipCount: flipCount,
      durationMs: 1250,
    ));
  }

  // 5. Comeback Surge (trailing by >= 8 discs and flipping straight into the lead)
  final oldDiff = popCount64(oldMe) - popCount64(oldOpp);
  final newDiff = popCount64(newMe) - popCount64(newOpp);
  if (oldDiff <= -8 && newDiff > 0) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.comebackSurge,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: seq.isEmpty ? flippedMask : null,
      label: 'COMEBACK SURGE!',
      flipCount: flipCount,
      durationMs: 1200,
    ));
  }

  // 6. Crossfire (3+ distinct compass lines flipped simultaneously; Hyper Beam supersedes it)
  final hasHyperBeam = seq.any((f) => f.kind == BoardFxKind.hyperBeam);
  if (!hasHyperBeam && _countFlippedDirections(moveSq, flippedMask) >= 3) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.crossfire,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: flippedMask,
      label: 'CROSSFIRE!',
      flipCount: flipCount,
      durationMs: 1100,
    ));
  }

  // 7. Mega Flip (6+ discs flipped in a single move)
  if (flipCount >= 6) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.megaFlip,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: flippedMask,
      label: '+$flipCount MEGA FLIP!',
      flipCount: flipCount,
      durationMs: 1050,
    ));
  }

  // 8. End-of-game Finale (Perfect Draw / Victory / Defeat / 2P Winner)
  if (gameFinished) {
    final bCount = popCount64(newBlack);
    final wCount = popCount64(newWhite);
    if (bCount == wCount) {
      seq.add(BoardSpecialFx(
        kind: BoardFxKind.perfectDraw,
        originSq: moveSq,
        isBlackMover: blackMoved,
        label: 'PERFECT DRAW $bCount–$wCount!',
        flipCount: flipCount,
        durationMs: 1450,
      ));
    } else if (humanColor != null) {
      final blackWon = bCount > wCount;
      final humanWon = (humanColor == PlayerColor.black && blackWon) ||
          (humanColor == PlayerColor.white && !blackWon);
      if (humanWon) {
        final isWipeout = (humanColor == PlayerColor.black ? wCount : bCount) == 0;
        seq.add(BoardSpecialFx(
          kind: BoardFxKind.victoryBurst,
          originSq: moveSq,
          isBlackMover: blackWon,
          label: isWipeout ? 'TOTAL WIPEOUT!' : 'VICTORY!',
          flipCount: flipCount,
          durationMs: 1450,
        ));
      } else {
        seq.add(BoardSpecialFx(
          kind: BoardFxKind.defeatPulse,
          originSq: moveSq,
          isBlackMover: blackWon,
          label: 'DEFEAT',
          flipCount: flipCount,
          durationMs: 1350,
        ));
      }
    } else {
      final blackWon = bCount > wCount;
      final isWipeout = newOpp == BigInt.zero;
      seq.add(BoardSpecialFx(
        kind: BoardFxKind.victoryBurst,
        originSq: moveSq,
        isBlackMover: blackWon,
        label: isWipeout
            ? 'TOTAL WIPEOUT!'
            : (blackWon ? 'BLACK WINS!' : 'WHITE WINS!'),
        flipCount: flipCount,
        durationMs: 1450,
      ));
    }
  }

  if (seq.isEmpty && flipCount > 0) {
    seq.add(BoardSpecialFx(
      kind: BoardFxKind.flipGlow,
      originSq: moveSq,
      isBlackMover: blackMoved,
      flippedMask: flippedMask,
      flipCount: flipCount,
      durationMs: 440,
    ));
  }
  return seq;
}

/// Renders a disc using the active [AppThemeStore] disc theme (or an explicit
/// [discThemeOverride] for live theme previews in Settings).
class OmniDiscWidget extends StatelessWidget {
  const OmniDiscWidget({
    super.key,
    required this.isBlack,
    this.size,
    this.isLast = false,
    this.discThemeOverride,
  });

  static const String _blackAsset = 'assets/images/disc_black.png';
  static const String _whiteAsset = 'assets/images/disc_white.png';

  final bool isBlack;
  final double? size;
  final bool isLast;
  final DiscThemeId? discThemeOverride;

  @override
  Widget build(BuildContext context) {
    final theme = discThemeOverride ?? AppThemeStore.instance.discTheme;

    Widget discVisual;
    if (theme == DiscThemeId.omniStudio) {
      discVisual = DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.68),
              blurRadius: 5,
              offset: const Offset(0, 2.5),
            ),
            BoxShadow(
              color: (isBlack ? const Color(0xFFFF6A45) : const Color(0xFF3CEEFF))
                  .withValues(alpha: isBlack ? 0.22 : 0.26),
              blurRadius: 6,
            ),
          ],
        ),
        child: Image.asset(
          isBlack ? _blackAsset : _whiteAsset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
      );
    } else {
      discVisual = CustomPaint(
        painter: _StyledDiscPainter(
          isBlack: isBlack,
          theme: theme,
        ),
        child: const SizedBox.expand(),
      );
    }

    final content = Stack(
      alignment: Alignment.center,
      fit: StackFit.expand,
      children: [
        discVisual,
        if (isLast)
          Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFD873),
                border: Border.all(color: Colors.black54, width: 0.8),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFD166).withValues(alpha: 0.85),
                    blurRadius: 5,
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (size != null) {
      return SizedBox(width: size, height: size, child: content);
    }
    return content;
  }
}

class _StyledDiscPainter extends CustomPainter {
  const _StyledDiscPainter({
    required this.isBlack,
    required this.theme,
  });

  final bool isBlack;
  final DiscThemeId theme;

  @override
  void paint(Canvas canvas, Size size) {
    final d = math.min(size.width, size.height);
    if (d <= 0) return;
    final c = Offset(size.width / 2, size.height / 2);
    final r = d * 0.46;
    final rect = Rect.fromCircle(center: c, radius: r);

    switch (theme) {
      case DiscThemeId.cyberpunkGlass:
        _paintCyberpunkGlass(canvas, c, r, rect);
      case DiscThemeId.plasmaOrbs:
        _paintPlasmaOrb(canvas, c, r, rect);
      case DiscThemeId.classicGloss:
        _paintClassicGloss(canvas, c, r, rect);
      case DiscThemeId.minimalPro:
        _paintMinimalPro(canvas, c, r);
      case DiscThemeId.omniStudio:
        _paintClassicGloss(canvas, c, r, rect);
    }
  }

  void _paintCyberpunkGlass(Canvas canvas, Offset c, double r, Rect rect) {
    final neon = isBlack ? const Color(0xFFFF2A9D) : const Color(0xFF00F5FF);
    final hotCore = isBlack ? const Color(0xFFFF9BD2) : const Color(0xFFC4FCFF);
    final glassTint = isBlack
        ? const Color(0xFF28071E).withValues(alpha: 0.56)
        : const Color(0xFF0A4352).withValues(alpha: 0.36);

    canvas.drawCircle(
      c,
      r * 1.02,
      Paint()
        ..color = neon.withValues(alpha: 0.36)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.22),
    );

    canvas.drawCircle(
      c,
      r * 0.94,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.3),
          radius: 0.95,
          colors: isBlack
              ? [
                  const Color(0xFFFF2A9D).withValues(alpha: 0.24),
                  glassTint,
                  const Color(0xFF140311).withValues(alpha: 0.72),
                ]
              : [
                  const Color(0xFFFFFFFF).withValues(alpha: 0.55),
                  const Color(0xFF00F5FF).withValues(alpha: 0.34),
                  glassTint,
                ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    final stroke = (r * 0.13).clamp(1.6, 3.6);
    canvas.drawCircle(
      c,
      r * 0.91,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = neon,
    );
    canvas.drawCircle(
      c,
      r * 0.91,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (stroke * 0.38).clamp(0.7, 1.3)
        ..color = hotCore.withValues(alpha: 0.92),
    );

    if (isBlack) {
      canvas.drawCircle(
        c,
        r * 0.44,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (r * 0.095).clamp(1.2, 2.5)
          ..color = const Color(0xFFFF4DB8).withValues(alpha: 0.92),
      );
      canvas.drawCircle(
        c,
        r * 0.22,
        Paint()..color = const Color(0xFFFF2A9D).withValues(alpha: 0.65),
      );
    } else {
      final innerRect = Rect.fromCircle(center: c, radius: r * 0.62);
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (r * 0.085).clamp(1.1, 2.4)
        ..color = const Color(0xFF9EFAFF).withValues(alpha: 0.92);
      for (var i = 0; i < 4; i++) {
        canvas.drawArc(innerRect, i * (math.pi / 2) + 0.26, math.pi / 2 - 0.52, false, arcPaint);
      }
      canvas.drawCircle(
        c,
        r * 0.36,
        Paint()..color = const Color(0xFFD6FCFF).withValues(alpha: 0.48),
      );
    }

    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.78),
      -math.pi * 0.88,
      math.pi * 0.42,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (r * 0.06).clamp(0.9, 1.8)
        ..color = Colors.white.withValues(alpha: 0.62),
    );
  }

  void _paintPlasmaOrb(Canvas canvas, Offset c, double r, Rect rect) {
    final glow = isBlack ? const Color(0xFFFF5A1F) : const Color(0xFF38BDF8);
    canvas.drawCircle(
      c,
      r * 1.04,
      Paint()
        ..color = glow.withValues(alpha: 0.42)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.24),
    );
    canvas.drawCircle(
      c,
      r * 0.94,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.22, -0.26),
          radius: 0.95,
          colors: isBlack
              ? [
                  const Color(0xFFFFB703).withValues(alpha: 0.78),
                  const Color(0xFFFF4D2E).withValues(alpha: 0.68),
                  const Color(0xFF3A090F).withValues(alpha: 0.78),
                ]
              : [
                  const Color(0xFFFFFFFF).withValues(alpha: 0.92),
                  const Color(0xFF7DD3FC).withValues(alpha: 0.72),
                  const Color(0xFF1E3A8A).withValues(alpha: 0.56),
                ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect),
    );
    canvas.drawCircle(
      c,
      r * 0.92,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (r * 0.1).clamp(1.3, 2.8)
        ..color = isBlack ? const Color(0xFFFF9F1C) : const Color(0xFFBAE6FD),
    );
    canvas.drawCircle(
      c,
      r * 0.48,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (r * 0.07).clamp(1.0, 2.0)
        ..color = Colors.white.withValues(alpha: 0.65),
    );
  }

  void _paintClassicGloss(Canvas canvas, Offset c, double r, Rect rect) {
    canvas.drawCircle(
      c + Offset(0, r * 0.12),
      r * 0.96,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.16),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.32, -0.35),
          radius: 1.0,
          colors: isBlack
              ? const [Color(0xFF4B5563), Color(0xFF111827), Color(0xFF030712)]
              : const [Color(0xFFFFFFFF), Color(0xFFE5E7EB), Color(0xFF9CA3AF)],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(rect),
    );
    canvas.drawCircle(
      c,
      r * 0.97,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (r * 0.05).clamp(0.8, 1.5)
        ..color = isBlack
            ? Colors.white.withValues(alpha: 0.25)
            : Colors.black.withValues(alpha: 0.18),
    );
  }

  void _paintMinimalPro(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(
      c,
      r * 0.95,
      Paint()..color = isBlack ? const Color(0xFF14181F) : const Color(0xFFF3F6F9),
    );
    canvas.drawCircle(
      c,
      r * 0.95,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (r * 0.09).clamp(1.2, 2.5)
        ..color = isBlack ? const Color(0xFFFF6B4A) : const Color(0xFF14B8A6),
    );
    if (isBlack) {
      canvas.drawCircle(
        c,
        r * 0.24,
        Paint()..color = const Color(0xFFFF6B4A).withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StyledDiscPainter oldDelegate) =>
      oldDelegate.isBlack != isBlack || oldDelegate.theme != theme;
}

class OthelloBoardWidget extends StatefulWidget {
  const OthelloBoardWidget({
    super.key,
    required this.black,
    required this.white,
    required this.legalMask,
    required this.onSquareTap,
    this.lastMove,
    this.moveScores,
    this.showHeatmap = false,
    this.bestMoveHint,
    this.assistMoveSq,
    this.interactive = true,
    this.passBanner,
    this.boardThemeOverride,
    this.discThemeOverride,
    this.demoFx,
    this.demoFxSequence,
    this.demoFxSerial = 0,
    this.gameFinished = false,
    this.humanColor,
    this.suppressSpecialFx = false,
    this.openingFx,
    this.openingFxSerial = 0,
    this.openingFxDelayMs = 0,
  });

  final BigInt black;
  final BigInt white;
  final BigInt legalMask;
  final ValueChanged<int> onSquareTap;
  final int? lastMove;
  final Map<int, int>? moveScores;
  final bool showHeatmap;
  final int? bestMoveHint;
  final int? assistMoveSq;
  final bool interactive;
  final String? passBanner;
  final BoardThemeId? boardThemeOverride;
  final DiscThemeId? discThemeOverride;
  final BoardSpecialFx? demoFx;
  final List<BoardSpecialFx>? demoFxSequence;
  final int demoFxSerial;
  final bool gameFinished;
  final PlayerColor? humanColor;
  final bool suppressSpecialFx;
  final OthelloOpening? openingFx;
  final int openingFxSerial;
  final int openingFxDelayMs;

  @override
  State<OthelloBoardWidget> createState() => _OthelloBoardWidgetState();
}

class _OthelloBoardWidgetState extends State<OthelloBoardWidget>
    with TickerProviderStateMixin {
  late final AnimationController _fxController;
  late final AnimationController _flipController;
  final List<BoardSpecialFx> _fxQueue = [];
  BoardSpecialFx? _activeFx;
  int _comboTotal = 0;
  int _comboStep = 0;
  BigInt _animFlippedMask = BigInt.zero;
  int? _animOriginSq;

  @override
  void initState() {
    super.initState();
    _fxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          if (_fxQueue.isNotEmpty) {
            final next = _fxQueue.removeAt(0);
            setState(() {
              _comboStep++;
              _playSingleFx(next, playPlaceSound: false);
            });
          } else {
            setState(() {
              _activeFx = null;
              _comboTotal = 0;
              _comboStep = 0;
            });
          }
        }
      });
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _animFlippedMask = BigInt.zero;
            _animOriginSq = null;
          });
        }
      });
  }

  @override
  void dispose() {
    _fxController.dispose();
    _flipController.dispose();
    super.dispose();
  }

  void _enqueueFxSequence(List<BoardSpecialFx> seq) {
    if (seq.isEmpty) return;
    _fxQueue
      ..clear()
      ..addAll(seq.skip(1));
    _comboTotal = seq.where((f) => f.blocksTurn).length;
    _comboStep = 1;
    _playSingleFx(seq.first, playPlaceSound: true);
  }

  void _playSingleFx(BoardSpecialFx fx, {required bool playPlaceSound}) {
    _activeFx = fx;
    _fxController.duration = Duration(milliseconds: fx.durationMs);
    _fxController.forward(from: 0.0);

    switch (fx.kind) {
      case BoardFxKind.flipGlow:
        if (playPlaceSound) {
          SoundEffects.play('place', volume: 0.78, rate: fx.isBlackMover ? 0.96 : 1.05);
        }
        if (fx.flipCount > 0) {
          final rate = (0.95 + (fx.flipCount.clamp(1, 6) * 0.045)).clamp(0.95, 1.25);
          SoundEffects.play('flip', volume: 0.55, rate: rate);
        }
      case BoardFxKind.cornerCapture:
      case BoardFxKind.trapPunished:
      case BoardFxKind.fourCornerCrown:
        if (playPlaceSound) SoundEffects.play('place', volume: 0.75);
        SoundEffects.play(
          'corner',
          volume: 0.92,
          rate: fx.kind == BoardFxKind.fourCornerCrown ? 1.08 : 1.0,
        );
      case BoardFxKind.hyperBeam:
        if (playPlaceSound) SoundEffects.play('place', volume: 0.78);
        SoundEffects.play('surge', volume: 0.90, rate: 1.06);
        SoundEffects.play('edge', volume: 0.95, rate: 1.12);
      case BoardFxKind.fullEdge:
      case BoardFxKind.fortress:
      case BoardFxKind.powerLine:
      case BoardFxKind.diagonalSlash:
        if (playPlaceSound) SoundEffects.play('place', volume: 0.72);
        SoundEffects.play(
          'edge',
          volume: 0.90,
          rate: fx.kind == BoardFxKind.fortress ? 1.08 : 1.0,
        );
      case BoardFxKind.crossfire:
      case BoardFxKind.megaFlip:
      case BoardFxKind.comebackSurge:
        if (playPlaceSound) SoundEffects.play('place', volume: 0.75);
        SoundEffects.play('surge', volume: 0.88);
      case BoardFxKind.bonusTurn:
        SoundEffects.play('pass', volume: 0.80);
      case BoardFxKind.victoryBurst:
      case BoardFxKind.perfectDraw:
        SoundEffects.play('victory', volume: 0.95);
      case BoardFxKind.defeatPulse:
        SoundEffects.play('mistake', volume: 0.85, rate: 0.82);
    }
  }

  @override
  void didUpdateWidget(covariant OthelloBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.demoFxSerial != oldWidget.demoFxSerial) {
      if (widget.demoFxSequence != null && widget.demoFxSequence!.isNotEmpty) {
        _enqueueFxSequence(widget.demoFxSequence!);
        return;
      }
      if (widget.demoFx != null) {
        _enqueueFxSequence([widget.demoFx!]);
        return;
      }
    }

    if (!AppThemeStore.instance.fxEnabled || widget.suppressSpecialFx) {
      final oldTotal = popCount64(oldWidget.black | oldWidget.white);
      final newTotal = popCount64(widget.black | widget.white);
      final moveSq = widget.lastMove;
      if (newTotal == oldTotal + 1 && moveSq != null && moveSq >= 0 && moveSq < 64) {
        if (AppThemeStore.instance.fxEnabled) {
          final blackMoved = hasBit(widget.black, moveSq) && !hasBit(oldWidget.black, moveSq);
          final flippedMask =
              blackMoved ? (oldWidget.white & widget.black) : (oldWidget.black & widget.white);
          _animOriginSq = moveSq;
          _animFlippedMask = flippedMask;
          _flipController.forward(from: 0.0);
        }
        SoundEffects.play('place', volume: 0.78);
      }
      return;
    }

    final seq = detectBoardFxSequence(
      oldBlack: oldWidget.black,
      oldWhite: oldWidget.white,
      newBlack: widget.black,
      newWhite: widget.white,
      moveSq: widget.lastMove,
      gameFinished: widget.gameFinished && !oldWidget.gameFinished,
      humanColor: widget.humanColor,
    );

    if (seq.isNotEmpty) {
      final first = seq.first;
      _animOriginSq = first.originSq;
      _animFlippedMask = first.flippedMask ?? BigInt.zero;
      _flipController.forward(from: 0.0);
      _enqueueFxSequence(seq);
    }
  }

  Widget _buildAnimatedDisc({
    required int sq,
    required bool isBlack,
    required bool isLast,
    required DiscThemeId discTheme,
  }) {
    final isDropped = _animOriginSq == sq && _flipController.isAnimating;
    final isFlipped = hasBit(_animFlippedMask, sq) && _flipController.isAnimating;

    if (!isDropped && !isFlipped) {
      return OmniDiscWidget(
        isBlack: isBlack,
        isLast: isLast,
        discThemeOverride: discTheme,
      );
    }

    return AnimatedBuilder(
      animation: _flipController,
      builder: (context, _) {
        final rawT = _flipController.value;
        if (isDropped) {
          final dropT = (rawT / 0.55).clamp(0.0, 1.0);
          final scale = 0.52 + 0.48 * Curves.easeOutBack.transform(dropT);
          return Transform.scale(
            scale: scale,
            child: OmniDiscWidget(
              isBlack: isBlack,
              isLast: isLast,
              discThemeOverride: discTheme,
            ),
          );
        }

        // Staggered 3D Y-axis coin-flip wave radiating out from _animOriginSq
        final origin = _animOriginSq ?? sq;
        final dr = (sq ~/ 8 - origin ~/ 8).abs();
        final dc = (sq % 8 - origin % 8).abs();
        final dist = math.max(dr, dc).clamp(1, 7);
        final delay = ((dist - 1) * 0.075).clamp(0.0, 0.36);
        final localT = ((rawT - delay) / (1.0 - delay)).clamp(0.0, 1.0);
        final angle = localT * math.pi;
        final showingNew = localT >= 0.5;
        final effectiveAngle = showingNew ? (angle - math.pi) : angle;
        final liftScale = 1.0 + 0.14 * math.sin(localT * math.pi);

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0022)
          ..rotateY(effectiveAngle);

        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: Transform.scale(
            scale: liftScale,
            child: OmniDiscWidget(
              isBlack: showingNew ? isBlack : !isBlack,
              isLast: isLast,
              discThemeOverride: discTheme,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppThemeStore.instance,
      builder: (context, _) {
        final spec = widget.boardThemeOverride != null
            ? boardSpecFor(widget.boardThemeOverride!)
            : AppThemeStore.instance.boardSpec;
        final discTheme = widget.discThemeOverride ?? AppThemeStore.instance.discTheme;

        int? bestScore;
        if (widget.showHeatmap && widget.moveScores != null && widget.moveScores!.isNotEmpty) {
          bestScore = widget.moveScores!.values.reduce((a, b) => a > b ? a : b);
        }

        return AspectRatio(
          aspectRatio: 1,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(1, 1, 2, 2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: spec.frameColors,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    const BoxShadow(color: Colors.black87, blurRadius: 14, offset: Offset(0, 6)),
                    BoxShadow(
                      color: spec.frameGlow.withValues(alpha: 0.18),
                      blurRadius: 18,
                      spreadRadius: 0.5,
                    ),
                  ],
                  border: Border.all(
                    color: spec.frameBorder.withValues(alpha: 0.8),
                    width: 1.25,
                  ),
                ),
                child: Column(
                  children: [
                    _colLabels(spec),
                    Expanded(
                      child: Row(
                        children: [
                          _rowLabels(spec),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        center: Alignment.center,
                                        radius: 0.95,
                                        colors: [spec.boardRadialCenter, spec.boardRadialEdge],
                                      ),
                                    ),
                                  ),
                                  GridView.builder(
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 8,
                                    ),
                                    itemCount: 64,
                                    itemBuilder: (context, sq) {
                                      final isBlack = hasBit(widget.black, sq);
                                      final isWhite = hasBit(widget.white, sq);
                                      final isLegal = hasBit(widget.legalMask, sq);
                                      final isLast = widget.lastMove == sq;
                                      final isBest = widget.bestMoveHint == sq;
                                      final isAssist = widget.assistMoveSq == sq &&
                                          !isBlack &&
                                          !isWhite &&
                                          isLegal;
                                      final score = widget.moveScores?[sq];

                                      Color cellColor = ((sq ~/ 8 + sq % 8) % 2 == 0)
                                          ? spec.cellLight.withValues(alpha: 0.90)
                                          : spec.cellDark.withValues(alpha: 0.92);
                                      if (isLast) {
                                        cellColor = spec.lastMoveCell.withValues(alpha: 0.95);
                                      } else if (isAssist) {
                                        cellColor = spec.assistCell.withValues(alpha: 0.94);
                                      }

                                      return GestureDetector(
                                        onTap: (widget.interactive && isLegal)
                                            ? () => widget.onSquareTap(sq)
                                            : null,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: cellColor,
                                            border: isAssist
                                                ? Border.all(
                                                    color: const Color(0xFFFF453A),
                                                    width: 2.0,
                                                  )
                                                : (isBest
                                                    ? Border.all(
                                                        color: spec.secondaryAccent,
                                                        width: 1.9,
                                                      )
                                                    : (isLast
                                                        ? Border.all(
                                                            color: spec.secondaryAccent
                                                                .withValues(alpha: 0.72),
                                                            width: 1.15,
                                                          )
                                                        : Border.all(
                                                            color: spec.cellGridBorder
                                                                .withValues(alpha: 0.72),
                                                            width: 0.7,
                                                          ))),
                                          ),
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              if (isBlack || isWhite)
                                                Padding(
                                                  padding: const EdgeInsets.all(1.8),
                                                  child: _buildAnimatedDisc(
                                                    sq: sq,
                                                    isBlack: isBlack,
                                                    isLast: isLast,
                                                    discTheme: discTheme,
                                                  ),
                                                ),
                                              if (!isBlack && !isWhite && isLegal)
                                                _legalOverlay(
                                                  score,
                                                  bestScore,
                                                  spec,
                                                  isAssist: isAssist,
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: _BoardThemeOverlayPainter(spec),
                                    ),
                                  ),
                                  if (_activeFx != null)
                                    IgnorePointer(
                                      child: AnimatedBuilder(
                                        animation: _fxController,
                                        builder: (context, _) {
                                          return CustomPaint(
                                            painter: _SpecialEventFxPainter(
                                              fx: _activeFx!,
                                              t: _fxController.value,
                                              spec: spec,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_activeFx != null && _activeFx!.label != null)
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _fxController,
                    builder: (context, _) {
                      final t = _fxController.value;
                      final opacity = t < 0.16
                          ? (t / 0.16)
                          : (t > 0.76 ? (1.0 - (t - 0.76) / 0.24).clamp(0.0, 1.0) : 1.0);
                      final scale = 0.84 +
                          0.18 * Curves.easeOutBack.transform(t.clamp(0.0, 0.42) / 0.42);
                      final accent = switch (_activeFx!.kind) {
                        BoardFxKind.fullEdge ||
                        BoardFxKind.fortress ||
                        BoardFxKind.diagonalSlash =>
                          spec.secondaryAccent,
                        BoardFxKind.powerLine => spec.primaryAccent,
                        BoardFxKind.cornerCapture ||
                        BoardFxKind.fourCornerCrown ||
                        BoardFxKind.hyperBeam ||
                        BoardFxKind.victoryBurst =>
                          const Color(0xFFFFD166),
                        BoardFxKind.trapPunished ||
                        BoardFxKind.crossfire ||
                        BoardFxKind.defeatPulse =>
                          const Color(0xFFFF5A36),
                        BoardFxKind.comebackSurge => const Color(0xFF34F5A4),
                        BoardFxKind.perfectDraw || BoardFxKind.bonusTurn => spec.primaryAccent,
                        _ => spec.primaryAccent,
                      };
                      return Opacity(
                        opacity: opacity,
                        child: Transform.translate(
                          offset: Offset(0, -18 * t),
                          child: Transform.scale(
                            scale: scale,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_comboTotal >= 2)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 5),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'COMBO $_comboStep/$_comboTotal',
                                      style: const TextStyle(
                                        color: Color(0xFF061014),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: spec.scaffoldBg.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: accent, width: 1.7),
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.52),
                                        blurRadius: 18,
                                        spreadRadius: 1.2,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    _activeFx!.label!,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (AppThemeStore.instance.fxEnabled && widget.openingFx != null)
                Positioned.fill(
                  child: OpeningFxOverlay(
                    opening: widget.openingFx,
                    serial: widget.openingFxSerial,
                    delayMs: widget.openingFxDelayMs,
                  ),
                ),
              if (widget.passBanner != null)
                IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    decoration: BoxDecoration(
                      color: spec.scaffoldBg.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: spec.secondaryAccent, width: 1.5),
                      boxShadow: [
                        const BoxShadow(color: Colors.black87, blurRadius: 14),
                        BoxShadow(
                          color: spec.secondaryAccent.withValues(alpha: 0.28),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PASS',
                          style: TextStyle(
                            color: spec.secondaryAccent,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.passBanner!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFE9F7FA),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _legalOverlay(int? score, int? bestScore, BoardThemeSpec spec, {bool isAssist = false}) {
    if (isAssist && !widget.showHeatmap) {
      return SizedBox(
        width: 28,
        height: 28,
        child: CustomPaint(
          painter: _OmniAssistReticlePainter(),
        ),
      );
    }
    if (widget.showHeatmap && score != null && bestScore != null) {
      final delta = score - bestScore;
      final color = delta >= -40
          ? const Color(0xFF34F5A4)
          : (delta >= -200 ? const Color(0xFFF5B863) : const Color(0xFFFF5E5E));
      final display = score.abs() >= 500000
          ? '${score > 0 ? '+' : ''}${(score > 0 ? score - 500000 : score + 500000) ~/ 1000}'
          : (score / 100).toStringAsFixed(1);
      return Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: color, width: 1.2),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Text(
              display,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: spec.primaryAccent.withValues(alpha: 0.22),
        border: Border.all(
          color: spec.primaryAccent.withValues(alpha: 0.8),
          width: 1.3,
        ),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 4.5,
        height: 4.5,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFFFFFFF),
        ),
      ),
    );
  }

  Widget _colLabels(BoardThemeSpec spec) {
    const cols = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
    return Padding(
      padding: const EdgeInsets.only(left: 11, bottom: 1),
      child: Row(
        children: cols
            .map(
              (c) => Expanded(
                child: Center(
                  child: Text(
                    c,
                    style: TextStyle(
                      color: spec.coordColor.withValues(alpha: 0.85),
                      fontSize: 9,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _rowLabels(BoardThemeSpec spec) {
    return SizedBox(
      width: 11,
      child: Column(
        children: List.generate(
          8,
          (r) => Expanded(
            child: Center(
              child: Text(
                '${r + 1}',
                style: TextStyle(
                  color: spec.coordColor.withValues(alpha: 0.85),
                  fontSize: 9,
                  height: 1.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OmniAssistReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    // Soft crimson outer aura
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFFFF453A).withValues(alpha: 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // 4 segmented futuristic target arcs
    final arcPaint = Paint()
      ..color = const Color(0xFFFF5A36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(rect, i * (math.pi / 2) + 0.28, math.pi / 2 - 0.56, false, arcPaint);
    }
    // 4 crisp crosshair ticks
    final tickPaint = Paint()
      ..color = const Color(0xFFFFB29B)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final a = i * (math.pi / 2);
      canvas.drawLine(
        c + Offset(math.cos(a) * (r * 0.62), math.sin(a) * (r * 0.62)),
        c + Offset(math.cos(a) * (r * 1.06), math.sin(a) * (r * 1.06)),
        tickPaint,
      );
    }
    // Glowing red center dot
    canvas.drawCircle(c, 4.4, Paint()..color = const Color(0xFFFF3B30));
    canvas.drawCircle(c, 1.8, Paint()..color = const Color(0xFFFFD8C8));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BoardThemeOverlayPainter extends CustomPainter {
  const _BoardThemeOverlayPainter(this.spec);
  final BoardThemeSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8.0;
    final mid = cell * 4.0;
    final starPoints = [
      Offset(cell * 2, cell * 2),
      Offset(cell * 6, cell * 2),
      Offset(cell * 2, cell * 6),
      Offset(cell * 6, cell * 6),
    ];

    if (spec.circuitStyle == 'classic') {
      final dotPaint = Paint()..color = const Color(0xFF0A3A26).withValues(alpha: 0.85);
      for (final p in starPoints) {
        canvas.drawCircle(p, 3.1, dotPaint);
      }
      return;
    }

    final primary = Paint()
      ..color = spec.tracePrimary.withValues(alpha: spec.circuitStyle == 'cyberpunk' ? 0.42 : 0.30)
      ..strokeWidth = spec.circuitStyle == 'cyberpunk' ? 1.3 : 1.05
      ..style = PaintingStyle.stroke;

    final secondary = Paint()
      ..color = spec.traceSecondary.withValues(alpha: spec.circuitStyle == 'cyberpunk' ? 0.42 : 0.28)
      ..strokeWidth = spec.circuitStyle == 'cyberpunk' ? 1.15 : 0.95
      ..style = PaintingStyle.stroke;

    final node1 = Paint()..color = spec.tracePrimary.withValues(alpha: 0.78);
    final node2 = Paint()..color = spec.traceSecondary.withValues(alpha: 0.78);

    canvas.drawLine(Offset(mid, 0), Offset(mid, size.height), primary);
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), primary);

    if (spec.circuitStyle == 'cyberpunk') {
      canvas.drawLine(Offset(cell * 2, 0), Offset(cell * 2, size.height), secondary);
      canvas.drawLine(Offset(cell * 6, 0), Offset(cell * 6, size.height), secondary);
      canvas.drawLine(Offset(0, cell * 2), Offset(size.width, cell * 2), secondary);
      canvas.drawLine(Offset(0, cell * 6), Offset(size.width, cell * 6), secondary);

      final bracket = Paint()
        ..color = spec.tracePrimary.withValues(alpha: 0.65)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      final bLen = cell * 0.38;
      canvas.drawPath(Path()..moveTo(3, bLen)..lineTo(3, 3)..lineTo(bLen, 3), bracket);
      canvas.drawPath(
          Path()..moveTo(size.width - bLen, 3)..lineTo(size.width - 3, 3)..lineTo(size.width - 3, bLen),
          bracket);
      canvas.drawPath(
          Path()..moveTo(3, size.height - bLen)..lineTo(3, size.height - 3)..lineTo(bLen, size.height - 3),
          bracket);
      canvas.drawPath(
          Path()
            ..moveTo(size.width - bLen, size.height - 3)
            ..lineTo(size.width - 3, size.height - 3)
            ..lineTo(size.width - 3, size.height - bLen),
          bracket);

      for (final p in starPoints) {
        canvas.drawCircle(p, 3.0, node1);
      }
      canvas.drawCircle(Offset(mid, mid), 3.4, node2);
      return;
    }

    if (spec.circuitStyle == 'luxury') {
      final boxRect = Rect.fromLTWH(cell, cell, cell * 6, cell * 6);
      canvas.drawRect(boxRect, secondary);
      for (final p in starPoints) {
        const d = 4.2;
        final diamond = Path()
          ..moveTo(p.dx, p.dy - d)
          ..lineTo(p.dx + d, p.dy)
          ..lineTo(p.dx, p.dy + d)
          ..lineTo(p.dx - d, p.dy)
          ..close();
        canvas.drawPath(diamond, node1);
      }
      canvas.drawCircle(Offset(mid, mid), 3.2, node2);
      return;
    }

    if (spec.circuitStyle == 'arctic') {
      final crystal = Path()
        ..moveTo(mid, cell)
        ..lineTo(cell * 7, mid)
        ..lineTo(mid, cell * 7)
        ..lineTo(cell, mid)
        ..close();
      canvas.drawPath(crystal, secondary);
      for (final p in starPoints) {
        canvas.drawCircle(p, 2.8, node1);
      }
      canvas.drawCircle(Offset(mid, mid), 3.2, node1);
      return;
    }

    canvas.drawLine(Offset(mid - 3.5, cell * 1.5), Offset(mid - 3.5, cell * 6.5), secondary);
    canvas.drawLine(Offset(cell * 1.5, mid + 3.5), Offset(cell * 6.5, mid + 3.5), secondary);

    for (var i = 0; i < starPoints.length; i++) {
      final p = starPoints[i];
      final dx = p.dx < mid ? 1.0 : -1.0;
      final dy = p.dy < mid ? 1.0 : -1.0;
      final path = Path()
        ..moveTo(p.dx, p.dy)
        ..lineTo(p.dx + dx * cell * 0.45, p.dy + dy * cell * 0.45)
        ..lineTo(p.dx + dx * cell * 1.15, p.dy + dy * cell * 0.45);
      canvas.drawPath(path, i.isEven ? secondary : primary);
      canvas.drawCircle(p, 2.5, i.isEven ? node2 : node1);
    }
    canvas.drawCircle(Offset(mid, mid), 3.0, node1);
  }

  @override
  bool shouldRepaint(covariant _BoardThemeOverlayPainter oldDelegate) =>
      oldDelegate.spec.id != spec.id;
}

class _SpecialEventFxPainter extends CustomPainter {
  const _SpecialEventFxPainter({
    required this.fx,
    required this.t,
    required this.spec,
  });

  final BoardSpecialFx fx;
  final double t;
  final BoardThemeSpec spec;

  Offset _cellCenter(int sq, double cell) =>
      Offset((sq % 8 + 0.5) * cell, (sq ~/ 8 + 0.5) * cell);

  void _drawParticleSparks(
    Canvas canvas,
    Offset origin,
    double cell,
    Color c1,
    Color c2,
    int count,
    double maxDist,
    double fade,
  ) {
    final ease = Curves.easeOutQuart.transform(t);
    for (var i = 0; i < count; i++) {
      final angle = (i * 2.399963) + 0.4; // Golden angle spread for organic spark cloud
      final dist = cell * (0.28 + maxDist * ease * (0.55 + 0.45 * ((i * 37) % 10) / 10.0));
      final p = origin + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
      final sparkR = (3.4 * fade * (0.6 + 0.4 * (i % 3) / 2.0)).clamp(0.7, 3.8);
      canvas.drawCircle(
        p,
        sparkR,
        Paint()..color = (i.isEven ? c1 : c2).withValues(alpha: 0.9 * fade),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8.0;
    final fade = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    final origin = _cellCenter(fx.originSq, cell);
    final fxColor = fx.isBlackMover ? spec.tertiaryAccent : spec.primaryAccent;

    // Landing impact ripple on origin square
    final impactFade = (1.0 - t * 1.9).clamp(0.0, 1.0);
    if (impactFade > 0) {
      canvas.drawCircle(
        origin,
        cell * (0.36 + 0.65 * Curves.easeOut.transform((t * 1.9).clamp(0.0, 1.0))),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * impactFade
          ..color = fxColor.withValues(alpha: 0.78 * impactFade),
      );
    }

    // Neon ring flash on flipped squares
    if (fx.flippedMask != null && fx.flippedMask != BigInt.zero) {
      final flipFade = (1.0 - t * 1.35).clamp(0.0, 1.0);
      if (flipFade > 0) {
        final ringPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * flipFade + 0.6
          ..color = fxColor.withValues(alpha: 0.72 * flipFade);
        for (var sq = 0; sq < 64; sq++) {
          if (hasBit(fx.flippedMask!, sq)) {
            final c = _cellCenter(sq, cell);
            canvas.drawCircle(c, cell * (0.34 + 0.22 * t), ringPaint);
          }
        }
      }
    }

    if (fx.kind == BoardFxKind.cornerCapture || fx.kind == BoardFxKind.trapPunished) {
      final isTrap = fx.kind == BoardFxKind.trapPunished;
      final burstColor = isTrap ? const Color(0xFFFF5A36) : const Color(0xFFFFD166);
      final ease = Curves.easeOutCubic.transform(t);
      for (final mult in [1.0, 0.68, 0.42]) {
        final radius = cell * (0.4 + 4.8 * ease * mult);
        canvas.drawCircle(
          origin,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (4.4 * fade).clamp(0.8, 4.4)
            ..color = burstColor.withValues(alpha: 0.85 * fade)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * fade),
        );
      }
      final rayPaint = Paint()
        ..color = (isTrap ? const Color(0xFFFFD166) : spec.primaryAccent)
            .withValues(alpha: 0.82 * fade)
        ..strokeWidth = 2.4 * fade
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final angle = i * (math.pi / 6);
        final r0 = cell * (0.35 + 1.4 * ease);
        final r1 = cell * (0.95 + 3.0 * ease);
        canvas.drawLine(
          origin + Offset(math.cos(angle) * r0, math.sin(angle) * r0),
          origin + Offset(math.cos(angle) * r1, math.sin(angle) * r1),
          rayPaint,
        );
      }
      _drawParticleSparks(
        canvas,
        origin,
        cell,
        burstColor,
        spec.primaryAccent,
        18,
        3.6,
        fade,
      );
    } else if ((fx.kind == BoardFxKind.fullEdge || fx.kind == BoardFxKind.fortress) &&
        fx.edge != null) {
      final edgeColor = spec.secondaryAccent;
      final sweep = Curves.easeOutCubic.transform(t.clamp(0.0, 0.78) / 0.78);
      final (Offset p0, Offset p1) = switch (fx.edge!) {
        BoardEdge.top => (Offset(0, cell * 0.5), Offset(size.width, cell * 0.5)),
        BoardEdge.bottom => (
            Offset(0, size.height - cell * 0.5),
            Offset(size.width, size.height - cell * 0.5)
          ),
        BoardEdge.left => (Offset(cell * 0.5, 0), Offset(cell * 0.5, size.height)),
        BoardEdge.right => (
            Offset(size.width - cell * 0.5, 0),
            Offset(size.width - cell * 0.5, size.height)
          ),
      };
      final currentEnd = Offset.lerp(p0, p1, sweep)!;
      canvas.drawLine(
        p0,
        currentEnd,
        Paint()
          ..color = edgeColor.withValues(alpha: 0.78 * fade)
          ..strokeWidth = cell * 0.56 * fade
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawLine(
        p0,
        currentEnd,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.94 * fade)
          ..strokeWidth = 3.4 * fade
          ..strokeCap = StrokeCap.round,
      );
      for (var i = 0; i < 8; i++) {
        final sq = switch (fx.edge!) {
          BoardEdge.top => i,
          BoardEdge.bottom => 56 + i,
          BoardEdge.left => i * 8,
          BoardEdge.right => i * 8 + 7,
        };
        final c = _cellCenter(sq, cell);
        canvas.drawCircle(
          c,
          cell * (0.42 + 0.18 * t),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.1 * fade
            ..color = spec.primaryAccent.withValues(alpha: 0.86 * fade),
        );
      }
      if (fx.kind == BoardFxKind.fortress) {
        // Golden perimeter flash around the entire board for multi-edge Fortress!
        canvas.drawRect(
          Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.0 * fade
            ..color = const Color(0xFFFFD166).withValues(alpha: 0.75 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      _drawParticleSparks(canvas, currentEnd, cell, edgeColor, Colors.white, 14, 2.2, fade);
    } else if (fx.kind == BoardFxKind.megaFlip) {
      final ease = Curves.easeOutQuart.transform(t);
      canvas.drawCircle(
        origin,
        cell * (0.5 + 4.1 * ease),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8 * fade
          ..color = spec.primaryAccent.withValues(alpha: 0.88 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        origin,
        cell * (0.3 + 2.6 * ease),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * fade
          ..color = spec.secondaryAccent.withValues(alpha: 0.82 * fade),
      );
      _drawParticleSparks(
        canvas,
        origin,
        cell,
        spec.primaryAccent,
        spec.secondaryAccent,
        20,
        3.4,
        fade,
      );
    } else if (fx.kind == BoardFxKind.fourCornerCrown) {
      final gold = const Color(0xFFFFD166);
      final ease = Curves.easeOutCubic.transform(t);
      final corners = [
        _cellCenter(0, cell),
        _cellCenter(7, cell),
        _cellCenter(63, cell),
        _cellCenter(56, cell),
      ];
      // Glowing golden quadrilateral laser connecting all 4 corners
      final quad = Path()
        ..moveTo(corners[0].dx, corners[0].dy)
        ..lineTo(corners[1].dx, corners[1].dy)
        ..lineTo(corners[2].dx, corners[2].dy)
        ..lineTo(corners[3].dx, corners[3].dy)
        ..close();
      canvas.drawPath(
        quad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0 * fade
          ..color = gold.withValues(alpha: 0.78 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawPath(
        quad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * fade
          ..color = Colors.white.withValues(alpha: 0.9 * fade),
      );
      for (final c in corners) {
        canvas.drawCircle(
          c,
          cell * (0.4 + 2.8 * ease),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2 * fade
            ..color = gold.withValues(alpha: 0.85 * fade),
        );
        _drawParticleSparks(canvas, c, cell, gold, spec.primaryAccent, 8, 2.2, fade);
      }
    } else if (fx.kind == BoardFxKind.hyperBeam) {
      final rIdx = fx.crossRow ?? (fx.originSq ~/ 8);
      final cIdx = fx.crossCol ?? (fx.originSq % 8);
      final cx = (cIdx + 0.5) * cell;
      final cy = (rIdx + 0.5) * cell;
      final hub = Offset(cx, cy);
      final sweep = Curves.easeOutCubic.transform(t.clamp(0.0, 0.55) / 0.55);

      final targets = [
        Offset(cell * 0.15, cy), // Left edge
        Offset(size.width - cell * 0.15, cy), // Right edge
        Offset(cx, cell * 0.15), // Top edge
        Offset(cx, size.height - cell * 0.15), // Bottom edge
      ];

      final beamBloom = Paint()
        ..color = spec.primaryAccent.withValues(alpha: 0.85 * fade)
        ..strokeWidth = cell * 0.62 * fade
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
      final beamGold = Paint()
        ..color = const Color(0xFFFFD166).withValues(alpha: 0.88 * fade)
        ..strokeWidth = cell * 0.24 * fade
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      final beamCore = Paint()
        ..color = Colors.white.withValues(alpha: 0.98 * fade)
        ..strokeWidth = 3.6 * fade
        ..strokeCap = StrokeCap.round;

      // 4 blazing cruciform beams erupting outward from hub to all 4 edges
      for (final edgePt in targets) {
        final tip = Offset.lerp(hub, edgePt, sweep)!;
        canvas.drawLine(hub, tip, beamBloom);
        canvas.drawLine(hub, tip, beamGold);
        canvas.drawLine(hub, tip, beamCore);
      }

      // Supernova hub flash at intersection disc
      final hubEase = Curves.easeOutQuart.transform(t);
      canvas.drawCircle(
        hub,
        cell * (0.55 + 2.4 * hubEase),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2 * fade
          ..color = const Color(0xFFFFD166).withValues(alpha: 0.9 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );

      // Ring pulses along all 15 discs of the horizontal + vertical cross
      for (var i = 0; i < 8; i++) {
        final rowSq = rIdx * 8 + i;
        final colSq = i * 8 + cIdx;
        for (final sq in [rowSq, colSq]) {
          canvas.drawCircle(
            _cellCenter(sq, cell),
            cell * (0.42 + 0.22 * t),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2 * fade
              ..color = spec.primaryAccent.withValues(alpha: 0.88 * fade),
          );
        }
      }

      // 4-Edge wall impact explosions + perimeter flash once beams hit all 4 edges!
      if (t >= 0.28) {
        final impactT = ((t - 0.28) / 0.72).clamp(0.0, 1.0);
        final impactFade = (1.0 - impactT).clamp(0.0, 1.0);
        final impactEase = Curves.easeOutCubic.transform(impactT);
        for (final edgePt in targets) {
          canvas.drawCircle(
            edgePt,
            cell * (0.35 + 2.2 * impactEase),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.4 * impactFade
              ..color = const Color(0xFFFFD166).withValues(alpha: 0.9 * impactFade)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          );
          _drawParticleSparks(
            canvas,
            edgePt,
            cell,
            const Color(0xFFFFD166),
            spec.primaryAccent,
            10,
            2.1,
            impactFade,
          );
        }
        // Subtle 4-edge perimeter surge frame
        canvas.drawRect(
          Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5 * impactFade
            ..color = spec.primaryAccent.withValues(alpha: 0.72 * impactFade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    } else if (fx.kind == BoardFxKind.powerLine) {
      final sweep = Curves.easeOutCubic.transform(t.clamp(0.0, 0.76) / 0.76);
      final Offset endA;
      final Offset endB;
      final Offset startPt;
      if (fx.lineIsRow) {
        final y = (fx.lineIndex + 0.5) * cell;
        endA = Offset(cell * 0.2, y);
        endB = Offset(size.width - cell * 0.2, y);
        startPt = Offset(origin.dx, y);
      } else {
        final x = (fx.lineIndex + 0.5) * cell;
        endA = Offset(x, cell * 0.2);
        endB = Offset(x, size.height - cell * 0.2);
        startPt = Offset(x, origin.dy);
      }
      final tipA = Offset.lerp(startPt, endA, sweep)!;
      final tipB = Offset.lerp(startPt, endB, sweep)!;
      // Dual plasma beams racing outward from the played square to both opposite ends
      final outerGlow = Paint()
        ..color = spec.primaryAccent.withValues(alpha: 0.82 * fade)
        ..strokeWidth = cell * 0.52 * fade
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      final innerCore = Paint()
        ..color = Colors.white.withValues(alpha: 0.96 * fade)
        ..strokeWidth = 3.4 * fade
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(tipA, tipB, outerGlow);
      canvas.drawLine(tipA, tipB, innerCore);

      // Ring burst on every disc along that full straight line
      for (var i = 0; i < 8; i++) {
        final sq = fx.lineIsRow ? (fx.lineIndex * 8 + i) : (i * 8 + fx.lineIndex);
        final c = _cellCenter(sq, cell);
        canvas.drawCircle(
          c,
          cell * (0.40 + 0.20 * t),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2 * fade
            ..color = spec.secondaryAccent.withValues(alpha: 0.88 * fade),
        );
      }
      _drawParticleSparks(canvas, tipA, cell, spec.primaryAccent, spec.secondaryAccent, 10, 2.0, fade);
      _drawParticleSparks(canvas, tipB, cell, spec.primaryAccent, spec.secondaryAccent, 10, 2.0, fade);
    } else if (fx.kind == BoardFxKind.diagonalSlash) {
      final p0 = fx.isMainDiag ? Offset(cell * 0.4, cell * 0.4) : Offset(size.width - cell * 0.4, cell * 0.4);
      final p1 = fx.isMainDiag
          ? Offset(size.width - cell * 0.4, size.height - cell * 0.4)
          : Offset(cell * 0.4, size.height - cell * 0.4);
      final sweep = Curves.easeOutCubic.transform(t.clamp(0.0, 0.78) / 0.78);
      final tip = Offset.lerp(p0, p1, sweep)!;
      canvas.drawLine(
        p0,
        tip,
        Paint()
          ..color = spec.secondaryAccent.withValues(alpha: 0.82 * fade)
          ..strokeWidth = cell * 0.48 * fade
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawLine(
        p0,
        tip,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95 * fade)
          ..strokeWidth = 3.2 * fade
          ..strokeCap = StrokeCap.round,
      );
      _drawParticleSparks(canvas, tip, cell, spec.secondaryAccent, spec.primaryAccent, 18, 2.6, fade);
    } else if (fx.kind == BoardFxKind.crossfire) {
      final ease = Curves.easeOutQuart.transform(t);
      final beamGlow = Paint()
        ..color = const Color(0xFFFF5A36).withValues(alpha: 0.78 * fade)
        ..strokeWidth = 5.5 * fade
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      final beamCore = Paint()
        ..color = Colors.white.withValues(alpha: 0.92 * fade)
        ..strokeWidth = 2.0 * fade
        ..strokeCap = StrokeCap.round;
      // Fire glowing laser rays from origin square to every flipped square
      if (fx.flippedMask != null) {
        for (var sq = 0; sq < 64; sq++) {
          if (hasBit(fx.flippedMask!, sq)) {
            final target = Offset.lerp(origin, _cellCenter(sq, cell), ease)!;
            canvas.drawLine(origin, target, beamGlow);
            canvas.drawLine(origin, target, beamCore);
          }
        }
      }
      _drawParticleSparks(canvas, origin, cell, const Color(0xFFFF5A36), spec.primaryAccent, 18, 3.0, fade);
    } else if (fx.kind == BoardFxKind.comebackSurge) {
      final sweepY = size.height * (1.0 - Curves.easeOutCubic.transform(t));
      final surgeColor = const Color(0xFF34F5A4);
      canvas.drawLine(
        Offset(0, sweepY),
        Offset(size.width, sweepY),
        Paint()
          ..color = surgeColor.withValues(alpha: 0.82 * fade)
          ..strokeWidth = cell * 0.6 * fade
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawLine(
        Offset(0, sweepY),
        Offset(size.width, sweepY),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9 * fade)
          ..strokeWidth = 2.6 * fade,
      );
      _drawParticleSparks(canvas, Offset(size.width / 2, sweepY), cell, surgeColor, spec.primaryAccent, 20, 3.8, fade);
    } else if (fx.kind == BoardFxKind.perfectDraw) {
      final boardCenter = Offset(size.width / 2, size.height / 2);
      final ease = Curves.easeOutCubic.transform(t);
      final spread = size.width * 0.16 * (1.0 - ease * 0.5);
      canvas.drawCircle(
        boardCenter - Offset(spread, 0),
        size.width * 0.36 * ease,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0 * fade
          ..color = const Color(0xFFFF5A36).withValues(alpha: 0.85 * fade),
      );
      canvas.drawCircle(
        boardCenter + Offset(spread, 0),
        size.width * 0.36 * ease,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0 * fade
          ..color = spec.primaryAccent.withValues(alpha: 0.85 * fade),
      );
    } else if (fx.kind == BoardFxKind.defeatPulse) {
      final boardCenter = Offset(size.width / 2, size.height / 2);
      final ease = Curves.easeOutCubic.transform(t);
      final crimson = const Color(0xFFFF3B30);
      // Somber crimson vignette + contracting/pulsing warning rings
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = crimson.withValues(alpha: 0.16 * fade),
      );
      for (final mult in [1.0, 0.62]) {
        canvas.drawCircle(
          boardCenter,
          size.width * 0.65 * ease * mult,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.8 * fade
            ..color = crimson.withValues(alpha: 0.78 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
    } else if (fx.kind == BoardFxKind.victoryBurst) {
      final boardCenter = Offset(size.width / 2, size.height / 2);
      final ease = Curves.easeOutCubic.transform(t);
      for (final mult in [1.0, 0.72, 0.45]) {
        canvas.drawCircle(
          boardCenter,
          size.width * 0.75 * ease * mult,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.6 * fade
            ..color = (mult > 0.6 ? const Color(0xFFFFD166) : spec.primaryAccent)
                .withValues(alpha: 0.82 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      _drawParticleSparks(
        canvas,
        boardCenter,
        cell,
        const Color(0xFFFFD166),
        spec.primaryAccent,
        32,
        4.6,
        fade,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpecialEventFxPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.fx != fx;
}

class EvalBarWidget extends StatelessWidget {
  const EvalBarWidget({super.key, required this.evalBlackCp});

  final int evalBlackCp;

  @override
  Widget build(BuildContext context) {
    final spec = AppThemeStore.instance.boardSpec;
    final normalized = (evalBlackCp / 1800.0).clamp(-1.0, 1.0);
    final blackRatio = (0.5 + normalized * 0.45).clamp(0.05, 0.95);
    final text = evalBlackCp.abs() >= 500000
        ? 'EXACT ${evalBlackCp > 0 ? '+' : ''}${(evalBlackCp > 0 ? evalBlackCp - 500000 : evalBlackCp + 500000) ~/ 1000}'
        : 'Eval ${(evalBlackCp / 100).toStringAsFixed(1)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: spec.primaryAccent.withValues(alpha: 0.28),
              width: 0.8,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 11,
              child: Row(
                children: [
                  Expanded(
                    flex: (blackRatio * 1000).round(),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF14191F), Color(0xFF28191B)],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: ((1.0 - blackRatio) * 1000).round(),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFC2E7F2), Color(0xFFEDF8FC)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Black', style: TextStyle(fontSize: 11, color: spec.tertiaryAccent)),
            Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: spec.primaryAccent,
              ),
            ),
            Text('White', style: TextStyle(fontSize: 11, color: spec.coordColor)),
          ],
        ),
      ],
    );
  }
}
