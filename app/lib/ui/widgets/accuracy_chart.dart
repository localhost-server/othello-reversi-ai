import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';

class AccuracyChart extends StatelessWidget {
  const AccuracyChart({super.key, required this.history});

  final List<MoveHistoryEntry> history;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const SizedBox(
        height: 90,
        child: Center(
          child: Text('Play moves to see evaluation & blunder chart.', style: TextStyle(color: Colors.white54)),
        ),
      );
    }
    return SizedBox(
      height: 110,
      child: CustomPaint(
        painter: _EvalGraphPainter(history),
        child: Container(),
      ),
    );
  }
}

class _EvalGraphPainter extends CustomPainter {
  _EvalGraphPainter(this.history);
  final List<MoveHistoryEntry> history;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF111827);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      bg,
    );

    final midY = size.height / 2;
    final zeroPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), zeroPaint);

    final path = Path();
    final stepX = history.length > 1 ? size.width / (history.length - 1) : size.width;
    final linePaint = Paint()
      ..color = Colors.tealAccent
      ..strokeWidth = 2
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
          3.5,
          Paint()..color = Colors.redAccent,
        );
      }
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _EvalGraphPainter oldDelegate) =>
      oldDelegate.history.length != history.length;
}
