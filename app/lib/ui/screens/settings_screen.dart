import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';
import '../../theme/app_theme_store.dart';
import '../widgets/othello_board.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  BoardSpecialFx? _demoFx;
  int _demoFxSerial = 0;

  // Compact midgame preview state showing both disc colors, legal moves & red assist
  static final BigInt _previewBlack =
      bitAt(0) | bitAt(18) | bitAt(27) | bitAt(28) | bitAt(35) | bitAt(45);
  static final BigInt _previewWhite =
      bitAt(19) | bitAt(20) | bitAt(26) | bitAt(29) | bitAt(36) | bitAt(44) | bitAt(63);
  static final BigInt _previewLegal = bitAt(11) | bitAt(21) | bitAt(34) | bitAt(43);

  void _playDemo(BoardSpecialFx fx) {
    setState(() {
      _demoFx = fx;
      _demoFxSerial++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppThemeStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final spec = store.boardSpec;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Themes & Effects'),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Live interactive board preview
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 270),
                        child: OthelloBoardWidget(
                          black: _previewBlack,
                          white: _previewWhite,
                          legalMask: _previewLegal,
                          lastMove: 0,
                          assistMoveSq: 21,
                          interactive: false,
                          onSquareTap: (_) {},
                          demoFx: _demoFx,
                          demoFxSerial: _demoFxSerial,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _playDemo(const BoardSpecialFx(
                            kind: BoardFxKind.cornerCapture,
                            originSq: 0,
                            isBlackMover: true,
                            label: 'CORNER LOCKED!',
                          )),
                          icon: const Icon(Icons.auto_awesome, size: 16),
                          label: const Text('Preview Corner FX'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _playDemo(const BoardSpecialFx(
                            kind: BoardFxKind.fullEdge,
                            originSq: 7,
                            isBlackMover: false,
                            edge: BoardEdge.top,
                            label: 'EDGE DOMINATED!',
                          )),
                          icon: const Icon(Icons.bolt, size: 16),
                          label: const Text('Preview Edge FX'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Quick Theme Combos',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 86,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: kThemePresets.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, i) {
                          final preset = kThemePresets[i];
                          final active = store.boardTheme == preset.board &&
                              store.discTheme == preset.disc;
                          final pSpec = boardSpecFor(preset.board);
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => store.applyPreset(preset),
                            child: Container(
                              width: 170,
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: pSpec.heroGradient),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: active
                                      ? pSpec.primaryAccent
                                      : pSpec.primaryAccent.withValues(alpha: 0.25),
                                  width: active ? 1.8 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          preset.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      if (active)
                                        Icon(Icons.check_circle,
                                            size: 16, color: pSpec.primaryAccent),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    preset.tagline,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Board Themes',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...BoardThemeId.values.map((id) {
                      final bSpec = boardSpecFor(id);
                      final selected = store.boardTheme == id;
                      return Card(
                        color: selected ? bSpec.cardActiveBg : spec.cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: selected
                                ? bSpec.primaryAccent
                                : spec.primaryAccent.withValues(alpha: 0.16),
                            width: selected ? 1.6 : 1.0,
                          ),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: bSpec.frameBorder, width: 1.4),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6.5),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Expanded(child: Container(color: bSpec.cellLight)),
                                        Expanded(child: Container(color: bSpec.cellDark)),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Expanded(child: Container(color: bSpec.cellDark)),
                                        Expanded(
                                          child: Container(
                                            color: bSpec.cellLight,
                                            alignment: Alignment.center,
                                            child: Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: bSpec.tracePrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          title: Text(id.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(id.subtitle, style: const TextStyle(fontSize: 12)),
                          trailing: selected
                              ? Icon(Icons.check_circle, color: bSpec.primaryAccent)
                              : const Icon(Icons.circle_outlined, color: Colors.white30),
                          onTap: () => store.setBoardTheme(id),
                        ),
                      );
                    }),
                    const SizedBox(height: 18),
                    const Text(
                      'Disc Themes',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...DiscThemeId.values.map((id) {
                      final selected = store.discTheme == id;
                      return Card(
                        color: selected ? spec.cardActiveBg : spec.cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: selected
                                ? spec.primaryAccent
                                : spec.primaryAccent.withValues(alpha: 0.16),
                            width: selected ? 1.6 : 1.0,
                          ),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 64,
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                            decoration: BoxDecoration(
                              color: spec.cellLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: spec.cellGridBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                OmniDiscWidget(
                                  isBlack: true,
                                  size: 26,
                                  discThemeOverride: id,
                                ),
                                OmniDiscWidget(
                                  isBlack: false,
                                  size: 26,
                                  discThemeOverride: id,
                                ),
                              ],
                            ),
                          ),
                          title: Text(id.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(id.subtitle, style: const TextStyle(fontSize: 12)),
                          trailing: selected
                              ? Icon(Icons.check_circle, color: spec.primaryAccent)
                              : const Icon(Icons.circle_outlined, color: Colors.white30),
                          onTap: () => store.setDiscTheme(id),
                        ),
                      );
                    }),
                    const SizedBox(height: 14),
                    Card(
                      child: SwitchListTile(
                        title: const Text(
                          'Special Move Animations',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Corner capture shockwaves, full-edge laser sweeps & mega-flip pulses',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: store.fxEnabled,
                        onChanged: store.setFxEnabled,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
