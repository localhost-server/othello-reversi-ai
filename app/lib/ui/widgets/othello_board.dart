import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';

/// High-resolution photorealistic Futuristic Omni AI disc sprites modeled
/// directly after the app icon:
/// - Black: sculpted glossy obsidian + chrome bevel + glowing crimson-amber core.
/// - White: radial brushed titanium + recessed glowing electric-cyan circuit ring.
class OmniDiscWidget extends StatelessWidget {
  const OmniDiscWidget({
    super.key,
    required this.isBlack,
    this.size,
    this.isLast = false,
  });

  static const String _blackAsset = 'assets/images/disc_black.png';
  static const String _whiteAsset = 'assets/images/disc_white.png';

  final bool isBlack;
  final double? size;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final content = DecoratedBox(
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
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          Image.asset(
            isBlack ? _blackAsset : _whiteAsset,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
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
      ),
    );

    if (size != null) {
      return SizedBox(width: size, height: size, child: content);
    }
    return content;
  }
}

class OthelloBoardWidget extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    int? bestScore;
    if (showHeatmap && moveScores != null && moveScores!.isNotEmpty) {
      bestScore = moveScores!.values.reduce((a, b) => a > b ? a : b);
    }

    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(1, 1, 2, 2),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0E252C),
                  Color(0xFF09171C),
                  Color(0xFF10282F),
                ],
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                const BoxShadow(color: Colors.black87, blurRadius: 14, offset: Offset(0, 6)),
                BoxShadow(
                  color: const Color(0xFF3CEEFF).withValues(alpha: 0.16),
                  blurRadius: 18,
                  spreadRadius: 0.5,
                ),
              ],
              border: Border.all(
                color: const Color(0xFF3691A4).withValues(alpha: 0.78),
                width: 1.25,
              ),
            ),
            child: Column(
              children: [
                _colLabels(),
                Expanded(
                  child: Row(
                    children: [
                      _rowLabels(),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment.center,
                                    radius: 0.95,
                                    colors: [
                                      Color(0xFF21424A),
                                      Color(0xFF12272D),
                                    ],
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
                                  final isBlack = hasBit(black, sq);
                                  final isWhite = hasBit(white, sq);
                                  final isLegal = hasBit(legalMask, sq);
                                  final isLast = lastMove == sq;
                                  final isBest = bestMoveHint == sq;
                                  final isAssist =
                                      assistMoveSq == sq && !isBlack && !isWhite && isLegal;
                                  final score = moveScores?[sq];

                                  // Rich cyber-emerald slate cells so jet-black & silver discs both pop!
                                  Color cellColor = ((sq ~/ 8 + sq % 8) % 2 == 0)
                                      ? const Color(0xFF1E3C44).withValues(alpha: 0.90)
                                      : const Color(0xFF162F36).withValues(alpha: 0.92);
                                  if (isLast) {
                                    cellColor = const Color(0xFF284643).withValues(alpha: 0.95);
                                  } else if (isAssist) {
                                    cellColor = const Color(0xFF3A1D22).withValues(alpha: 0.94);
                                  }

                                  return GestureDetector(
                                    onTap: (interactive && isLegal) ? () => onSquareTap(sq) : null,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: cellColor,
                                        border: isAssist
                                            ? Border.all(
                                                color: const Color(0xFFFF5A36),
                                                width: 2.0,
                                              )
                                            : (isBest
                                                ? Border.all(
                                                    color: const Color(0xFFF5B863),
                                                    width: 1.9,
                                                  )
                                                : (isLast
                                                    ? Border.all(
                                                        color: const Color(0xFFF5B863)
                                                            .withValues(alpha: 0.7),
                                                        width: 1.15,
                                                      )
                                                    : Border.all(
                                                        color: const Color(0xFF2D5B69)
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
                                              child: OmniDiscWidget(
                                                isBlack: isBlack,
                                                isLast: isLast,
                                              ),
                                            ),
                                          if (!isBlack && !isWhite && isLegal)
                                            _legalOverlay(score, bestScore, isAssist: isAssist),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                              // Subtle futuristic cyan & gold neural circuit traces along seams
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _NeuralBoardCircuitPainter(),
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
          if (passBanner != null)
            IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xEB071215),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF5B863), width: 1.5),
                  boxShadow: [
                    const BoxShadow(color: Colors.black87, blurRadius: 14),
                    BoxShadow(
                      color: const Color(0xFFF5B863).withValues(alpha: 0.25),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'PASS',
                      style: TextStyle(
                        color: Color(0xFFF5B863),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      passBanner!,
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
  }

  Widget _legalOverlay(int? score, int? bestScore, {bool isAssist = false}) {
    if (isAssist && !showHeatmap) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFFF5A36).withValues(alpha: 0.25),
          border: Border.all(color: const Color(0xFFFF5A36), width: 2.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5A36).withValues(alpha: 0.6),
              blurRadius: 7,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Container(
          width: 9,
          height: 9,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFFF3B30),
          ),
        ),
      );
    }
    if (showHeatmap && score != null && bestScore != null) {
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
        color: const Color(0xFF3CEEFF).withValues(alpha: 0.22),
        border: Border.all(
          color: const Color(0xFFB2F5FF).withValues(alpha: 0.8),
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

  Widget _colLabels() {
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
                      color: const Color(0xFF8EF0FF).withValues(alpha: 0.8),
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

  Widget _rowLabels() {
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
                  color: const Color(0xFF8EF0FF).withValues(alpha: 0.8),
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

class _NeuralBoardCircuitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8.0;
    final mid = cell * 4.0;

    final cyanTrace = Paint()
      ..color = const Color(0xFF3CEEFF).withValues(alpha: 0.30)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    final goldTrace = Paint()
      ..color = const Color(0xFFF5B863).withValues(alpha: 0.28)
      ..strokeWidth = 0.95
      ..style = PaintingStyle.stroke;

    final nodeCyan = Paint()..color = const Color(0xFF5CF2FF).withValues(alpha: 0.72);
    final nodeGold = Paint()..color = const Color(0xFFF5B863).withValues(alpha: 0.72);

    // Glowing central neural axis seams (echoing the 2x2 icon cross)
    canvas.drawLine(Offset(mid, 0), Offset(mid, size.height), cyanTrace);
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), cyanTrace);

    // Parallel gold micro-bus lines flanking the central cross
    canvas.drawLine(Offset(mid - 3.5, cell * 1.5), Offset(mid - 3.5, cell * 6.5), goldTrace);
    canvas.drawLine(Offset(cell * 1.5, mid + 3.5), Offset(cell * 6.5, mid + 3.5), goldTrace);

    // Subtle 45-degree circuit elbows radiating near the 4 classic Othello star points
    final starPoints = [
      Offset(cell * 2, cell * 2),
      Offset(cell * 6, cell * 2),
      Offset(cell * 2, cell * 6),
      Offset(cell * 6, cell * 6),
    ];

    for (var i = 0; i < starPoints.length; i++) {
      final p = starPoints[i];
      final dx = p.dx < mid ? 1.0 : -1.0;
      final dy = p.dy < mid ? 1.0 : -1.0;
      final path = Path()
        ..moveTo(p.dx, p.dy)
        ..lineTo(p.dx + dx * cell * 0.45, p.dy + dy * cell * 0.45)
        ..lineTo(p.dx + dx * cell * 1.15, p.dy + dy * cell * 0.45);
      canvas.drawPath(path, i.isEven ? goldTrace : cyanTrace);
      canvas.drawCircle(p, 2.5, i.isEven ? nodeGold : nodeCyan);
    }

    // Center AI nexus dot
    canvas.drawCircle(Offset(mid, mid), 3.0, nodeCyan);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class EvalBarWidget extends StatelessWidget {
  const EvalBarWidget({super.key, required this.evalBlackCp});

  final int evalBlackCp;

  @override
  Widget build(BuildContext context) {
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
              color: const Color(0xFF3CEEFF).withValues(alpha: 0.28),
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
            const Text('Black', style: TextStyle(fontSize: 11, color: Color(0xFFFF8F75))),
            Text(
              text,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3CEEFF),
              ),
            ),
            const Text('White', style: TextStyle(fontSize: 11, color: Color(0xFFA7ECF7))),
          ],
        ),
      ],
    );
  }
}
