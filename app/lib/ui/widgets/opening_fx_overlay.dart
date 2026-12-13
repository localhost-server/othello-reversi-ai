import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../../engine/opening_book.dart';

const int kOpeningFxDurationMs = 1550;

({Color primary, Color secondary, double hueDeg}) openingPaletteFor(OthelloOpening op) {
  switch (op.name) {
    // --- Cow / Heath / Chimney family (base emerald-teal) ---
    case 'Cow':
      return (primary: const Color(0xFF10B981), secondary: const Color(0xFF38BDF8), hueDeg: 0);
    case 'Chimney':
      return (primary: const Color(0xFF38BDF8), secondary: const Color(0xFF818CF8), hueDeg: 40);
    case 'Heath/Tobidashi':
      return (primary: const Color(0xFF84CC16), secondary: const Color(0xFFFACC15), hueDeg: -48);
    case 'Heath-Chimney':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFFFB7185), hueDeg: 145);
    case 'Iwasaki Variation':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFF22D3EE), hueDeg: 95);

    // --- Rose family (base ruby-crimson) ---
    case 'Rose':
      return (primary: const Color(0xFFEC4899), secondary: const Color(0xFFC084FC), hueDeg: 0);
    case 'Rose-Bill':
      return (primary: const Color(0xFFFBBF24), secondary: const Color(0xFFF97316), hueDeg: 38);
    case 'Central Rose-Bill/Dead Draw':
      return (primary: const Color(0xFF22D3EE), secondary: const Color(0xFF60A5FA), hueDeg: 185);
    case 'Tamenori':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFFF472B6), hueDeg: 245);
    case 'Rose-Birdie/Rose-Tamenori':
      return (primary: const Color(0xFF10B981), secondary: const Color(0xFFFDE047), hueDeg: 140);
    case 'Rose-v-Toth':
      return (primary: const Color(0xFFF43F5E), secondary: const Color(0xFF38BDF8), hueDeg: 28);
    case 'Owaku':
      return (primary: const Color(0xFF8B5CF6), secondary: const Color(0xFF2DD4BF), hueDeg: 225);

    // --- Tiger family (base fiery amber-gold) ---
    case 'Tiger Category':
      return (primary: const Color(0xFFFFB703), secondary: const Color(0xFFFF5400), hueDeg: 0);
    case 'Tiger Dog Category':
      return (primary: const Color(0xFFFB923C), secondary: const Color(0xFF22D3EE), hueDeg: 0);
    case 'Dragon':
      return (primary: const Color(0xFFEF4444), secondary: const Color(0xFFFBBF24), hueDeg: 0);
    case 'Fuujin':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFF38BDF8), hueDeg: 115);
    case 'Shrimp':
      return (primary: const Color(0xFFFB7185), secondary: const Color(0xFF22D3EE), hueDeg: 0);
    case 'Crayfish':
      return (primary: const Color(0xFFF97316), secondary: const Color(0xFFFACC15), hueDeg: 42);
    case 'Tiger':
      return (primary: const Color(0xFFFF4D4F), secondary: const Color(0xFFFFD166), hueDeg: -20);
    case 'Tiger(Many Blacks)':
      return (primary: const Color(0xFFFF9F1C), secondary: const Color(0xFFFB7185), hueDeg: -38);
    case 'Mako Tiger':
      return (primary: const Color(0xFF0EA5E9), secondary: const Color(0xFF38BDF8), hueDeg: 185);
    case 'Tama Plaza':
      return (primary: const Color(0xFFEC4899), secondary: const Color(0xFF22D3EE), hueDeg: 295);
    case 'Logistello':
      return (primary: const Color(0xFF2DD4BF), secondary: const Color(0xFF818CF8), hueDeg: 148);
    case 'Banana':
      return (primary: const Color(0xFFFACC15), secondary: const Color(0xFF2DD4BF), hueDeg: 0);
    case 'Stephenson':
      return (primary: const Color(0xFF06B6D4), secondary: const Color(0xFF38BDF8), hueDeg: 165);
    case "Leader's Tiger":
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFFEC4899), hueDeg: 265);
    case 'Brightwell':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFF2DD4BF), hueDeg: 85);
    case 'Aubrey/Tanaka':
      return (primary: const Color(0xFF3B82F6), secondary: const Color(0xFF67E8F9), hueDeg: 205);
    case 'Kung':
      return (primary: const Color(0xFFF43F5E), secondary: const Color(0xFFFBBF24), hueDeg: 310);
    case 'No-Kung':
      return (primary: const Color(0xFF14B8A6), secondary: const Color(0xFF60A5FA), hueDeg: 135);
    case "Comp'Oth":
      return (primary: const Color(0xFF38BDF8), secondary: const Color(0xFFFDE68A), hueDeg: 190);
    case 'Ishii':
      return (primary: const Color(0xFFD946EF), secondary: const Color(0xFF818CF8), hueDeg: 285);
    case 'Mainline Tiger':
      return (primary: const Color(0xFFFFD166), secondary: const Color(0xFFFFF3B0), hueDeg: 22);

    // --- Sailboat, Aircraft, Chicken, Tank families ---
    case 'Sailboat':
      return (primary: const Color(0xFF38BDF8), secondary: const Color(0xFFE0F2FE), hueDeg: 0);
    case 'Swift Boat':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFF22D3EE), hueDeg: -45);
    case 'Sinking Boat':
      return (primary: const Color(0xFFF43F5E), secondary: const Color(0xFF818CF8), hueDeg: 155);
    case 'Aircraft/Feldborg':
      return (primary: const Color(0xFF38BDF8), secondary: const Color(0xFFEC4899), hueDeg: 0);
    case 'Chicken':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFFEF4444), hueDeg: 0);
    case 'Chicken Hook':
      return (primary: const Color(0xFF22D3EE), secondary: const Color(0xFFFACC15), hueDeg: 165);
    case 'Chicken Straight':
      return (primary: const Color(0xFF84CC16), secondary: const Color(0xFF22D3EE), hueDeg: 78);
    case 'Chicken Upper':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFFFB7185), hueDeg: 255);
    case 'Tank':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFFFACC15), hueDeg: 0);

    // --- Cat family (base electric violet) ---
    case 'Cat Category':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFF22D3EE), hueDeg: 0);
    case 'Cat':
      return (primary: const Color(0xFFEC4899), secondary: const Color(0xFFFBBF24), hueDeg: 50);
    case 'Raccoon Dog':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFF34D399), hueDeg: 118);

    // --- Buffalo family (base electric blue) ---
    case 'Buffalo/Kenichi Variation':
      return (primary: const Color(0xFF3B82F6), secondary: const Color(0xFF38BDF8), hueDeg: 0);
    case 'Maruoka Buffalo':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFFFB7185), hueDeg: 145);
    case 'Tanida Buffalo':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFF2DD4BF), hueDeg: -95);
    case 'Hokuriku Buffalo':
      return (primary: const Color(0xFFC084FC), secondary: const Color(0xFF22D3EE), hueDeg: 80);

    // --- Bat family (base crimson-magenta) ---
    case 'Cow Bat/Bat/Cambridge':
      return (primary: const Color(0xFFF43F5E), secondary: const Color(0xFFA855F7), hueDeg: 0);
    case 'Heath-Bat':
      return (primary: const Color(0xFF10B981), secondary: const Color(0xFFA3E635), hueDeg: 145);
    case 'Bat (Kling Alternative)':
      return (primary: const Color(0xFFFB923C), secondary: const Color(0xFFF472B6), hueDeg: 35);
    case 'Bat (Kling Continuation)':
      return (primary: const Color(0xFF06B6D4), secondary: const Color(0xFFA855F7), hueDeg: 195);
    case 'Tanida':
      return (primary: const Color(0xFF22D3EE), secondary: const Color(0xFF3B82F6), hueDeg: 210);
    case 'Maruoka':
      return (primary: const Color(0xFFFBBF24), secondary: const Color(0xFFF97316), hueDeg: 52);
    case 'Melnikov/Bat(Piau 1)':
      return (primary: const Color(0xFF8B5CF6), secondary: const Color(0xFFF472B6), hueDeg: 280);

    // --- Rabbit, Snake & Rocket families ---
    case 'Rabbit':
      return (primary: const Color(0xFF67E8F9), secondary: const Color(0xFFFBBF24), hueDeg: 0);
    case 'Wild Rabbit':
      return (primary: const Color(0xFFFB7185), secondary: const Color(0xFFF59E0B), hueDeg: 155);
    case 'No Rabbit':
      return (primary: const Color(0xFFEF4444), secondary: const Color(0xFFF472B6), hueDeg: 170);
    case 'Mimura':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFF38BDF8), hueDeg: -65);
    case 'Ralle':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFF38BDF8), hueDeg: 92);
    case 'Crane':
      return (primary: const Color(0xFF38BDF8), secondary: const Color(0xFFE0F2FE), hueDeg: 0);
    case 'Horse':
      return (primary: const Color(0xFFF97316), secondary: const Color(0xFFFACC15), hueDeg: 185);
    case 'Deer':
      return (primary: const Color(0xFF34D399), secondary: const Color(0xFFFDE047), hueDeg: -110);
    case 'Mouse':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFF22D3EE), hueDeg: 0);
    case 'Snake/Peasant':
      return (primary: const Color(0xFF22C55E), secondary: const Color(0xFF2DD4BF), hueDeg: 0);
    case 'Sand Snake':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFFFDE047), hueDeg: -72);
    case 'Mamushi':
      return (primary: const Color(0xFFEF4444), secondary: const Color(0xFFFB923C), hueDeg: -115);
    case 'Tsuchinoko':
      return (primary: const Color(0xFFA855F7), secondary: const Color(0xFF38BDF8), hueDeg: 145);
    case 'Rocket':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFF38BDF8), hueDeg: 0);
    case 'Swallow':
      return (primary: const Color(0xFF22D3EE), secondary: const Color(0xFFA855F7), hueDeg: 170);

    // --- Geometric Laser families ---
    case 'Perpendicular Opening':
      return (primary: const Color(0xFF22D3EE), secondary: const Color(0xFFFFD166), hueDeg: 0);
    case 'Diagonal Opening':
      return (primary: const Color(0xFF10B981), secondary: const Color(0xFF38BDF8), hueDeg: 0);
    case 'Parallel Opening':
      return (primary: const Color(0xFFF59E0B), secondary: const Color(0xFFEC4899), hueDeg: 0);
    default:
      final basePrimary = openingAccentColor(op.visual);
      final baseSecondary = openingSecondaryColor(op.visual);
      if (op.emblemAsset == null) {
        final hash = op.name.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0xFFFF);
        final shift = ((hash * 137.508) % 300.0) + 30.0;
        final pHsl = HSLColor.fromColor(basePrimary);
        final sHsl = HSLColor.fromColor(baseSecondary);
        return (
          primary: pHsl.withHue((pHsl.hue + shift) % 360.0).toColor(),
          secondary: sHsl.withHue((sHsl.hue + shift) % 360.0).toColor(),
          hueDeg: 0,
        );
      }
      final hash = op.name.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0xFFFF);
      final hueDeg = ((hash * 137.508) % 300.0) + 30.0;
      final pHsl = HSLColor.fromColor(basePrimary);
      final sHsl = HSLColor.fromColor(baseSecondary);
      return (
        primary: pHsl.withHue((pHsl.hue + hueDeg) % 360.0).toColor(),
        secondary: sHsl.withHue((sHsl.hue + hueDeg) % 360.0).toColor(),
        hueDeg: hueDeg,
      );
  }
}

/// Exact RGB hue-rotation 4x5 color matrix that preserves alpha transparency.
ColorFilter _hueShiftFilter(double degrees) {
  final rad = degrees * math.pi / 180.0;
  final cosA = math.cos(rad);
  final sinA = math.sin(rad);
  const lumR = 0.213;
  const lumG = 0.715;
  const lumB = 0.072;
  return ColorFilter.matrix(<double>[
    lumR + cosA * (1 - lumR) + sinA * (-lumR),
    lumG + cosA * (-lumG) + sinA * (-lumG),
    lumB + cosA * (-lumB) + sinA * (1 - lumB),
    0,
    0,
    lumR + cosA * (-lumR) + sinA * 0.143,
    lumG + cosA * (1 - lumG) + sinA * 0.140,
    lumB + cosA * (-lumB) + sinA * (-0.283),
    0,
    0,
    lumR + cosA * (-lumR) + sinA * (-(1 - lumR)),
    lumG + cosA * (-lumG) + sinA * lumG,
    lumB + cosA * (1 - lumB) + sinA * lumB,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);
}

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
      OpeningVisualKind.dog => const Color(0xFFFB923C),
      OpeningVisualKind.dragon => const Color(0xFFEF4444),
      OpeningVisualKind.shrimp => const Color(0xFFFB7185),
      OpeningVisualKind.banana => const Color(0xFFFACC15),
      OpeningVisualKind.crane => const Color(0xFF38BDF8),
      OpeningVisualKind.mouse => const Color(0xFFA855F7),
      OpeningVisualKind.sailboat => const Color(0xFF38BDF8),
      OpeningVisualKind.aircraft => const Color(0xFF38BDF8),
      OpeningVisualKind.chicken => const Color(0xFFF59E0B),
      OpeningVisualKind.tank => const Color(0xFF22C55E),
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
      OpeningVisualKind.dog => const Color(0xFF22D3EE),
      OpeningVisualKind.dragon => const Color(0xFFFBBF24),
      OpeningVisualKind.shrimp => const Color(0xFF22D3EE),
      OpeningVisualKind.banana => const Color(0xFF2DD4BF),
      OpeningVisualKind.crane => const Color(0xFFE0F2FE),
      OpeningVisualKind.mouse => const Color(0xFF22D3EE),
      OpeningVisualKind.sailboat => const Color(0xFFE0F2FE),
      OpeningVisualKind.aircraft => const Color(0xFFEC4899),
      OpeningVisualKind.chicken => const Color(0xFFEF4444),
      OpeningVisualKind.tank => const Color(0xFFFACC15),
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

    final palette = openingPaletteFor(op);
    final primary = palette.primary;
    final secondary = palette.secondary;
    final hueDeg = palette.hueDeg;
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
                            child: hueDeg == 0
                                ? Image.asset(
                                    emblemAsset,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                    gaplessPlayback: true,
                                  )
                                : ColorFiltered(
                                    colorFilter: _hueShiftFilter(hueDeg),
                                    child: Image.asset(
                                      emblemAsset,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                      gaplessPlayback: true,
                                    ),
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
