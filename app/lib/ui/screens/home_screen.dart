import 'package:material_ui/material_ui.dart';

import '../../data/study_content.dart';
import '../../engine/engine.dart';
import '../../network/multiplayer_client.dart';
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

  final _serverCtrl = TextEditingController(text: 'http://127.0.0.1:8088');
  final _nameCtrl = TextEditingController(text: 'Challenger');
  late final MultiplayerClient _client = MultiplayerClient(baseUrl: _serverCtrl.text);

  @override
  void dispose() {
    _serverCtrl.dispose();
    _nameCtrl.dispose();
    _client.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildPlayVsAiTab(),
      _buildPracticeTab(),
      _buildOnlineTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Othello Reversi'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Themes & Effects',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.smart_toy), label: 'vs Rust AI'),
          NavigationDestination(icon: Icon(Icons.school), label: 'Practice'),
          NavigationDestination(icon: Icon(Icons.public), label: 'Modes & Arena'),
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

  Widget _buildPlayVsAiTab() {
    final selectedProfile = kCpuProfiles.firstWhere((p) => p.level == _selectedCpuLevel);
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
                      'Player vs Unbeatable Rust AI',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${selectedProfile.name} (Lv.${selectedProfile.level}): ${selectedProfile.subtitle}',
                      style: TextStyle(color: spec.primaryAccent),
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
                return Card(
                  color: selected ? spec.cardActiveBg : spec.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: selected
                          ? spec.primaryAccent.withValues(alpha: 0.72)
                          : (p.level == 7
                              ? spec.tertiaryAccent.withValues(alpha: 0.45)
                              : spec.primaryAccent.withValues(alpha: 0.15)),
                      width: selected ? 1.4 : 1.0,
                    ),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: p.level == 7
                          ? spec.tertiaryAccent
                          : (p.level == 6 ? spec.secondaryAccent : spec.primaryAccent),
                      foregroundColor: p.level == 7 ? Colors.white : const Color(0xFF041317),
                      child: Text('${p.level}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      p.subtitle,
                      style: const TextStyle(color: Color(0xFF8EAAB4)),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (selected)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(Icons.check_circle, color: spec.primaryAccent, size: 18),
                          ),
                        Icon(Icons.play_arrow_rounded, color: spec.primaryAccent),
                      ],
                    ),
                    onTap: () => _startCpuMatch(p.level),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Interactive Strategy Lessons',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...kInteractiveLessons.map(
          (l) => Card(
            child: ListTile(
              leading: const Icon(Icons.menu_book, color: Colors.tealAccent),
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
        const Text('Complete Endgame Problem Sets (2–12 Empties, Rust Verified)',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...kEndgameTiers.map(
          (tier) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: tier.empties > 8 ? Colors.amberAccent : Colors.tealAccent,
                foregroundColor: Colors.black,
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
              leading: const Icon(Icons.today, color: Colors.lightBlueAccent),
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
                    onSolved: (sec, mistakes) {
                      _client.submitDailyScore(_nameCtrl.text, sec + mistakes * 10, mistakes);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOnlineTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Optional Custom Arena Server',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                'Connect to the included Node.js arena server for custom rooms, tournaments, and daily speed leaderboards.',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _serverCtrl,
                decoration: const InputDecoration(
                  labelText: 'Arena Server URL',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Player Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  _client.baseUrl = _serverCtrl.text.trim();
                  try {
                    final tournaments = await _client.fetchTournaments();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Connected! ${tournaments.length} active tournament(s) found.'),
                      ),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Server offline ($e). Start node server/server.mjs')),
                    );
                  }
                },
                icon: const Icon(Icons.cloud_done_outlined),
                label: const Text('Test Arena Connection & Tournaments'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
