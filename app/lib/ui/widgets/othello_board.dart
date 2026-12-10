import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';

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
              color: const Color(0xFF0E2920),
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4)),
              ],
              border: Border.all(color: const Color(0xFF285C47), width: 1),
            ),
            child: Column(
          children: [
            _colLabels(),
            Expanded(
              child: Row(
                children: [
                  _rowLabels(),
                  Expanded(
                    child: GridView.builder(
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
                        final isAssist = assistMoveSq == sq && !isBlack && !isWhite && isLegal;
                        final score = moveScores?[sq];

                        Color cellColor = ((sq ~/ 8 + sq % 8) % 2 == 0)
                            ? const Color(0xFF156E4B)
                            : const Color(0xFF126142);
                        if (isLast) {
                          cellColor = const Color(0xFF1E845A);
                        } else if (isAssist) {
                          cellColor = const Color(0xFF2E5A46);
                        }

                        return GestureDetector(
                          onTap: (interactive && isLegal) ? () => onSquareTap(sq) : null,
                          child: Container(
                            decoration: BoxDecoration(
                              color: cellColor,
                              border: isAssist
                                  ? Border.all(color: Colors.redAccent, width: 2.2)
                                  : (isBest
                                      ? Border.all(color: Colors.amberAccent, width: 2)
                                      : Border.all(color: const Color(0xFF0A3D28), width: 0.6)),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (isBlack || isWhite)
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    margin: const EdgeInsets.all(2.2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        center: const Alignment(-0.3, -0.35),
                                        colors: isBlack
                                            ? [const Color(0xFF3E454E), const Color(0xFF0C0E12)]
                                            : [const Color(0xFFFFFFFF), const Color(0xFFCFD6DF)],
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black45,
                                          blurRadius: 3,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (isLast && (isBlack || isWhite))
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isBlack ? Colors.amberAccent : Colors.tealAccent.shade700,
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
                  color: const Color(0xE60B1117),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amberAccent, width: 1.5),
                  boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 12)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'PASS',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      passBanner!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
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
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.redAccent.withValues(alpha: 0.25),
          border: Border.all(color: Colors.redAccent, width: 2.2),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 10,
          height: 10,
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
          ? const Color(0xFF4ADE80)
          : (delta >= -200 ? const Color(0xFFFACC15) : const Color(0xFFF87171));
      final display = score.abs() >= 500000
          ? '${score > 0 ? '+' : ''}${(score > 0 ? score - 500000 : score + 500000) ~/ 1000}'
          : (score / 100).toStringAsFixed(1);
      return Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(4),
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
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.35),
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
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 9,
                      height: 1.0,
                      fontWeight: FontWeight.w600,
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
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 9,
                  height: 1.0,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EvalBarWidget extends StatelessWidget {
  const EvalBarWidget({super.key, required this.evalBlackCp});

  final int evalBlackCp;

  @override
  Widget build(BuildContext context) {
    // Map centipawn score (-2000..+2000) to 0.05..0.95 black ratio
    final normalized = (evalBlackCp / 1800.0).clamp(-1.0, 1.0);
    final blackRatio = (0.5 + normalized * 0.45).clamp(0.05, 0.95);
    final text = evalBlackCp.abs() >= 500000
        ? 'EXACT ${evalBlackCp > 0 ? '+' : ''}${(evalBlackCp > 0 ? evalBlackCp - 500000 : evalBlackCp + 500000) ~/ 1000}'
        : 'Eval ${(evalBlackCp / 100).toStringAsFixed(1)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                Expanded(
                  flex: (blackRatio * 1000).round(),
                  child: Container(color: const Color(0xFF1A1F24)),
                ),
                Expanded(
                  flex: ((1.0 - blackRatio) * 1000).round(),
                  child: Container(color: const Color(0xFFE5E7EB)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Black', style: TextStyle(fontSize: 11, color: Colors.white70)),
            Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.tealAccent)),
            const Text('White', style: TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ],
    );
  }
}
