import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../../engine/opening_book.dart';

const int kOpeningFxDurationMs = 1550;

Color openingAccentColor(OpeningVisualKind kind) => switch (kind) {
      OpeningVisualKind.perpendicular => const Color(0xFF22D3EE),
      OpeningVisualKind.diagonal => const Color(0xFF10B981),
      OpeningVisualKind.parallel => const Color(0xFFF59E0B),
      OpeningVisualKind.tiger => const Color(0xFFFF9F1C),
      OpeningVisualKind.cat => const Color(0xFFA855F7),
      OpeningVisualKind.cow => const Color(0xFF10B981),
      OpeningVisualKind.buffalo => const Color(0xFF38BDF8),
      OpeningVisualKind.snake => const Color(0xFF22C55E),
      OpeningVisualKind.bat => const Color(0xFFF43F5E),
      OpeningVisualKind.rabbit => const Color(0xFF67E8F9),
      OpeningVisualKind.rose => const Color(0xFFFB7185),
      OpeningVisualKind.rocket => const Color(0xFFF59E0B),
    };

Color openingSecondaryColor(OpeningVisualKind kind) => switch (kind) {
      OpeningVisualKind.perpendicular => const Color(0xFFFFD166),
      OpeningVisualKind.diagonal => const Color(0xFF38BDF8),
      OpeningVisualKind.parallel => const Color(0xFFEC4899),
      OpeningVisualKind.tiger => const Color(0xFFFF5400),
      OpeningVisualKind.cat => const Color(0xFF22D3EE),
      OpeningVisualKind.cow => const Color(0xFF38BDF8),
      OpeningVisualKind.buffalo => const Color(0xFF3B82F6),
      OpeningVisualKind.snake => const Color(0xFF2DD4BF),
      OpeningVisualKind.bat => const Color(0xFFA855F7),
      OpeningVisualKind.rabbit => const Color(0xFFFBBF24),
      OpeningVisualKind.rose => const Color(0xFFF59E0B),
      OpeningVisualKind.rocket => const Color(0xFF38BDF8),
    };

/// Non-blocking futuristic opening callout overlay rendered over the Othello
/// board during live matches whenever a canonical WOF opening is formed.
class OpeningFxOverlay extends StatefulWidget {
  const OpeningFxOverlay({
    super.key,
    required this.opening,
    required this.serial,
    this.delayMs = 0,
  });

  final OthelloOpening? opening;
  final int serial;
  final int delayMs;

  @override
  State<OpeningFxOverlay> createState() => _OpeningFxOverlayState();
}

class _OpeningFxOverlayState extends State<OpeningFxOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  OthelloOpening? _displayOpening;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: kOpeningFxDurationMs),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _displayOpening = null);
        }
      });
    if (widget.opening != null && widget.serial > 0) {
      _scheduleOpening(widget.opening!, widget.delayMs);
    }
  }

  void _scheduleOpening(OthelloOpening op, int delayMs) {
    _delayTimer?.cancel();
    _controller.stop();
    if (delayMs > 0) {
      _displayOpening = null;
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (!mounted) return;
        setState(() => _displayOpening = op);
        _controller.forward(from: 0.0);
      });
    } else {
      _displayOpening = op;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant OpeningFxOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.opening == null) {
      _delayTimer?.cancel();
      if (_displayOpening != null) {
        _controller.stop();
        _displayOpening = null;
      }
      return;
    }
    if (widget.serial != oldWidget.serial) {
      _scheduleOpening(widget.opening!, widget.delayMs);
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final op = _displayOpening;
    if (op == null) return const SizedBox.shrink();

    final primary = openingAccentColor(op.visual);
    final secondary = openingSecondaryColor(op.visual);
    final emblemAsset = op.emblemAsset;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final fadeIn = (t / 0.14).clamp(0.0, 1.0);
          final fadeOut = t < 0.76 ? 1.0 : (1.0 - (t - 0.76) / 0.24).clamp(0.0, 1.0);
          final opacity = (fadeIn * fadeOut).clamp(0.0, 1.0);
          if (opacity <= 0.001) return const SizedBox.shrink();

          final popScale = t < 0.22
              ? 0.58 + 0.42 * Curves.easeOutBack.transform((t / 0.22).clamp(0.0, 1.0))
              : 1.0 + 0.03 * math.sin((t - 0.22) * math.pi * 2.5);

          return Opacity(
            opacity: opacity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _OpeningGeometryPainter(
                    visual: op.visual,
                    progress: t,
                    primary: primary,
                    secondary: secondary,
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (emblemAsset != null) ...[
                        Transform.scale(
                          scale: popScale,
                          child: Container(
                            width: 154,
                            height: 154,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  primary.withValues(alpha: 0.24),
                                  secondary.withValues(alpha: 0.08),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.58, 1.0],
                              ),
                            ),
                            padding: const EdgeInsets.all(6),
                            child: Image.asset(
                              emblemAsset,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ] else ...[
                        const SizedBox(height: 88),
                      ],
                      Transform.scale(
                        scale: 0.88 + 0.12 * Curves.easeOutCubic.transform(fadeIn),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xEE07111A),
                                Color.alphaBlend(primary.withValues(alpha: 0.18), const Color(0xEE091521)),
                                const Color(0xEE07111A),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: primary.withValues(alpha: 0.88),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: primary.withValues(alpha: 0.45),
                                blurRadius: 18,
                                spreadRadius: 1,
                              ),
                              BoxShadow(
                                color: secondary.withValues(alpha: 0.25),
                                blurRadius: 28,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                op.bannerTitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.4,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(color: primary.withValues(alpha: 0.9), blurRadius: 12),
                                  ],
                                ),
                              ),
                              if (!op.isRootFamily)
                                Padding(
                                  padding: const EdgeInsets.only(top: 1.5),
                                  child: Text(
                                    '${op.family.toUpperCase()} FAMILY',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                      color: primary.withValues(alpha: 0.95),
                                    ),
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
          );
        },
      ),
    );
  }
}

class _OpeningGeometryPainter extends CustomPainter {
  const _OpeningGeometryPainter({
    required this.visual,
    required this.progress,
    required this.primary,
    required this.secondary,
  });

  final OpeningVisualKind visual;
  final double progress;
  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final sweep = Curves.easeOutCubic.transform((progress / 0.48).clamp(0.0, 1.0));
    final pulse = 0.72 + 0.28 * math.sin(progress * math.pi * 4.0);

    switch (visual) {
      case OpeningVisualKind.perpendicular:
        _paintPerpendicularLasers(canvas, size, center, sweep, pulse);
      case OpeningVisualKind.diagonal:
        _paintDiagonalSlash(canvas, size, center, sweep, pulse);
      case OpeningVisualKind.parallel:
        _paintParallelRails(canvas, size, center, sweep, pulse);
      default:
        _paintHologramRings(canvas, size, center, sweep, pulse);
    }
  }

  void _paintBeam(Canvas canvas, Offset a, Offset b, Color color, double width) {
    final glow = Paint()
      ..color = color.withValues(alpha: 0.34)
      ..strokeWidth = width * 3.8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    final core = Paint()
      ..color = color.withValues(alpha: 0.95)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final hot = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = width * 0.36
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(a, b, glow);
    canvas.drawLine(a, b, core);
    canvas.drawLine(a, b, hot);
  }

  void _paintPerpendicularLasers(
      Canvas canvas, Size size, Offset c, double sweep, double pulse) {
    final half = size.width * 0.44 * sweep;
    // Horizontal & vertical 90-degree laser beams
    _paintBeam(canvas, Offset(c.dx - half, c.dy), Offset(c.dx + half, c.dy), primary, 3.2);
    _paintBeam(canvas, Offset(c.dx, c.dy - half), Offset(c.dx, c.dy + half), secondary, 3.2);

    // Crisp glowing 90-degree right-angle bracket at center
    final box = size.width * 0.085 * sweep;
    final bracket = Paint()
      ..color = secondary.withValues(alpha: 0.92 * pulse)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final path = Path()
      ..moveTo(c.dx + box, c.dy)
      ..lineTo(c.dx + box, c.dy - box)
      ..lineTo(c.dx, c.dy - box);
    canvas.drawPath(path, bracket);

    // Expanding shock ring
    final ringR = size.width * (0.08 + 0.32 * Curves.easeOut.transform(progress));
    canvas.drawCircle(
      c,
      ringR,
      Paint()
        ..color = primary.withValues(alpha: (1.0 - progress) * 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  void _paintDiagonalSlash(
      Canvas canvas, Size size, Offset c, double sweep, double pulse) {
    final half = size.width * 0.44 * sweep;
    // Primary 45-degree diagonal energy slash
    _paintBeam(
      canvas,
      Offset(c.dx - half, c.dy - half),
      Offset(c.dx + half, c.dy + half),
      primary,
      4.0,
    );
    // Subtle twin offset trails
    final offset = size.width * 0.032;
    _paintBeam(
      canvas,
      Offset(c.dx - half * 0.72 + offset, c.dy - half * 0.72 - offset),
      Offset(c.dx + half * 0.72 + offset, c.dy + half * 0.72 - offset),
      secondary,
      1.6,
    );
    _paintBeam(
      canvas,
      Offset(c.dx - half * 0.72 - offset, c.dy - half * 0.72 + offset),
      Offset(c.dx + half * 0.72 - offset, c.dy + half * 0.72 + offset),
      secondary,
      1.6,
    );
    // Center diamond burst
    final d = size.width * 0.07 * sweep * pulse;
    final diamond = Path()
      ..moveTo(c.dx, c.dy - d)
      ..lineTo(c.dx + d, c.dy)
      ..lineTo(c.dx, c.dy + d)
      ..lineTo(c.dx - d, c.dy)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()
        ..color = secondary.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  void _paintParallelRails(
      Canvas canvas, Size size, Offset c, double sweep, double pulse) {
    final half = size.width * 0.44 * sweep;
    final gap = size.height * 0.09;
    // Twin parallel neon rails
    _paintBeam(
      canvas,
      Offset(c.dx - half, c.dy - gap),
      Offset(c.dx + half, c.dy - gap),
      primary,
      3.5,
    );
    _paintBeam(
      canvas,
      Offset(c.dx - half, c.dy + gap),
      Offset(c.dx + half, c.dy + gap),
      secondary,
      3.5,
    );
    // Synchronized energy ticks between the two rails
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45 * pulse)
      ..strokeWidth = 1.6;
    for (var i = -2; i <= 2; i++) {
      final x = c.dx + i * (size.width * 0.12) * sweep;
      canvas.drawLine(Offset(x, c.dy - gap + 6), Offset(x, c.dy + gap - 6), tickPaint);
    }
  }

  void _paintHologramRings(
      Canvas canvas, Size size, Offset c, double sweep, double pulse) {
    final emblemCenter = Offset(c.dx, c.dy - 20);
    final baseR = 82.0 * (0.76 + 0.24 * sweep);

    // Outer expanding holographic pulse wave
    final waveR = 74.0 + 78.0 * Curves.easeOut.transform(progress);
    canvas.drawCircle(
      emblemCenter,
      waveR,
      Paint()
        ..color = primary.withValues(alpha: (1.0 - progress) * 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Rotating segmented cyber radar arcs around the hologram
    final rot = progress * math.pi * 1.4;
    final arcPaint = Paint()
      ..color = primary.withValues(alpha: 0.72 * pulse)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(center: emblemCenter, radius: baseR);
    for (var k = 0; k < 3; k++) {
      canvas.drawArc(rect, rot + k * (2 * math.pi / 3), 0.95, false, arcPaint);
    }

    final innerRect = Rect.fromCircle(center: emblemCenter, radius: baseR * 0.86);
    final innerPaint = Paint()
      ..color = secondary.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var k = 0; k < 4; k++) {
      canvas.drawArc(innerRect, -rot * 1.3 + k * (math.pi / 2), 0.52, false, innerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OpeningGeometryPainter old) =>
      old.progress != progress || old.visual != visual;
}
