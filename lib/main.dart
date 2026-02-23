import 'package:flutter/material.dart';
import 'package:mcapibridge/mcapibridge.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/connect_page.dart';
import 'pages/world_page.dart';
import 'pages/players_page.dart';
import 'pages/chat_page.dart';
import 'pages/media_page.dart';
import 'theme/app_theme_tokens.dart';

Map<int, String> _playerNames = {};

void main() {
  runApp(const MCAPIBridgeApp());
}

class MCAPIBridgeApp extends StatelessWidget {
  const MCAPIBridgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4C6EF5),
      brightness: Brightness.dark,
    );
    final glassOutline = Colors.white.withValues(alpha: 0.18);
    final glassFill = Colors.white.withValues(alpha: 0.08);

    return MaterialApp(
      title: 'MCAPIBridge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        extensions: [AppThemeTokens.fallback(scheme)],
        scaffoldBackgroundColor: Colors.transparent,
        cardTheme: CardThemeData(
          color: Colors.white.withValues(alpha: 0.08),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: glassOutline),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: glassFill,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: glassOutline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: glassOutline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: scheme.primary),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: glassOutline),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: glassFill,
          selectedColor: Colors.white.withValues(alpha: 0.16),
          side: BorderSide(color: glassOutline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          labelStyle: const TextStyle(color: Colors.white),
          secondaryLabelStyle: const TextStyle(color: Colors.white),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
        dividerTheme: DividerThemeData(
          color: Colors.white.withValues(alpha: 0.2),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.black.withValues(alpha: 0.78),
        ),
        useMaterial3: true,
      ),
      home: const MainPage(),
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with WidgetsBindingObserver {
  static const _gradientStartKey = 'ui_gradient_start';
  static const _gradientEndKey = 'ui_gradient_end';

  int _selectedIndex = 0;
  Minecraft? _mc;
  String _serverAddress = '';

  List<String> _history = [];

  final List<BlockHit> _blockHits = [];
  final List<ChatPost> _chatPosts = [];
  Timer? _pollTimer;
  bool _pollInFlight = false;
  int _playerPollTick = 0;
  bool _appInForeground = true;
  bool _reconnecting = false;
  Color _gradientStart = const Color(0xFF0D1F17);
  Color _gradientEnd = const Color(0xFF1C3F2A);

  bool get _isConnected => _mc?.connected ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadHistory();
    _loadGradientColors();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _mc?.disconnect();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appInForeground = true;
      if (_isConnected) {
        _startPolling();
      } else {
        _tryReconnectOnResume();
      }
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _appInForeground = false;
      _pollTimer?.cancel();
    }
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history = prefs.getStringList('connection_history') ?? [];
    });
  }

  Future<void> _loadGradientColors() async {
    final prefs = await SharedPreferences.getInstance();
    final start = prefs.getInt(_gradientStartKey);
    final end = prefs.getInt(_gradientEndKey);
    if (!mounted) return;
    setState(() {
      if (start != null) _gradientStart = Color(start);
      if (end != null) _gradientEnd = Color(end);
    });
  }

  Future<void> _saveGradientColors() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_gradientStartKey, _gradientStart.toARGB32());
    await prefs.setInt(_gradientEndKey, _gradientEnd.toARGB32());
  }

  String _toHex(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Color? _parseHexColor(String raw) {
    final normalized = raw.trim().replaceAll('#', '');
    if (normalized.length != 6 && normalized.length != 8) return null;
    final value = int.tryParse(normalized, radix: 16);
    if (value == null) return null;
    return normalized.length == 6 ? Color(0xFF000000 | value) : Color(value);
  }

  Color _accentColorFromGradient() {
    final mixed = Color.lerp(_gradientStart, _gradientEnd, 0.5) ?? _gradientEnd;
    final hsl = HSLColor.fromColor(mixed);
    return hsl
        .withSaturation((hsl.saturation + 0.15).clamp(0.35, 0.85))
        .withLightness((hsl.lightness - 0.08).clamp(0.2, 0.42))
        .toColor();
  }

  Color _onColor(Color color) {
    return adaptiveOnColor(color);
  }

  ThemeData _buildPageTheme(BuildContext context) {
    final base = Theme.of(context);
    final accent = _accentColorFromGradient();
    final onAccent = _onColor(accent);
    final glassOutline = Colors.white.withValues(alpha: 0.22);
    final otherExtensions = base.extensions.values
        .where((ext) => ext is! AppThemeTokens)
        .toList();

    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        secondary: accent,
        tertiary: accent,
        onPrimary: onAccent,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      primaryTextTheme: base.primaryTextTheme.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      iconTheme: const IconThemeData(color: Colors.white),
      appBarTheme: base.appBarTheme.copyWith(
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return accent.withValues(alpha: 0.45);
            }
            return accent;
          }),
          foregroundColor: WidgetStatePropertyAll(onAccent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Colors.white),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: accent.withValues(alpha: 0.35),
          side: BorderSide(color: glassOutline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: glassOutline),
        backgroundColor: accent.withValues(alpha: 0.4),
        selectedColor: accent.withValues(alpha: 0.52),
        labelStyle: const TextStyle(color: Colors.white),
        secondaryLabelStyle: const TextStyle(color: Colors.white),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        labelStyle: const TextStyle(color: Colors.white),
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
        prefixIconColor: Colors.white,
        suffixIconColor: Colors.white,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent),
        ),
      ),
      dropdownMenuTheme: const DropdownMenuThemeData(
        textStyle: TextStyle(color: Colors.white),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        textStyle: TextStyle(color: Colors.white),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
      ),
      navigationBarTheme: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            );
          }
          return const TextStyle(color: Colors.white70);
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: Colors.white);
          }
          return const IconThemeData(color: Colors.white70);
        }),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: accent,
        thumbColor: accent,
        overlayColor: accent.withValues(alpha: 0.2),
        valueIndicatorColor: accent,
      ),
      progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
        color: accent,
      ),
      snackBarTheme: base.snackBarTheme.copyWith(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.black.withValues(alpha: 0.78),
      ),
      extensions: [
        ...otherExtensions,
        AppThemeTokens(
          gradientStart: _gradientStart,
          gradientEnd: _gradientEnd,
          accent: accent,
          onAccent: onAccent,
        ),
      ],
    );
  }

  Future<void> _showGradientDialog() async {
    final startCtrl = TextEditingController(text: _toHex(_gradientStart));
    final endCtrl = TextEditingController(text: _toHex(_gradientEnd));
    var draftStart = _gradientStart;
    var draftEnd = _gradientEnd;
    final accent = _accentColorFromGradient();
    final onAccent = _onColor(accent);

    final presets = <({Color start, Color end, String name})>[
      (
        start: const Color(0xFF1E3C72),
        end: const Color(0xFF2A5298),
        name: 'Deep Blue',
      ),
      (
        start: const Color(0xFF8E2DE2),
        end: const Color(0xFF4A00E0),
        name: 'Violet',
      ),
      (
        start: const Color(0xFFFF6B6B),
        end: const Color(0xFFFFA94D),
        name: 'Sunset',
      ),
      (
        start: const Color(0xFF0B8793),
        end: const Color(0xFF360033),
        name: 'Cyber',
      ),
      (
        start: const Color(0xFF0D1F17),
        end: const Color(0xFF1C3F2A),
        name: 'Forest',
      ),
      (
        start: const Color(0xFF111111),
        end: const Color(0xFF39FF14),
        name: 'Mono Neon',
      ),
      (
        start: const Color(0xFF004E92),
        end: const Color(0xFFFF6A00),
        name: 'Fire Ice',
      ),
      (
        start: const Color(0xFF2D1B69),
        end: const Color(0xFFFF4D9D),
        name: 'Electric Pink',
      ),
      (
        start: const Color(0xFF003566),
        end: const Color(0xFF00D4A6),
        name: 'Ocean Mint',
      ),
      (
        start: const Color(0xFF4B0000),
        end: const Color(0xFFFFB703),
        name: 'Ember',
      ),
      (
        start: const Color(0xFF001219),
        end: const Color(0xFF94D2BD),
        name: 'Arctic',
      ),
      (
        start: const Color(0xFF3A0CA3),
        end: const Color(0xFFFFBE0B),
        name: 'Solar',
      ),
    ];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void applyDraftFromInput() {
              final parsedStart = _parseHexColor(startCtrl.text);
              final parsedEnd = _parseHexColor(endCtrl.text);
              if (parsedStart != null && parsedEnd != null) {
                setDialogState(() {
                  draftStart = parsedStart;
                  draftEnd = parsedEnd;
                });
              }
            }

            final dialogBg = Color.alphaBlend(
              Colors.black.withValues(alpha: 0.22),
              draftEnd,
            );
            final dialogOn = _onColor(dialogBg);

            return AlertDialog(
              backgroundColor: dialogBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
              ),
              title: Text('Gradient Theme', style: TextStyle(color: dialogOn)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 72,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: LinearGradient(
                          colors: [draftStart, draftEnd],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: startCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Start Color (HEX)',
                        hintText: '#0D1F17',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => applyDraftFromInput(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: endCtrl,
                      decoration: const InputDecoration(
                        labelText: 'End Color (HEX)',
                        hintText: '#1C3F2A',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => applyDraftFromInput(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Presets',
                      style: TextStyle(
                        color: dialogOn,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: presets.map((preset) {
                        return ActionChip(
                          avatar: CircleAvatar(
                            radius: 8,
                            backgroundColor: preset.start,
                          ),
                          label: Text(
                            preset.name,
                            style: TextStyle(color: dialogOn),
                          ),
                          onPressed: () {
                            setDialogState(() {
                              draftStart = preset.start;
                              draftEnd = preset.end;
                              startCtrl.text = _toHex(preset.start);
                              endCtrl.text = _toHex(preset.end);
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('Cancel', style: TextStyle(color: dialogOn)),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: onAccent,
                  ),
                  onPressed: () {
                    final parsedStart = _parseHexColor(startCtrl.text);
                    final parsedEnd = _parseHexColor(endCtrl.text);
                    if (parsedStart == null || parsedEnd == null) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Invalid HEX. Use #RRGGBB or #AARRGGBB',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }
                    setState(() {
                      _gradientStart = parsedStart;
                      _gradientEnd = parsedEnd;
                    });
                    _saveGradientColors();
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _saveHistory(String address) async {
    final prefs = await SharedPreferences.getInstance();
    _history.remove(address);
    _history.insert(0, address);
    if (_history.length > 10) _history = _history.sublist(0, 10);
    await prefs.setStringList('connection_history', _history);
    setState(() {});
  }

  Future<void> connect(String host, int port) async {
    _mc = await Minecraft.connect(host: host, port: port);
    _serverAddress = '$host:$port';
    await _saveHistory(_serverAddress);
    _startPolling();
    setState(() {});
  }

  Future<void> disconnect() async {
    _pollTimer?.cancel();
    await _mc?.disconnect();
    setState(() {
      _mc = null;
      _serverAddress = '';
      _blockHits.clear();
      _chatPosts.clear();
    });
  }

  Future<void> _tryReconnectOnResume() async {
    if (_reconnecting || _isConnected || _serverAddress.isEmpty) return;

    final sep = _serverAddress.lastIndexOf(':');
    if (sep <= 0 || sep == _serverAddress.length - 1) return;
    final host = _serverAddress.substring(0, sep);
    final port = int.tryParse(_serverAddress.substring(sep + 1));
    if (port == null) return;

    _reconnecting = true;
    try {
      _mc = await Minecraft.connect(host: host, port: port);
      if (!mounted) return;
      _startPolling();
      setState(() {});
    } catch (_) {
    } finally {
      _reconnecting = false;
    }
  }

  void _startPolling() {
    if (!_appInForeground) return;
    _pollTimer?.cancel();
    _pollInFlight = false;
    _playerPollTick = 0;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 300), (_) async {
      final mc = _mc;
      if (mc == null || !mc.connected || _pollInFlight) return;
      _pollInFlight = true;
      try {
        final hits = await mc.pollBlockHits();
        final chats = await mc.pollChatPosts();

        Map<int, String>? newNames;
        _playerPollTick = (_playerPollTick + 1) % 4;
        if (_playerPollTick == 0) {
          final players = await mc.getOnlinePlayers();
          final names = <int, String>{};
          for (final p in players) {
            names[p['id'] as int] = p['name'] as String;
          }
          newNames = names;
        }

        if (!mounted) return;
        final playersChanged = newNames != null && newNames != _playerNames;
        if (hits.isNotEmpty || chats.isNotEmpty || playersChanged) {
          setState(() {
            _blockHits.addAll(hits);
            _chatPosts.addAll(chats);
            if (newNames != null) {
              _playerNames = newNames;
            }
            if (_blockHits.length > 100) {
              _blockHits.removeRange(0, _blockHits.length - 100);
            }
            if (_chatPosts.length > 100) {
              _chatPosts.removeRange(0, _chatPosts.length - 100);
            }
          });
        }
      } catch (_) {
      } finally {
        _pollInFlight = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentColorFromGradient();
    final pageTheme = _buildPageTheme(context);
    final overlayColor = accent.withValues(alpha: 0.24);
    final navBg = Color.alphaBlend(
      Colors.black.withValues(alpha: 0.36),
      _gradientEnd,
    );

    return Theme(
      data: pageTheme,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [_gradientStart, _gradientEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            elevation: 0,
            backgroundColor: Colors.black.withValues(alpha: 0.16),
            surfaceTintColor: Colors.transparent,
            titleSpacing: 8,
            title: Row(
              children: [
                Icon(
                  Icons.sports_esports,
                  color: _isConnected ? accent : Colors.white70,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'MCAPIBridge',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (_isConnected) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _serverAddress,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 12,
                                color: _onColor(accent.withValues(alpha: 0.9)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            // 连接状态指示点
            actions: [
              IconButton(
                tooltip: 'Theme Colors',
                onPressed: _showGradientDialog,
                icon: const Icon(Icons.palette_outlined),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Icon(
                  Icons.circle,
                  size: 12,
                  color: _isConnected ? accent : Colors.white70,
                ),
              ),
            ],
          ),
          body: _buildPageStack(),
          bottomNavigationBar: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: navBg,
              indicatorColor: overlayColor,
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.link_outlined),
                  selectedIcon: Icon(Icons.link),
                  label: 'Connect',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.public_outlined),
                  selectedIcon: Icon(Icons.public),
                  label: 'World',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.people_outline),
                  selectedIcon: Icon(Icons.people),
                  label: 'Players',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _chatPosts.isNotEmpty,
                    label: Text('${_chatPosts.length}'),
                    child: const Icon(Icons.chat_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: _chatPosts.isNotEmpty,
                    label: Text('${_chatPosts.length}'),
                    child: const Icon(Icons.chat),
                  ),
                  label: 'Chat',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.perm_media_outlined),
                  selectedIcon: Icon(Icons.perm_media),
                  label: 'Media',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageStack() {
    return IndexedStack(
      index: _selectedIndex,
      children: [
        ConnectPage(
          mc: _mc,
          serverAddress: _serverAddress,
          history: _history,
          onConnect: connect,
          onDisconnect: disconnect,
        ),
        WorldPage(mc: _mc),
        PlayersPage(mc: _mc),
        ChatPage(
          mc: _mc,
          blockHits: _blockHits,
          chatPosts: _chatPosts,
          playerNames: _playerNames,
          onClearHits: () => setState(() => _blockHits.clear()),
          onClearChats: () => setState(() => _chatPosts.clear()),
        ),
        MediaPage(mc: _mc),
      ],
    );
  }
}
