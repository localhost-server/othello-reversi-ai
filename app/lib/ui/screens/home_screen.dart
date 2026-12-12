import 'package:material_ui/material_ui.dart';

import '../../data/study_content.dart';
import '../../engine/engine.dart';
import '../../theme/app_theme_store.dart';
import 'game_screen.dart';
import 'settings_screen.dart';
import 'study_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.engine});

  final OthelloEngine engine;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  int _selectedCpuLevel = 7; // Default: Omni
  PlayerColor _humanColor = PlayerColor.black;
  GameFormat _selectedFormat = GameFormat.standard5m;

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildPlayVsAiTab(),
      _buildPracticeTab(),
      const SettingsStudioView(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabIndex == 2 ? 'Settings' : 'Othello Reversi'),
        centerTitle: false,
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.smart_toy), label: 'vs AI'),
          NavigationDestination(icon: Icon(Icons.school), label: 'Practice'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }

  void _startCpuMatch([int? level]) {
    final targetLevel = level ?? _selectedCpuLevel;
    setState(() => _selectedCpuLevel = targetLevel);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          engine: widget.engine,
          mode: MatchMode.vsCpu,
          format: _selectedFormat,
          cpuLevel: targetLevel,
          humanColor: _humanColor,
        ),
      ),
    );
  }

  ({
    Color primary,
    Color secondary,
    IconData icon,
    bool isApex,
  }) _rankStyle(int level) {
    return switch (level) {
      1 => (
          primary: const Color(0xFF94A3B8),
          secondary: const Color(0xFF475569),
          icon: Icons.shield_outlined,
          isApex: false,
        ),
      2 => (
          primary: const Color(0xFF10B981),
          secondary: const Color(0xFF047857),
          icon: Icons.track_changes,
          isApex: false,
        ),
      3 => (
          primary: const Color(0xFF38BDF8),
          secondary: const Color(0xFF0284C7),
          icon: Icons.bolt,
          isApex: false,
        ),
      4 => (
          primary: const Color(0xFFA855F7),
          secondary: const Color(0xFF6D28D9),
          icon: Icons.workspace_premium,
          isApex: false,
        ),
      5 => (
          primary: const Color(0xFFF59E0B),
          secondary: const Color(0xFFB45309),
          icon: Icons.local_fire_department,
          isApex: false,
        ),
      6 => (
          primary: const Color(0xFFF43F5E),
          secondary: const Color(0xFFBE185D),
          icon: Icons.diamond_outlined,
          isApex: false,
        ),
      _ => (
          primary: const Color(0xFFFF5A36),
          secondary: const Color(0xFF3CEEFF),
          icon: Icons.auto_awesome,
          isApex: true,
        ),
    };
  }

  Widget _rankBadge(int level) {
    final r = _rankStyle(level);
    if (r.isApex) {
      return Container(
        width: 44,
        height: 44,
        padding: const EdgeInsets.all(2.2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const SweepGradient(
            colors: [
              Color(0xFFFF5A36),
              Color(0xFFFFD166),
              Color(0xFF3CEEFF),
              Color(0xFFFF2A9D),
              Color(0xFFFF5A36),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5A36).withValues(alpha: 0.42),
              blurRadius: 10,
            ),
            BoxShadow(
              color: const Color(0xFF3CEEFF).withValues(alpha: 0.35),
              blurRadius: 10,
            ),
          ],
        ),
        child: Container(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0xFF1A222A), Color(0xFF06090D)],
            ),
          ),
          child: const Icon(
            Icons.auto_awesome,
            color: Color(0xFFFFD88A),
            size: 21,
          ),
        ),
      );
    }

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [r.primary, r.secondary],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: level >= 5 ? 0.42 : 0.2),
          width: level >= 5 ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: r.primary.withValues(alpha: level >= 4 ? 0.38 : 0.22),
            blurRadius: level >= 5 ? 10 : 6,
          ),
        ],
      ),
      child: Icon(
        r.icon,
        color: level <= 3 ? const Color(0xFF041016) : Colors.white,
        size: 21,
      ),
    );
  }

  Widget _buildPlayVsAiTab() {
    final selectedProfile = kCpuProfiles.firstWhere((p) => p.level == _selectedCpuLevel);
    final selectedStyle = _rankStyle(selectedProfile.level);
    final spec = AppThemeStore.instance.boardSpec;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: spec.heroGradient,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: spec.primaryAccent.withValues(alpha: 0.45)),
                  boxShadow: [
                    BoxShadow(
                      color: spec.primaryAccent.withValues(alpha: 0.14),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Player vs AI',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          selectedStyle.icon,
                          size: 16,
                          color: selectedStyle.isApex
                              ? const Color(0xFFFFD88A)
                              : selectedStyle.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${selectedProfile.name} · Lv.${selectedProfile.level}',
                          style: TextStyle(
                            color: selectedStyle.isApex
                                ? const Color(0xFFFFD88A)
                                : selectedStyle.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _startCpuMatch(),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Start Match vs AI'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => GameScreen(
                                  engine: widget.engine,
                                  mode: MatchMode.passAndPlay,
                                  format: _selectedFormat,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.people_outline),
                          label: const Text('2P Local'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('Format & Opening', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SegmentedButton<GameFormat>(
                segments: GameFormat.values
                    .map((f) => ButtonSegment(value: f, label: Text(f.title)))
                    .toList(),
                selected: {_selectedFormat},
                onSelectionChanged: (s) => setState(() => _selectedFormat = s.first),
              ),
              const SizedBox(height: 14),
              const Text('Your Side', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SegmentedButton<PlayerColor>(
                segments: const [
                  ButtonSegment(value: PlayerColor.black, label: Text('Play Black (First)')),
                  ButtonSegment(value: PlayerColor.white, label: Text('Play White (Second)')),
                ],
                selected: {_humanColor},
                onSelectionChanged: (s) => setState(() => _humanColor = s.first),
              ),
              const SizedBox(height: 16),
              const Text('Tap Any AI Difficulty (1–7) to Play', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...kCpuProfiles.reversed.map((p) {
                final selected = p.level == _selectedCpuLevel;
                final r = _rankStyle(p.level);
                final accent = r.isApex ? const Color(0xFFFFD166) : r.primary;
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  decoration: BoxDecoration(
                    gradient: r.isApex
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF1B1222), Color(0xFF0A141B), Color(0xFF1E1318)],
                          )
                        : (p.level >= 5
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color.alphaBlend(r.primary.withValues(alpha: 0.12), spec.cardBg),
                                  spec.cardBg,
                                ],
                              )
                            : null),
                    color: (r.isApex || p.level >= 5)
                        ? null
                        : (selected ? spec.cardActiveBg : spec.cardBg),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: selected
                          ? accent.withValues(alpha: 0.9)
                          : accent.withValues(alpha: r.isApex ? 0.55 : (p.level >= 5 ? 0.34 : 0.18)),
                      width: selected || r.isApex ? 1.5 : 1.0,
                    ),
                    boxShadow: (selected || r.isApex)
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: r.isApex ? 0.22 : 0.14),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    borderRadius: BorderRadius.circular(15),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: _rankBadge(p.level),
                      title: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: r.isApex ? 17.5 : 16,
                          fontWeight: r.isApex ? FontWeight.w800 : FontWeight.w700,
                          letterSpacing: r.isApex ? 0.6 : 0.1,
                          color: r.isApex ? const Color(0xFFFFF5DC) : null,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selected)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(Icons.check_circle, color: accent, size: 18),
                            ),
                          Container(
                            width: 52,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.42),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              r.isApex ? 'APEX' : 'LV.${p.level}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.play_arrow_rounded, color: accent),
                        ],
                      ),
                      onTap: () => _startCpuMatch(p.level),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPracticeTab() {
    final spec = AppThemeStore.instance.boardSpec;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Interactive Strategy Lessons',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...kInteractiveLessons.map(
          (l) => Card(
            child: ListTile(
              leading: Icon(Icons.menu_book, color: spec.primaryAccent),
              title: Text(l.title),
              subtitle: Text(l.summary),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LessonRunnerScreen(engine: widget.engine, lesson: l),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Complete Endgame Problem Sets (2–12 Empties, Solver Verified)',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...kEndgameTiers.map(
          (tier) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: tier.empties > 8 ? spec.secondaryAccent : spec.primaryAccent,
                foregroundColor: const Color(0xFF041317),
                child: Text('${tier.empties}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              title: Text(tier.title),
              subtitle: const Text('Exact solver verified · Untimed practice'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TierPuzzlesScreen(
                    engine: widget.engine,
                    tier: tier,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text("Today's 3 Daily Puzzles",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...kDailyPuzzles.map(
          (p) => Card(
            child: ListTile(
              leading: Icon(Icons.today, color: spec.primaryAccent),
              title: Text(p.title),
              subtitle: const Text('Unlimited hints · Untimed challenge'),
              trailing: const Icon(Icons.play_arrow),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PuzzleRunnerScreen(
                    engine: widget.engine,
                    puzzle: p,
                    timed: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
