import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';
import '../../theme/app_theme_store.dart';

enum BoardFxKind { flipGlow, cornerCapture, fullEdge, megaFlip }

enum BoardEdge { top, bottom, left, right }

class BoardSpecialFx {
  const BoardSpecialFx({
    required this.kind,
    required this.originSq,
    required this.isBlackMover,
    this.flippedMask,
    this.edge,
    this.label,
    this.flipCount = 0,
  });

  final BoardFxKind kind;
  final int originSq;
  final bool isBlackMover;
  final BigInt? flippedMask;
  final BoardEdge? edge;
  final String? label;
  final int flipCount;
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

  /// Translucent bright-neon Holo-Glass discs (board circuit peeks right through!).
  void _paintCyberpunkGlass(Canvas canvas, Offset c, double r, Rect rect) {
    final neon = isBlack ? const Color(0xFFFF2A9D) : const Color(0xFF00F5FF);
    final hotCore = isBlack ? const Color(0xFFFF9BD2) : const Color(0xFFC4FCFF);
    final glassTint = isBlack
        ? const Color(0xFF28071E).withValues(alpha: 0.56)
        : const Color(0xFF0A4352).withValues(alpha: 0.36);

    // Outer neon bloom
    canvas.drawCircle(
      c,
      r * 1.02,
      Paint()
        ..color = neon.withValues(alpha: 0.36)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.22),
    );

    // Translucent crystal body (semi-transparent so cyberpunk grid shines through!)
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

    // Blazing bright neon outer ring
    final stroke = (r * 0.13).clamp(1.6, 3.6);
    canvas.drawCircle(
      c,
      r * 0.91,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = neon,
    );
    // Razor-sharp hot filament inside the outer neon ring
    canvas.drawCircle(
      c,
      r * 0.91,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (stroke * 0.38).clamp(0.7, 1.3)
        ..color = hotCore.withValues(alpha: 0.92),
    );

    // Inner holographic reticle (distinct shapes so Black vs White read instantly!)
    if (isBlack) {
      // Magenta double-core cyber ring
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
      // Cyan segmented halo + luminous frosted core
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

    // Crisp curved glass highlight crescent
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

  /// Translucent glowing Plasma Energy Orbs (Solar-Lava vs Frost-Cyan).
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
    this.demoFxSerial = 0,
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
  final int demoFxSerial;

  @override
  State<OthelloBoardWidget> createState() => _OthelloBoardWidgetState();
}

class _OthelloBoardWidgetState extends State<OthelloBoardWidget>
    with SingleTickerProviderStateMixin {
  static final BigInt _topEdge = BigInt.parse('00000000000000FF', radix: 16);
  static final BigInt _bottomEdge = BigInt.parse('FF00000000000000', radix: 16);
  static final BigInt _leftEdge = BigInt.parse('0101010101010101', radix: 16);
  static final BigInt _rightEdge = BigInt.parse('8080808080808080', radix: 16);

  late final AnimationController _fxController;
  BoardSpecialFx? _activeFx;

  @override
  void initState() {
    super.initState();
    _fxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _activeFx = null);
        }
      });
  }

  @override
  void dispose() {
    _fxController.dispose();
    super.dispose();
  }

  void _triggerFx(BoardSpecialFx fx) {
    _activeFx = fx;
    _fxController.duration = switch (fx.kind) {
      BoardFxKind.fullEdge => const Duration(milliseconds: 1250),
      BoardFxKind.cornerCapture => const Duration(milliseconds: 1150),
      BoardFxKind.megaFlip => const Duration(milliseconds: 1050),
      BoardFxKind.flipGlow => const Duration(milliseconds: 420),
    };
    _fxController.forward(from: 0.0);
  }

  BoardEdge? _detectNewlyCompletedEdge(BigInt oldSide, BigInt newSide) {
    final edges = <(BoardEdge, BigInt)>[
      (BoardEdge.top, _topEdge),
      (BoardEdge.bottom, _bottomEdge),
      (BoardEdge.left, _leftEdge),
      (BoardEdge.right, _rightEdge),
    ];
    for (final (edge, mask) in edges) {
      if ((oldSide & mask) != mask && (newSide & mask) == mask) {
        return edge;
      }
    }
    return null;
  }

  @override
  void didUpdateWidget(covariant OthelloBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.demoFx != null && widget.demoFxSerial != oldWidget.demoFxSerial) {
      _triggerFx(widget.demoFx!);
      return;
    }

    if (!AppThemeStore.instance.fxEnabled) return;

    final oldTotal = popCount64(oldWidget.black | oldWidget.white);
    final newTotal = popCount64(widget.black | widget.white);
    final sq = widget.lastMove;
    if (sq == null || sq < 0 || sq >= 64 || newTotal != oldTotal + 1) return;

    final blackMoved = hasBit(widget.black, sq) && !hasBit(oldWidget.black, sq);
    final whiteMoved = hasBit(widget.white, sq) && !hasBit(oldWidget.white, sq);
    if (!blackMoved && !whiteMoved) return;

    final oldMe = blackMoved ? oldWidget.black : oldWidget.white;
    final newMe = blackMoved ? widget.black : widget.white;
    final oldOpp = blackMoved ? oldWidget.white : oldWidget.black;
    final flippedMask = oldOpp & newMe;
    final flipCount = popCount64(flippedMask);

    final completedEdge = _detectNewlyCompletedEdge(oldMe, newMe);
    final isCorner = sq == 0 || sq == 7 || sq == 56 || sq == 63;

    if (completedEdge != null) {
      _triggerFx(BoardSpecialFx(
        kind: BoardFxKind.fullEdge,
        originSq: sq,
        isBlackMover: blackMoved,
        flippedMask: flippedMask,
        edge: completedEdge,
        label: 'EDGE DOMINATED!',
        flipCount: flipCount,
      ));
    } else if (isCorner) {
      _triggerFx(BoardSpecialFx(
        kind: BoardFxKind.cornerCapture,
        originSq: sq,
        isBlackMover: blackMoved,
        flippedMask: flippedMask,
        label: 'CORNER LOCKED!',
        flipCount: flipCount,
      ));
    } else if (flipCount >= 6) {
      _triggerFx(BoardSpecialFx(
        kind: BoardFxKind.megaFlip,
        originSq: sq,
        isBlackMover: blackMoved,
        flippedMask: flippedMask,
        label: '+$flipCount MEGA FLIP!',
        flipCount: flipCount,
      ));
    } else if (flipCount > 0) {
      _triggerFx(BoardSpecialFx(
        kind: BoardFxKind.flipGlow,
        originSq: sq,
        isBlackMover: blackMoved,
        flippedMask: flippedMask,
        flipCount: flipCount,
      ));
    }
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
                                                  child: OmniDiscWidget(
                                                    isBlack: isBlack,
                                                    isLast: isLast,
                                                    discThemeOverride: discTheme,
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
                                  // Board theme circuit / laser / inlay overlay
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: _BoardThemeOverlayPainter(spec),
                                    ),
                                  ),
                                  // Special Event Animation Overlay (Corner, Full Edge, Mega Flip, Flip Glow)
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
              // Floating holographic badge for Corner / Edge / Mega-Flip milestones
              if (_activeFx != null && _activeFx!.label != null)
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _fxController,
                    builder: (context, _) {
                      final t = _fxController.value;
                      final opacity = t < 0.18
                          ? (t / 0.18)
                          : (t > 0.72 ? (1.0 - (t - 0.72) / 0.28).clamp(0.0, 1.0) : 1.0);
                      final scale = 0.86 + 0.16 * Curves.easeOutBack.transform(t.clamp(0.0, 0.45) / 0.45);
                      final accent = _activeFx!.kind == BoardFxKind.fullEdge
                          ? spec.secondaryAccent
                          : (_activeFx!.kind == BoardFxKind.cornerCapture
                              ? const Color(0xFFFFD166)
                              : spec.primaryAccent);
                      return Opacity(
                        opacity: opacity,
                        child: Transform.translate(
                          offset: Offset(0, -18 * t),
                          child: Transform.scale(
                            scale: scale,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                              decoration: BoxDecoration(
                                color: spec.scaffoldBg.withValues(alpha: 0.90),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: accent, width: 1.6),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.48),
                                    blurRadius: 16,
                                    spreadRadius: 1,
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
                          ),
                        ),
                      );
                    },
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

    // Central cross axis
    canvas.drawLine(Offset(mid, 0), Offset(mid, size.height), primary);
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), primary);

    if (spec.circuitStyle == 'cyberpunk') {
      // Glowing magenta/cyan laser crosshairs + neon corner brackets
      canvas.drawLine(Offset(cell * 2, 0), Offset(cell * 2, size.height), secondary);
      canvas.drawLine(Offset(cell * 6, 0), Offset(cell * 6, size.height), secondary);
      canvas.drawLine(Offset(0, cell * 2), Offset(size.width, cell * 2), secondary);
      canvas.drawLine(Offset(0, cell * 6), Offset(size.width, cell * 6), secondary);

      final bracket = Paint()
        ..color = spec.tracePrimary.withValues(alpha: 0.65)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      final bLen = cell * 0.38;
      // 4 glowing corner target brackets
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
      // Champagne gold inner frame & geometric diamond star inlays
      final boxRect = Rect.fromLTWH(cell, cell, cell * 6, cell * 6);
      canvas.drawRect(boxRect, secondary);
      for (final p in starPoints) {
        final d = 4.2;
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
      // Crystalline diagonal frost diamond connecting midpoints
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

    // Default 'neural' (Omni Cyber): parallel gold micro-bus + 45-deg circuit elbows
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

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8.0;
    final fade = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    final origin = _cellCenter(fx.originSq, cell);
    final fxColor = fx.isBlackMover ? spec.tertiaryAccent : spec.primaryAccent;

    // 1. Subtle neon ring flash on flipped squares
    if (fx.flippedMask != null && fx.flippedMask != BigInt.zero) {
      final flipFade = (1.0 - t * 1.4).clamp(0.0, 1.0);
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

    if (fx.kind == BoardFxKind.cornerCapture) {
      final burstColor = const Color(0xFFFFD166);
      final ease = Curves.easeOutCubic.transform(t);
      // Twin expanding shockwaves from the captured corner
      for (final mult in [1.0, 0.64]) {
        final radius = cell * (0.4 + 4.4 * ease * mult);
        canvas.drawCircle(
          origin,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (4.2 * fade).clamp(0.8, 4.2)
            ..color = burstColor.withValues(alpha: 0.85 * fade)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * fade),
        );
      }
      // Radiating corner energy rays
      final rayPaint = Paint()
        ..color = spec.primaryAccent.withValues(alpha: 0.78 * fade)
        ..strokeWidth = 2.2 * fade
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final angle = i * (math.pi / 6);
        final r0 = cell * (0.35 + 1.4 * ease);
        final r1 = cell * (0.85 + 2.7 * ease);
        canvas.drawLine(
          origin + Offset(math.cos(angle) * r0, math.sin(angle) * r0),
          origin + Offset(math.cos(angle) * r1, math.sin(angle) * r1),
          rayPaint,
        );
      }
    } else if (fx.kind == BoardFxKind.fullEdge && fx.edge != null) {
      final edgeColor = spec.secondaryAccent;
      final sweep = Curves.easeOutCubic.transform(t.clamp(0.0, 0.78) / 0.78);
      final (Offset p0, Offset p1) = switch (fx.edge!) {
        BoardEdge.top => (Offset(0, cell * 0.5), Offset(size.width, cell * 0.5)),
        BoardEdge.bottom => (Offset(0, size.height - cell * 0.5), Offset(size.width, size.height - cell * 0.5)),
        BoardEdge.left => (Offset(cell * 0.5, 0), Offset(cell * 0.5, size.height)),
        BoardEdge.right => (Offset(size.width - cell * 0.5, 0), Offset(size.width - cell * 0.5, size.height)),
      };
      final currentEnd = Offset.lerp(p0, p1, sweep)!;
      // Outer glowing plasma beam
      canvas.drawLine(
        p0,
        currentEnd,
        Paint()
          ..color = edgeColor.withValues(alpha: 0.75 * fade)
          ..strokeWidth = cell * 0.52 * fade
          ..strokeCap = StrokeCap.round
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10),
      );
      // Hot bright core laser line
      canvas.drawLine(
        p0,
        currentEnd,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.92 * fade)
          ..strokeWidth = 3.2 * fade
          ..strokeCap = StrokeCap.round,
      );
      // Glowing pulse rings along each square of the secured edge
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
          cell * (0.42 + 0.16 * t),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0 * fade
            ..color = spec.primaryAccent.withValues(alpha: 0.85 * fade),
        );
      }
    } else if (fx.kind == BoardFxKind.megaFlip) {
      final ease = Curves.easeOutQuart.transform(t);
      canvas.drawCircle(
        origin,
        cell * (0.5 + 3.8 * ease),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6 * fade
          ..color = spec.primaryAccent.withValues(alpha: 0.85 * fade)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        origin,
        cell * (0.3 + 2.4 * ease),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * fade
          ..color = spec.secondaryAccent.withValues(alpha: 0.8 * fade),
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
