import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mcapibridge/mcapibridge.dart';
import '../theme/app_theme_tokens.dart';

class PlayerDetailPage extends StatefulWidget {
  final Minecraft mc;
  final String playerName;

  const PlayerDetailPage({
    super.key,
    required this.mc,
    required this.playerName,
  });

  @override
  State<PlayerDetailPage> createState() => _PlayerDetailPageState();
}

class _PlayerDetailPageState extends State<PlayerDetailPage> {
  Map<String, dynamic>? _details;
  PlayerPos? _pos;
  String _blockBelow = '';
  bool _loading = true;
  bool _refreshInFlight = false;
  Timer? _autoRefreshTimer;

  final _healthController = TextEditingController();
  final _foodController = TextEditingController();
  final _commandController = TextEditingController();
  final _giveItemController = TextEditingController(text: 'diamond');
  final _giveCountController = TextEditingController(text: '64');
  final _blockIdController = TextEditingController(text: 'diamond_block');

  // 鏁堟灉
  final _effectController = TextEditingController(text: 'speed');
  final _durationController = TextEditingController(text: '60');
  final _amplifierController = TextEditingController(text: '1');

  Color _onColor(Color color) {
    final brightness = ThemeData.estimateBrightnessForColor(color);
    return brightness == Brightness.dark ? Colors.white : Colors.black;
  }

  AppThemeTokens _tokens(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppThemeTokens>() ??
        AppThemeTokens.fallback(theme.colorScheme);
  }

  @override
  void initState() {
    super.initState();
    _refresh();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _healthController.dispose();
    _foodController.dispose();
    _commandController.dispose();
    _giveItemController.dispose();
    _giveCountController.dispose();
    _blockIdController.dispose();
    _effectController.dispose();
    _durationController.dispose();
    _amplifierController.dispose();
    super.dispose();
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      _refresh(silent: true);
    });
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_refreshInFlight) return;
    _refreshInFlight = true;
    if (!silent && mounted) {
      setState(() => _loading = true);
    }

    try {
      final details = await widget.mc.getPlayerDetails(widget.playerName);
      final pos = await widget.mc.getPlayerPos(widget.playerName);

      String blockBelow = '';
      if (pos.y > 0) {
        blockBelow = await widget.mc.getBlock(
          pos.x.toInt(),
          pos.y.toInt() - 1,
          pos.z.toInt(),
          widget.playerName,
        );
      }

      if (!mounted) return;
      setState(() {
        _details = details;
        _pos = pos;
        _blockBelow = blockBelow;

        if (details != null) {
          _healthController.text = (details['health'] as double)
              .toStringAsFixed(0);
          _foodController.text = '${details['food']}';
        }
      });
    } catch (e) {
      if (!silent && mounted) {
        _showSnackBar('Error: $e', isError: true);
      }
    } finally {
      _refreshInFlight = false;
      if (!silent && mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    final accent = Theme.of(context).colorScheme.primary;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : accent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = _tokens(context);
    final accent = tokens.accent;
    final onAccent = tokens.onAccent;
    final softBg = accent.withValues(alpha: 0.45);
    final onSoftBg = _onColor(softBg);
    final bgStart = tokens.gradientStart;
    final bgEnd = tokens.gradientEnd;
    final pageTheme = theme.copyWith(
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
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: softBg,
          foregroundColor: onSoftBg,
          side: BorderSide(color: accent.withValues(alpha: 0.6)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: theme.chipTheme.copyWith(
        backgroundColor: softBg,
        selectedColor: accent.withValues(alpha: 0.6),
        side: BorderSide(color: accent.withValues(alpha: 0.6)),
        labelStyle: TextStyle(color: onSoftBg),
        secondaryLabelStyle: TextStyle(color: onSoftBg),
      ),
    );

    return Theme(
      data: pageTheme,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [bgStart, bgEnd],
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
            title: Text(widget.playerName),
            actions: [
              IconButton(
                onPressed: _loading ? null : _refresh,
                icon: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoCard(),
                const SizedBox(height: 16),
                _buildPositionCard(),
                const SizedBox(height: 16),
                _buildStatusCard(),
                const SizedBox(height: 16),
                _buildGameModeCard(),
                const SizedBox(height: 16),
                _buildEffectCard(),
                const SizedBox(height: 16),
                _buildInventoryCard(),
                const SizedBox(height: 16),
                _buildBlockCard(),
                const SizedBox(height: 16),
                _buildQuickActionsCard(),
                const SizedBox(height: 16),
                _buildCommandCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    final accent = Theme.of(context).colorScheme.primary;
    final avatarBg = accent.withValues(alpha: 0.26);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: avatarBg,
              child: Text(
                widget.playerName[0].toUpperCase(),
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: _onColor(avatarBg),
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.playerName,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_details != null) ...[
                    _infoRow('ID', '${_details!['id']}'),
                    _infoRow('Mode', '${_details!['mode']}'),
                    _infoRow(
                      'Held Item',
                      '${_details!['held_item']} x${_details!['held_count']}',
                    ),
                  ] else
                    const Text(
                      'Loading...',
                      style: TextStyle(color: Colors.white70),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Position',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (_pos != null) ...[
              Row(
                children: [
                  _posChip('X', _pos!.x.toStringAsFixed(1)),
                  const SizedBox(width: 8),
                  _posChip('Y', _pos!.y.toStringAsFixed(1)),
                  const SizedBox(width: 8),
                  _posChip('Z', _pos!.z.toStringAsFixed(1)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _posChip('Yaw', _pos!.yaw.toStringAsFixed(1)),
                  const SizedBox(width: 8),
                  _posChip('Pitch', _pos!.pitch.toStringAsFixed(1)),
                ],
              ),
              if (_blockBelow.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.square, size: 16, color: Colors.white70),
                    const SizedBox(width: 8),
                    Text(
                      'Standing on: $_blockBelow',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ] else
              const Text('Loading...', style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            if (_details != null) ...[
              _buildStatBar(
                'Health',
                (_details!['health'] as double?) ?? 0,
                (_details!['max_health'] as double?) ?? 20,
                Colors.red,
                Icons.favorite,
              ),
              const SizedBox(height: 12),
              _buildStatBar(
                'Food',
                ((_details!['food'] as int?) ?? 0).toDouble(),
                20,
                Colors.orange,
                Icons.restaurant,
              ),
            ],
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _healthController,
                    decoration: const InputDecoration(
                      labelText: 'Health',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final hp = double.tryParse(_healthController.text) ?? 20;
                    widget.mc.setHealth(widget.playerName, hp);
                    _showSnackBar('Health set to $hp');
                    _refresh();
                  },
                  child: const Text('Set'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _foodController,
                    decoration: const InputDecoration(
                      labelText: 'Food',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final food = int.tryParse(_foodController.text) ?? 20;
                    widget.mc.setFood(widget.playerName, food);
                    _showSnackBar('Food set to $food');
                    _refresh();
                  },
                  child: const Text('Set'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameModeCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Game Mode',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _modeChip(
                  'Survival',
                  'gamemode survival ${widget.playerName}',
                  Icons.favorite,
                ),
                _modeChip(
                  'Creative',
                  'gamemode creative ${widget.playerName}',
                  Icons.auto_awesome,
                ),
                _modeChip(
                  'Adventure',
                  'gamemode adventure ${widget.playerName}',
                  Icons.explore,
                ),
                _modeChip(
                  'Spectator',
                  'gamemode spectator ${widget.playerName}',
                  Icons.visibility,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEffectCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Potion Effects',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // 蹇嵎鏁堟灉
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _effectChip('Speed', 'speed', Icons.speed),
                _effectChip('Strength', 'strength', Icons.fitness_center),
                _effectChip('Jump', 'jump_boost', Icons.arrow_upward),
                _effectChip('Regen', 'regeneration', Icons.healing),
                _effectChip('Night Vision', 'night_vision', Icons.visibility),
                _effectChip(
                  'Invisibility',
                  'invisibility',
                  Icons.visibility_off,
                ),
                _effectChip('Water Breath', 'water_breathing', Icons.water),
                _effectChip(
                  'Fire Resist',
                  'fire_resistance',
                  Icons.local_fire_department,
                ),
                _effectChip('Slow Fall', 'slow_falling', Icons.download),
              ],
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _effectController,
                    decoration: const InputDecoration(
                      labelText: 'Effect ID',
                      hintText: 'speed',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _durationController,
                    decoration: const InputDecoration(
                      labelText: 'Duration(s)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _amplifierController,
                    decoration: const InputDecoration(
                      labelText: 'Level',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                widget.mc.giveEffect(
                  widget.playerName,
                  _effectController.text.trim(),
                  durationSec: int.tryParse(_durationController.text) ?? 60,
                  amplifier: int.tryParse(_amplifierController.text) ?? 1,
                );
                _showSnackBar('Effect applied!');
              },
              icon: const Icon(Icons.auto_fix_high),
              label: const Text('Apply Effect'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                widget.mc.runCommand('effect clear ${widget.playerName}');
                _showSnackBar('Effects cleared!');
              },
              icon: const Icon(Icons.clear_all),
              label: const Text('Clear All Effects'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInventoryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Inventory',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // 缁欎簣鐗╁搧
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _giveItemController,
                    decoration: const InputDecoration(
                      labelText: 'Item ID',
                      hintText: 'diamond',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _giveCountController,
                    decoration: const InputDecoration(
                      labelText: 'Count',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    widget.mc.give(
                      widget.playerName,
                      _giveItemController.text.trim(),
                      count: int.tryParse(_giveCountController.text) ?? 1,
                    );
                    _showSnackBar('Item given!');
                  },
                  child: const Text('Give'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 蹇嵎缁欎簣
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _giveChip('Diamond x64', 'diamond', 64),
                _giveChip('Diamond Sword', 'diamond_sword', 1),
                _giveChip('Netherite Armor', 'netherite_chestplate', 1),
                _giveChip('Elytra', 'elytra', 1),
                _giveChip('Ender Pearls', 'ender_pearl', 16),
                _giveChip('Golden Apple', 'enchanted_golden_apple', 8),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                widget.mc.clearInventory(widget.playerName);
                _showSnackBar('Inventory cleared!');
              },
              icon: const Icon(Icons.delete_sweep),
              label: const Text('Clear Inventory'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Block Operations',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _blockIdController,
                    decoration: const InputDecoration(
                      labelText: 'Block ID',
                      hintText: 'diamond_block',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    if (_pos == null) await _refresh();
                    if (_pos != null) {
                      widget.mc.setBlock(
                        _pos!.x.toInt(),
                        _pos!.y.toInt() - 1,
                        _pos!.z.toInt(),
                        _blockIdController.text.trim(),
                        widget.playerName,
                      );
                      _showSnackBar('Block placed!');
                    }
                  },
                  child: const Text('Place Below'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 蹇嵎鏂瑰潡
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _blockChip('Diamond', 'diamond_block'),
                _blockChip('Gold', 'gold_block'),
                _blockChip('Iron', 'iron_block'),
                _blockChip('Glass', 'glass'),
                _blockChip('Barrier', 'barrier'),
                _blockChip('Air', 'air'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Actions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _actionChip('Heal', Icons.favorite, () {
                  widget.mc.setHealth(widget.playerName, 20);
                  _showSnackBar('Healed!');
                  _refresh();
                }),
                _actionChip('Feed', Icons.restaurant, () {
                  widget.mc.setFood(widget.playerName, 20);
                  _showSnackBar('Fed!');
                  _refresh();
                }),
                _actionChip('God Mode', Icons.shield, () {
                  widget.mc.setGodMode(widget.playerName, enable: true);
                  _showSnackBar('God mode enabled!');
                }),
                _actionChip('No God', Icons.shield_outlined, () {
                  widget.mc.setGodMode(widget.playerName, enable: false);
                  _showSnackBar('God mode disabled!');
                }),
                _actionChip('Fly ON', Icons.flight, () {
                  widget.mc.setFlying(
                    widget.playerName,
                    allowFlight: true,
                    isFlying: true,
                  );
                  _showSnackBar('Flying enabled!');
                }),
                _actionChip('Fly OFF', Icons.flight_land, () {
                  widget.mc.setFlying(
                    widget.playerName,
                    allowFlight: false,
                    isFlying: false,
                  );
                  _showSnackBar('Flying disabled!');
                }),
                _actionChip('Speed x2', Icons.speed, () {
                  widget.mc.setWalkSpeed(widget.playerName, speed: 0.2);
                  _showSnackBar('Walk speed set to 0.2');
                }),
                _actionChip('Speed Reset', Icons.restore, () {
                  widget.mc.setWalkSpeed(widget.playerName, speed: 0.1);
                  _showSnackBar('Walk speed reset');
                }),
                _actionChip('Kill', Icons.dangerous, () {
                  widget.mc.runCommand('kill ${widget.playerName}');
                  _showSnackBar('Player killed!');
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommandCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Execute Command',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Run command for this player (e.g., execute at ${widget.playerName} run ...)',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commandController,
                    decoration: InputDecoration(
                      hintText:
                          'execute at ${widget.playerName} run summon lightning_bolt ~ ~ ~',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _runCommand(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _runCommand,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 蹇嵎鍛戒护
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _quickCmdChip(
                  'Lightning',
                  'execute at ${widget.playerName} run summon lightning_bolt ~ ~ ~',
                ),
                _quickCmdChip(
                  'Explode',
                  'execute at ${widget.playerName} run summon tnt ~ ~ ~',
                ),
                _quickCmdChip('TP to Spawn', 'tp ${widget.playerName} 0 80 0'),
                _quickCmdChip(
                  'Clear Sky',
                  'execute at ${widget.playerName} run weather clear',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _runCommand() {
    if (_commandController.text.isEmpty) return;
    widget.mc.runCommand(_commandController.text);
    _showSnackBar('Command executed!');
    _commandController.clear();
  }

  // ========== Helper Widgets ==========

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: ', style: const TextStyle(color: Colors.white70)),
          Flexible(
            child: Text(value, overflow: TextOverflow.visible, softWrap: true),
          ),
        ],
      ),
    );
  }

  Widget _posChip(String label, String value) {
    final accent = Theme.of(context).colorScheme.primary;
    final chipBg = accent.withValues(alpha: 0.2);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: chipBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$label: $value', style: TextStyle(color: _onColor(chipBg))),
    );
  }

  Widget _buildStatBar(
    String label,
    double value,
    double max,
    Color color,
    IconData icon,
  ) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        SizedBox(width: 60, child: Text(label)),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: max > 0 ? (value / max).clamp(0, 1) : 0,
              backgroundColor: color.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(
            '${value.toStringAsFixed(0)}/${max.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 12),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Widget _modeChip(String label, String cmd, IconData icon) {
    final chipFg = Theme.of(context).chipTheme.labelStyle?.color;
    return ActionChip(
      avatar: Icon(icon, size: 18, color: chipFg),
      label: Text(label),
      onPressed: () {
        widget.mc.runCommand(cmd);
        _showSnackBar('Mode set to $label');
        _refresh();
      },
    );
  }

  Widget _effectChip(String label, String effect, IconData icon) {
    final chipFg = Theme.of(context).chipTheme.labelStyle?.color;
    return ActionChip(
      avatar: Icon(icon, size: 18, color: chipFg),
      label: Text(label),
      onPressed: () {
        widget.mc.giveEffect(
          widget.playerName,
          effect,
          durationSec: 60,
          amplifier: 1,
        );
        _showSnackBar('$label applied!');
      },
    );
  }

  Widget _giveChip(String label, String itemId, int count) {
    return ActionChip(
      label: Text(label),
      onPressed: () {
        widget.mc.give(widget.playerName, itemId, count: count);
        _showSnackBar('Given $label!');
      },
    );
  }

  Widget _blockChip(String label, String blockId) {
    return ActionChip(
      label: Text(label),
      onPressed: () async {
        if (_pos == null) await _refresh();
        if (_pos != null) {
          widget.mc.setBlock(
            _pos!.x.toInt(),
            _pos!.y.toInt() - 1,
            _pos!.z.toInt(),
            blockId,
            widget.playerName,
          );
          _showSnackBar('$label placed!');
        }
      },
    );
  }

  Widget _actionChip(String label, IconData icon, VoidCallback onPressed) {
    final chipFg = Theme.of(context).chipTheme.labelStyle?.color;
    return ActionChip(
      avatar: Icon(icon, size: 18, color: chipFg),
      label: Text(label),
      onPressed: onPressed,
    );
  }

  Widget _quickCmdChip(String label, String cmd) {
    return ActionChip(
      label: Text(label),
      onPressed: () {
        widget.mc.runCommand(cmd);
        _showSnackBar('Command executed!');
      },
    );
  }
}
