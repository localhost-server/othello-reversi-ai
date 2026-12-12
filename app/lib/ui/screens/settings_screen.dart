import 'package:flutter/services.dart' show Clipboard, ClipboardData, MethodChannel;
import 'package:material_ui/material_ui.dart';

import '../../engine/othello_types.dart';
import '../../theme/app_theme_store.dart';
import '../widgets/othello_board.dart';

/// Standalone route wrapper opened from in-game AppBar.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: const SettingsStudioView(),
    );
  }
}

/// Reusable Settings & Theme Studio body embedded both in the Home bottom-bar
/// Settings tab and inside [SettingsScreen].
class SettingsStudioView extends StatefulWidget {
  const SettingsStudioView({super.key});

  @override
  State<SettingsStudioView> createState() => _SettingsStudioViewState();
}

class _SettingsStudioViewState extends State<SettingsStudioView> {
  BoardSpecialFx? _demoFx;
  List<BoardSpecialFx>? _demoFxSequence;
  int _demoFxSerial = 0;

  static final BigInt _previewBlack =
      bitAt(0) | bitAt(18) | bitAt(27) | bitAt(28) | bitAt(35) | bitAt(45);
  static final BigInt _previewWhite =
      bitAt(19) | bitAt(20) | bitAt(26) | bitAt(29) | bitAt(36) | bitAt(44) | bitAt(63);
  static final BigInt _previewLegal = bitAt(11) | bitAt(21) | bitAt(34) | bitAt(43);

  static const MethodChannel _prefsChannel =
      MethodChannel('com.othellopro.othello_pro/prefs');

  static const String _kofiUrl = 'https://ko-fi.com/kaliansh';
  static const String _btcAddr = '12ED71no1Xxs7k6DXEpXTexakyisvhtGXf';
  static const String _ethAddr = '0x9d7fa4d4b1daad6464d64851fa021f49f6e54836';
  static const String _devGithub = 'https://github.com/localhost-server';
  static const String _repoUrl = 'https://github.com/localhost-server/othello-reversi-ai';
  static const String _blogsUrl = 'https://localhost-server.github.io/blogs/posts/othello-reversi-ai/';

  Future<void> _openExternalUrl(String url) async {
    try {
      await _prefsChannel.invokeMethod<bool>('openUrl', {'url': url});
    } catch (_) {
      await _copyText(url, 'Link copied to clipboard');
    }
  }

  Future<void> _copyText(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _playDemo(BoardSpecialFx fx) {
    setState(() {
      _demoFx = fx;
      _demoFxSequence = null;
      _demoFxSerial++;
    });
  }

  void _playDemoCombo(List<BoardSpecialFx> seq) {
    setState(() {
      _demoFx = null;
      _demoFxSequence = seq;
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
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                        demoFxSequence: _demoFxSequence,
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
                          durationMs: 1150,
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
                          durationMs: 1250,
                        )),
                        icon: const Icon(Icons.bolt, size: 16),
                        label: const Text('Preview Edge FX'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemo(const BoardSpecialFx(
                          kind: BoardFxKind.powerLine,
                          originSq: 27,
                          isBlackMover: true,
                          lineIsRow: true,
                          lineIndex: 3,
                          label: 'BOARD SPLIT!',
                          durationMs: 1250,
                        )),
                        icon: const Icon(Icons.horizontal_rule, size: 16),
                        label: const Text('Board Split'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemo(const BoardSpecialFx(
                          kind: BoardFxKind.hyperBeam,
                          originSq: 28,
                          isBlackMover: true,
                          crossRow: 3,
                          crossCol: 4,
                          label: 'HYPER BEAM!',
                          durationMs: 1450,
                        )),
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: const Text('Hyper Beam'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemo(BoardSpecialFx(
                          kind: BoardFxKind.crossfire,
                          originSq: 27,
                          isBlackMover: true,
                          flippedMask: bitAt(18) | bitAt(19) | bitAt(20) | bitAt(28) | bitAt(36),
                          label: 'CROSSFIRE!',
                          flipCount: 5,
                          durationMs: 1100,
                        )),
                        icon: const Icon(Icons.crisis_alert, size: 16),
                        label: const Text('Crossfire'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemo(const BoardSpecialFx(
                          kind: BoardFxKind.diagonalSlash,
                          originSq: 0,
                          isBlackMover: false,
                          isMainDiag: true,
                          label: 'DIAGONAL SLASH!',
                          durationMs: 1250,
                        )),
                        icon: const Icon(Icons.linear_scale, size: 16),
                        label: const Text('Diagonal'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemo(const BoardSpecialFx(
                          kind: BoardFxKind.fourCornerCrown,
                          originSq: 63,
                          isBlackMover: true,
                          label: '4-CORNER CROWN!',
                          durationMs: 1450,
                        )),
                        icon: const Icon(Icons.workspace_premium_outlined, size: 16),
                        label: const Text('4-Corner Crown'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemoCombo([
                          const BoardSpecialFx(
                            kind: BoardFxKind.cornerCapture,
                            originSq: 0,
                            isBlackMover: true,
                            label: 'CORNER LOCKED!',
                            durationMs: 1150,
                          ),
                          const BoardSpecialFx(
                            kind: BoardFxKind.fullEdge,
                            originSq: 0,
                            isBlackMover: true,
                            edge: BoardEdge.top,
                            label: 'EDGE DOMINATED!',
                            durationMs: 1250,
                          ),
                        ]),
                        icon: const Icon(Icons.layers_outlined, size: 16),
                        label: const Text('Combo ×2'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _playDemo(const BoardSpecialFx(
                          kind: BoardFxKind.victoryBurst,
                          originSq: 28,
                          isBlackMover: true,
                          label: 'VICTORY!',
                          durationMs: 1450,
                        )),
                        icon: const Icon(Icons.emoji_events_outlined, size: 16),
                        label: const Text('Victory'),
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
                        final active =
                            store.boardTheme == preset.board && store.discTheme == preset.disc;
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
                  const SizedBox(height: 16),
                  const Text(
                    'AI & Effects',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: SwitchListTile(
                      title: const Text(
                        'Full-Strength Omni Assistant (6-Core SMP)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Instant preview + deep 1.8s / Depth 14+ refinement so Assistant matches Omni',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: store.deepAssistEnabled,
                      onChanged: store.setDeepAssistEnabled,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: SwitchListTile(
                      title: const Text(
                        'Special Move Animations',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        '3D flips, corner shockwaves, full-edge lasers, crossfire & clock-freeze hold',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: store.fxEnabled,
                      onChanged: store.setFxEnabled,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: SwitchListTile(
                      title: const Text(
                        'Sci-Fi Sound Effects',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Tactile disc drops, flip chimes & milestone synth audio',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: store.soundEnabled,
                      onChanged: store.setSoundEnabled,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Support Development',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Othello Reversi AI is 100% free, open-source, offline, and ad-free. If you enjoy playing or training with Omni, you can support ongoing development:',
                            style: TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.4),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _openExternalUrl(_kofiUrl),
                            icon: const Icon(Icons.favorite, size: 18),
                            label: const Text('Support on Ko-fi (ko-fi.com/kaliansh)'),
                          ),
                          const SizedBox(height: 10),
                          _copyableWalletTile(
                            label: 'Bitcoin (BTC)',
                            address: _btcAddr,
                            accent: spec.secondaryAccent,
                          ),
                          const SizedBox(height: 8),
                          _copyableWalletTile(
                            label: 'Ethereum / ERC20 (ETH · USDT · USDC)',
                            address: _ethAddr,
                            accent: spec.primaryAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'About the Developer',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: spec.primaryAccent.withValues(alpha: 0.18),
                            foregroundColor: spec.primaryAccent,
                            child: const Icon(Icons.code),
                          ),
                          title: const Text(
                            'Built by @localhost-server',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text(
                            'Othello Reversi AI v1.0.0 · GNU GPLv3 · Omni Neural Engine',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.open_in_new, size: 18),
                          onTap: () => _openExternalUrl(_devGithub),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.source_outlined, color: spec.primaryAccent, size: 20),
                          title: const Text('Othello Reversi AI Source Code'),
                          subtitle: const Text('github.com/localhost-server/othello-reversi-ai',
                              style: TextStyle(fontSize: 11.5)),
                          trailing: const Icon(Icons.open_in_new, size: 16),
                          onTap: () => _openExternalUrl(_repoUrl),
                        ),
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.article_outlined, color: spec.secondaryAccent, size: 20),
                          title: const Text('Engineering Story & Benchmarks Blog'),
                          subtitle: const Text('localhost-server.github.io/blogs/posts/othello-reversi-ai/',
                              style: TextStyle(fontSize: 11.5)),
                          trailing: const Icon(Icons.open_in_new, size: 16),
                          onTap: () => _openExternalUrl(_blogsUrl),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _copyableWalletTile({
    required String label,
    required String address,
    required Color accent,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _copyText(address, '$label address copied'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    address,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: Colors.white70,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.copy, size: 16, color: accent),
          ],
        ),
      ),
    );
  }
}
