import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart';

enum BoardThemeId {
  omniCyber('omni_cyber', 'Omni Cyber', 'Midnight emerald & cyan/gold circuits'),
  cyberpunkNeon('cyberpunk_neon', 'Cyberpunk Neon', 'Ultraviolet grid with magenta & cyan lasers'),
  obsidianGold('obsidian_gold', 'Obsidian Gold', 'Carbon slate with brushed champagne inlays'),
  arcticHolo('arctic_holo', 'Arctic Hologram', 'Glacial sapphire with crystalline ice grid'),
  classicEmerald('classic_emerald', 'Classic Felt', 'Traditional tournament emerald board');

  const BoardThemeId(this.id, this.name, this.subtitle);
  final String id;
  final String name;
  final String subtitle;

  static BoardThemeId fromId(String? raw) => BoardThemeId.values.firstWhere(
        (e) => e.id == raw,
        orElse: () => BoardThemeId.omniCyber,
      );
}

enum DiscThemeId {
  omniStudio('omni_studio', 'Omni Photoreal', 'Icon-matched obsidian & brushed titanium'),
  cyberpunkGlass('cyberpunk_glass', 'Cyber Holo-Glass', 'Translucent crystal with bright neon rims'),
  plasmaOrbs('plasma_orbs', 'Plasma Orbs', 'Glowing translucent solar & frost energy'),
  classicGloss('classic_gloss', 'Classic Gloss', 'Polished jet-black & pearl-ivory tournament'),
  minimalPro('minimal_pro', 'Minimalist Pro', 'Ultra-clean high-contrast flat speed discs');

  const DiscThemeId(this.id, this.name, this.subtitle);
  final String id;
  final String name;
  final String subtitle;

  static DiscThemeId fromId(String? raw) => DiscThemeId.values.firstWhere(
        (e) => e.id == raw,
        orElse: () => DiscThemeId.omniStudio,
      );
}

class BoardThemeSpec {
  const BoardThemeSpec({
    required this.id,
    required this.scaffoldBg,
    required this.appBarBg,
    required this.cardBg,
    required this.cardActiveBg,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.tertiaryAccent,
    required this.frameColors,
    required this.frameBorder,
    required this.frameGlow,
    required this.boardRadialCenter,
    required this.boardRadialEdge,
    required this.cellLight,
    required this.cellDark,
    required this.cellGridBorder,
    required this.lastMoveCell,
    required this.assistCell,
    required this.coordColor,
    required this.tracePrimary,
    required this.traceSecondary,
    required this.heroGradient,
    required this.circuitStyle,
  });

  final BoardThemeId id;
  final Color scaffoldBg;
  final Color appBarBg;
  final Color cardBg;
  final Color cardActiveBg;
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color tertiaryAccent;
  final List<Color> frameColors;
  final Color frameBorder;
  final Color frameGlow;
  final Color boardRadialCenter;
  final Color boardRadialEdge;
  final Color cellLight;
  final Color cellDark;
  final Color cellGridBorder;
  final Color lastMoveCell;
  final Color assistCell;
  final Color coordColor;
  final Color tracePrimary;
  final Color traceSecondary;
  final List<Color> heroGradient;
  final String circuitStyle; // 'neural' | 'cyberpunk' | 'luxury' | 'arctic' | 'classic'
}

class ThemePreset {
  const ThemePreset({
    required this.name,
    required this.tagline,
    required this.board,
    required this.disc,
  });

  final String name;
  final String tagline;
  final BoardThemeId board;
  final DiscThemeId disc;
}

const List<ThemePreset> kThemePresets = [
  ThemePreset(
    name: 'Omni Signature',
    tagline: 'Icon-matched obsidian & titanium',
    board: BoardThemeId.omniCyber,
    disc: DiscThemeId.omniStudio,
  ),
  ThemePreset(
    name: 'Cyberpunk Overdrive',
    tagline: 'Neon laser grid + translucent glass',
    board: BoardThemeId.cyberpunkNeon,
    disc: DiscThemeId.cyberpunkGlass,
  ),
  ThemePreset(
    name: 'Arctic Plasma',
    tagline: 'Glacial hologram + glowing orbs',
    board: BoardThemeId.arcticHolo,
    disc: DiscThemeId.plasmaOrbs,
  ),
  ThemePreset(
    name: 'Obsidian Gold',
    tagline: 'Carbon luxury + photoreal discs',
    board: BoardThemeId.obsidianGold,
    disc: DiscThemeId.omniStudio,
  ),
  ThemePreset(
    name: 'Classic Tournament',
    tagline: 'Traditional felt + glossy discs',
    board: BoardThemeId.classicEmerald,
    disc: DiscThemeId.classicGloss,
  ),
];

BoardThemeSpec boardSpecFor(BoardThemeId id) {
  return switch (id) {
    BoardThemeId.omniCyber => const BoardThemeSpec(
        id: BoardThemeId.omniCyber,
        scaffoldBg: Color(0xFF071214),
        appBarBg: Color(0xFF091619),
        cardBg: Color(0xFF0E1B20),
        cardActiveBg: Color(0xFF102A33),
        primaryAccent: Color(0xFF3CEEFF),
        secondaryAccent: Color(0xFFF5B863),
        tertiaryAccent: Color(0xFFFF5A36),
        frameColors: [Color(0xFF0E252C), Color(0xFF09171C), Color(0xFF10282F)],
        frameBorder: Color(0xFF3691A4),
        frameGlow: Color(0xFF3CEEFF),
        boardRadialCenter: Color(0xFF21424A),
        boardRadialEdge: Color(0xFF12272D),
        cellLight: Color(0xFF1E3C44),
        cellDark: Color(0xFF162F36),
        cellGridBorder: Color(0xFF2D5B69),
        lastMoveCell: Color(0xFF284643),
        assistCell: Color(0xFF3A1D22),
        coordColor: Color(0xFF8EF0FF),
        tracePrimary: Color(0xFF3CEEFF),
        traceSecondary: Color(0xFFF5B863),
        heroGradient: [Color(0xFF0E2B33), Color(0xFF0A181E), Color(0xFF1A1418)],
        circuitStyle: 'neural',
      ),
    BoardThemeId.cyberpunkNeon => const BoardThemeSpec(
        id: BoardThemeId.cyberpunkNeon,
        scaffoldBg: Color(0xFF080514),
        appBarBg: Color(0xFF0D0820),
        cardBg: Color(0xFF140D2B),
        cardActiveBg: Color(0xFF231347),
        primaryAccent: Color(0xFF00F0FF),
        secondaryAccent: Color(0xFFFF2A9D),
        tertiaryAccent: Color(0xFFFFD60A),
        frameColors: [Color(0xFF1E0F40), Color(0xFF0D071E), Color(0xFF260D38)],
        frameBorder: Color(0xFFFF2A9D),
        frameGlow: Color(0xFFFF2A9D),
        boardRadialCenter: Color(0xFF24134A),
        boardRadialEdge: Color(0xFF100824),
        cellLight: Color(0xFF1E133D),
        cellDark: Color(0xFF150C2E),
        cellGridBorder: Color(0xFF5D2D99),
        lastMoveCell: Color(0xFF361A54),
        assistCell: Color(0xFF47122D),
        coordColor: Color(0xFFFF72C6),
        tracePrimary: Color(0xFF00F0FF),
        traceSecondary: Color(0xFFFF2A9D),
        heroGradient: [Color(0xFF260F47), Color(0xFF120826), Color(0xFF2E0B2D)],
        circuitStyle: 'cyberpunk',
      ),
    BoardThemeId.obsidianGold => const BoardThemeSpec(
        id: BoardThemeId.obsidianGold,
        scaffoldBg: Color(0xFF0B0A09),
        appBarBg: Color(0xFF12110F),
        cardBg: Color(0xFF181614),
        cardActiveBg: Color(0xFF2A241A),
        primaryAccent: Color(0xFFF0C36A),
        secondaryAccent: Color(0xFFE5A93B),
        tertiaryAccent: Color(0xFFFF6B47),
        frameColors: [Color(0xFF2A2419), Color(0xFF14120F), Color(0xFF241E15)],
        frameBorder: Color(0xFFD8AB52),
        frameGlow: Color(0xFFF0C36A),
        boardRadialCenter: Color(0xFF2D2924),
        boardRadialEdge: Color(0xFF191714),
        cellLight: Color(0xFF2B2723),
        cellDark: Color(0xFF211E1A),
        cellGridBorder: Color(0xFF6B5630),
        lastMoveCell: Color(0xFF3A3222),
        assistCell: Color(0xFF3D1C1B),
        coordColor: Color(0xFFF0C36A),
        tracePrimary: Color(0xFFF0C36A),
        traceSecondary: Color(0xFFFFDF9B),
        heroGradient: [Color(0xFF2C2416), Color(0xFF151310), Color(0xFF221A12)],
        circuitStyle: 'luxury',
      ),
    BoardThemeId.arcticHolo => const BoardThemeSpec(
        id: BoardThemeId.arcticHolo,
        scaffoldBg: Color(0xFF07111C),
        appBarBg: Color(0xFF0A1828),
        cardBg: Color(0xFF0F2135),
        cardActiveBg: Color(0xFF153454),
        primaryAccent: Color(0xFF7EE8FF),
        secondaryAccent: Color(0xFFA78BFA),
        tertiaryAccent: Color(0xFFFF5E7E),
        frameColors: [Color(0xFF143152), Color(0xFF0A1B2E), Color(0xFF122C4A)],
        frameBorder: Color(0xFF64D8FF),
        frameGlow: Color(0xFF7EE8FF),
        boardRadialCenter: Color(0xFF1D446B),
        boardRadialEdge: Color(0xFF0E243B),
        cellLight: Color(0xFF1B3F63),
        cellDark: Color(0xFF13304D),
        cellGridBorder: Color(0xFF3E78A8),
        lastMoveCell: Color(0xFF244F70),
        assistCell: Color(0xFF3E1C2D),
        coordColor: Color(0xFFA8F1FF),
        tracePrimary: Color(0xFF7EE8FF),
        traceSecondary: Color(0xFFC4B5FD),
        heroGradient: [Color(0xFF123659), Color(0xFF0A1B2E), Color(0xFF181C3B)],
        circuitStyle: 'arctic',
      ),
    BoardThemeId.classicEmerald => const BoardThemeSpec(
        id: BoardThemeId.classicEmerald,
        scaffoldBg: Color(0xFF091410),
        appBarBg: Color(0xFF0D1D17),
        cardBg: Color(0xFF12261E),
        cardActiveBg: Color(0xFF193C2E),
        primaryAccent: Color(0xFF34D399),
        secondaryAccent: Color(0xFFFBBF24),
        tertiaryAccent: Color(0xFFFF5A36),
        frameColors: [Color(0xFF1E3A2C), Color(0xFF0E2118), Color(0xFF193225)],
        frameBorder: Color(0xFF3B8264),
        frameGlow: Color(0xFF34D399),
        boardRadialCenter: Color(0xFF1A7D54),
        boardRadialEdge: Color(0xFF10573A),
        cellLight: Color(0xFF187751),
        cellDark: Color(0xFF136645),
        cellGridBorder: Color(0xFF0B402A),
        lastMoveCell: Color(0xFF228C60),
        assistCell: Color(0xFF355442),
        coordColor: Color(0xFFA7F3D0),
        tracePrimary: Color(0xFF6EE7B7),
        traceSecondary: Color(0xFFFDE68A),
        heroGradient: [Color(0xFF103B2D), Color(0xFF0C241E), Color(0xFF0E232E)],
        circuitStyle: 'classic',
      ),
  };
}

class AppThemeStore extends ChangeNotifier {
  AppThemeStore._();

  static final AppThemeStore instance = AppThemeStore._();
  static const MethodChannel _channel = MethodChannel('com.othellopro.othello_pro/prefs');
  static const String _storageKey = 'app_theme_prefs_v1';

  BoardThemeId _boardTheme = BoardThemeId.omniCyber;
  DiscThemeId _discTheme = DiscThemeId.omniStudio;
  bool _fxEnabled = true;
  bool _soundEnabled = true;
  bool _deepAssistEnabled = true;
  bool _loaded = false;

  BoardThemeId get boardTheme => _boardTheme;
  DiscThemeId get discTheme => _discTheme;
  bool get fxEnabled => _fxEnabled;
  bool get soundEnabled => _soundEnabled;
  bool get deepAssistEnabled => _deepAssistEnabled;
  BoardThemeSpec get boardSpec => boardSpecFor(_boardTheme);

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final saved = await _channel.invokeMethod<List<dynamic>>(
        'getStringList',
        {'key': _storageKey},
      );
      if (saved != null) {
        for (final entry in saved.whereType<String>()) {
          if (entry.startsWith('board:')) {
            _boardTheme = BoardThemeId.fromId(entry.substring(6));
          } else if (entry.startsWith('disc:')) {
            _discTheme = DiscThemeId.fromId(entry.substring(5));
          } else if (entry.startsWith('fx:')) {
            _fxEnabled = entry.substring(3) != '0';
          } else if (entry.startsWith('sfx:')) {
            _soundEnabled = entry.substring(4) != '0';
          } else if (entry.startsWith('deep_assist:')) {
            _deepAssistEnabled = entry.substring(12) != '0';
          }
        }
      }
    } catch (_) {
      // Headless/unit test fallback
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    try {
      await _channel.invokeMethod<bool>(
        'setStringList',
        {
          'key': _storageKey,
          'values': [
            'board:${_boardTheme.id}',
            'disc:${_discTheme.id}',
            'fx:${_fxEnabled ? '1' : '0'}',
            'sfx:${_soundEnabled ? '1' : '0'}',
            'deep_assist:${_deepAssistEnabled ? '1' : '0'}',
          ],
        },
      );
    } catch (_) {
      // Ignore in tests
    }
  }

  Future<void> setBoardTheme(BoardThemeId id) async {
    if (_boardTheme == id) return;
    _boardTheme = id;
    notifyListeners();
    await _persist();
  }

  Future<void> setDiscTheme(DiscThemeId id) async {
    if (_discTheme == id) return;
    _discTheme = id;
    notifyListeners();
    await _persist();
  }

  Future<void> applyPreset(ThemePreset preset) async {
    _boardTheme = preset.board;
    _discTheme = preset.disc;
    notifyListeners();
    await _persist();
  }

  Future<void> setFxEnabled(bool enabled) async {
    if (_fxEnabled == enabled) return;
    _fxEnabled = enabled;
    notifyListeners();
    await _persist();
  }

  Future<void> setSoundEnabled(bool enabled) async {
    if (_soundEnabled == enabled) return;
    _soundEnabled = enabled;
    notifyListeners();
    await _persist();
  }

  Future<void> setDeepAssistEnabled(bool enabled) async {
    if (_deepAssistEnabled == enabled) return;
    _deepAssistEnabled = enabled;
    notifyListeners();
    await _persist();
  }

  ThemeData buildThemeData() {
    final s = boardSpec;
    final scheme = ColorScheme.fromSeed(
      seedColor: s.primaryAccent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: s.primaryAccent,
      onPrimary: const Color(0xFF041014),
      secondary: s.secondaryAccent,
      tertiary: s.tertiaryAccent,
      surface: s.cardBg,
      surfaceContainerHighest: s.cardActiveBg,
    );

    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: s.scaffoldBg,
      appBarTheme: AppBarTheme(
        backgroundColor: s.appBarBg,
        foregroundColor: const Color(0xFFEFF8FB),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: s.appBarBg,
        indicatorColor: s.primaryAccent.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? s.primaryAccent : const Color(0xFF8AA4AD),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? s.primaryAccent : const Color(0xFF8AA4AD),
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: s.cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: s.primaryAccent.withValues(alpha: 0.16)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: s.primaryAccent,
          foregroundColor: const Color(0xFF041014),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFE4F6FA),
          side: BorderSide(color: s.primaryAccent.withValues(alpha: 0.38)),
        ),
      ),
    );
  }

  @visibleForTesting
  void resetForTesting() {
    _boardTheme = BoardThemeId.omniCyber;
    _discTheme = DiscThemeId.omniStudio;
    _fxEnabled = true;
    _soundEnabled = true;
    _deepAssistEnabled = true;
    _loaded = false;
    notifyListeners();
  }
}
