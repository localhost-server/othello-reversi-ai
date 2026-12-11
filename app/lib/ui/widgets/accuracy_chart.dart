import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';
import '../../theme/app_theme_store.dart';

class AccuracyChart extends StatelessWidget {
  const AccuracyChart({super.key, required this.history});

  final List<MoveHistoryEntry> history;

  @override
  Widget build(BuildContext context) {
    final spec = AppThemeStore.instance.boardSpec;
    if (history.isEmpty) {
      return Container(
        height: 90,
        decoration: BoxDecoration(
          color: spec.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: spec.primaryAccent.withValues(alpha: 0.16)),
        ),
        child: const Center(
          child: Text(
            'Play moves to see evaluation & blunder chart.',
            style: TextStyle(color: Color(0xFF7B98A2)),
          ),
        ),
      );
    }
    return SizedBox(
      height: 110,
      child: CustomPaint(
        painter: _EvalGraphPainter(history, spec),
        child: Container(),
      ),
    );
  }
}

class _EvalGraphPainter extends CustomPainter {
  _EvalGraphPainter(this.history, this.spec);
  final List<MoveHistoryEntry> history;
  final BoardThemeSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(rrect, Paint()..color = spec.cardBg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = spec.primaryAccent.withValues(alpha: 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final midY = size.height / 2;
    final zeroPaint = Paint()
      ..color = spec.primaryAccent.withValues(alpha: 0.2)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), zeroPaint);

    final path = Path();
    final stepX = history.length > 1 ? size.width / (history.length - 1) : size.width;
    final linePaint = Paint()
      ..color = spec.primaryAccent
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < history.length; i++) {
      final cp = history[i].evalBlackCp.clamp(-2000, 2000);
      final y = midY - (cp / 2000.0) * (size.height * 0.42);
      final x = history.length > 1 ? i * stepX : size.width / 2;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      if (history[i].isBlunder) {
        canvas.drawCircle(
          Offset(x, y),
          3.8,
          Paint()..color = spec.tertiaryAccent,
        );
      }
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _EvalGraphPainter oldDelegate) =>
      oldDelegate.history.length != history.length || oldDelegate.spec.id != spec.id;
}
