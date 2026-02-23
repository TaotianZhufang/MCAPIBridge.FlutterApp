import 'package:flutter/material.dart';
import 'package:mcapibridge/mcapibridge.dart';
import '../theme/app_theme_tokens.dart';

class WorldPage extends StatefulWidget {
  final Minecraft? mc;
  const WorldPage({super.key, required this.mc});

  @override
  State<WorldPage> createState() => _WorldPageState();
}

class _WorldPageState extends State<WorldPage> {
  bool get _isConnected => widget.mc?.connected ?? false;

  AppThemeTokens _tokens(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppThemeTokens>() ??
        AppThemeTokens.fallback(theme.colorScheme);
  }

  // 鏂瑰潡鎿嶄綔
  final _blockX = TextEditingController(text: '0');
  final _blockY = TextEditingController(text: '80');
  final _blockZ = TextEditingController(text: '0');
  final _blockId = TextEditingController(text: 'diamond_block');
  final _blockDimension = TextEditingController();
  String _getBlockResult = '';

  // IO
  final List<_IOChannel> _ioChannels = [];
  final _newIoId = TextEditingController();

  @override
  void dispose() {
    _blockX.dispose();
    _blockY.dispose();
    _blockZ.dispose();
    _blockId.dispose();
    _blockDimension.dispose();
    _newIoId.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool isError = false}) {
    final accent = Theme.of(context).colorScheme.primary;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : accent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isConnected) {
      return const Center(
        child: Text(
          'Please connect to a server first',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'World',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildTimeWeather(),
          const SizedBox(height: 16),
          _buildBlockOps(),
          const SizedBox(height: 16),
          _buildIO(),
        ],
      ),
    );
  }

  // ========== Time & Weather ==========

  Widget _buildTimeWeather() {
    return _section(
      title: 'Time & Weather',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Time',
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _cmdChip('Day', 'time set day', Icons.wb_sunny),
              _cmdChip('Noon', 'time set noon', Icons.brightness_high),
              _cmdChip('Night', 'time set night', Icons.nightlight),
              _cmdChip('Midnight', 'time set midnight', Icons.brightness_2),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Weather',
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _cmdChip('Clear', 'weather clear', Icons.wb_sunny_outlined),
              _cmdChip('Rain', 'weather rain', Icons.water_drop),
              _cmdChip('Thunder', 'weather thunder', Icons.flash_on),
            ],
          ),
        ],
      ),
    );
  }

  // ========== Block Operations ==========

  Widget _buildBlockOps() {
    final accent = Theme.of(context).colorScheme.primary;
    final infoBg = accent.withValues(alpha: 0.36);
    final infoFg = adaptiveOnColor(infoBg);
    return _section(
      title: 'Block Operations',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // XYZ 鍧愭爣
          Row(
            children: [
              Expanded(child: _coordField(_blockX, 'X')),
              const SizedBox(width: 8),
              Expanded(child: _coordField(_blockY, 'Y')),
              const SizedBox(width: 8),
              Expanded(child: _coordField(_blockZ, 'Z')),
            ],
          ),
          const SizedBox(height: 10),

          // Block ID
          TextField(
            controller: _blockId,
            decoration: const InputDecoration(
              labelText: 'Block ID',
              hintText: 'diamond_block',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),

          // Dimension锛堝彲閫夛級
          TextField(
            controller: _blockDimension,
            decoration: const InputDecoration(
              labelText: 'Dimension / Player (optional)',
              hintText: 'minecraft:overworld or player name',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),

          // 鎸夐挳
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    final dim = _blockDimension.text.trim();
                    widget.mc!.setBlock(
                      int.tryParse(_blockX.text) ?? 0,
                      int.tryParse(_blockY.text) ?? 80,
                      int.tryParse(_blockZ.text) ?? 0,
                      _blockId.text.trim(),
                      dim.isEmpty ? null : dim,
                    );
                    _snack('Block placed!');
                  },
                  icon: const Icon(Icons.add_box, size: 18),
                  label: const Text('Set Block'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: infoBg,
                    foregroundColor: infoFg,
                    side: BorderSide(color: accent.withValues(alpha: 0.55)),
                  ),
                  onPressed: () async {
                    final dim = _blockDimension.text.trim();
                    final result = await widget.mc!.getBlock(
                      int.tryParse(_blockX.text) ?? 0,
                      int.tryParse(_blockY.text) ?? 80,
                      int.tryParse(_blockZ.text) ?? 0,
                      dim.isEmpty ? null : dim,
                    );
                    setState(() => _getBlockResult = result);
                  },
                  icon: const Icon(Icons.search, size: 18),
                  label: const Text('Get Block'),
                ),
              ),
            ],
          ),

          // 缁撴灉
          if (_getBlockResult.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: infoBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.inventory_2, size: 18, color: infoFg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      _getBlockResult,
                      style: TextStyle(color: infoFg),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ========== IO ==========

  Widget _buildIO() {
    return _section(
      title: 'IO Channels',
      trailing: IconButton(
        onPressed: _showAddIODialog,
        icon: const Icon(Icons.add),
        tooltip: 'Add Channel',
        visualDensity: VisualDensity.compact,
      ),
      child: _ioChannels.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No IO channels. Tap + to add.',
                style: const TextStyle(color: Colors.white70),
              ),
            )
          : Column(
              children: _ioChannels.map((ch) => _ioChannelCard(ch)).toList(),
            ),
    );
  }

  Widget _ioChannelCard(_IOChannel ch) {
    final accent = Theme.of(context).colorScheme.primary;
    final isHigh = ch.lastValue > 7;
    final badgeBg = (isHigh ? accent : accent.withValues(alpha: 0.55))
        .withValues(alpha: 0.28);
    final badgeFg =
        ThemeData.estimateBrightnessForColor(badgeBg) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${ch.id}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: badgeFg,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Channel ${ch.id}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Power: ${ch.lastValue}  |  ${ch.isOutput ? "OUTPUT" : "INPUT"}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() => _ioChannels.remove(ch));
                  },
                  icon: const Icon(Icons.close, size: 20, color: Colors.red),
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'Mode:',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(width: 8),
                DropdownButton<bool>(
                  value: ch.isOutput,
                  items: const [
                    DropdownMenuItem(value: false, child: Text('Input')),
                    DropdownMenuItem(value: true, child: Text('Output')),
                  ],
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() => ch.isOutput = v);
                    if (v) {
                      await widget.mc!.io.write(ch.id, ch.outputLevel);
                      setState(() => ch.lastValue = ch.outputLevel);
                    } else {
                      final value = await widget.mc!.io.read(ch.id);
                      setState(() => ch.lastValue = value);
                    }
                  },
                ),
                const Spacer(),
                if (!ch.isOutput)
                  IconButton(
                    onPressed: () async {
                      final value = await widget.mc!.io.read(ch.id);
                      setState(() => ch.lastValue = value);
                    },
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: 'Read Input',
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (ch.isOutput) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Text(
                    'Output Level',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  const Spacer(),
                  Text(
                    '${ch.outputLevel}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Slider(
                value: ch.outputLevel.toDouble(),
                min: 0,
                max: 15,
                divisions: 15,
                label: '${ch.outputLevel}',
                onChanged: (v) => setState(() => ch.outputLevel = v.round()),
                onChangeEnd: (v) async {
                  final level = v.round();
                  await widget.mc!.io.write(ch.id, level);
                  setState(() => ch.lastValue = level);
                  _snack('CH${ch.id} output = $level');
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAddIODialog() {
    final tokens = _tokens(context);
    final accent = tokens.accent;
    final dialogBg = Color.alphaBlend(
      Colors.black.withValues(alpha: 0.22),
      tokens.gradientEnd,
    );
    const dialogOn = Colors.white;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
          ),
          title: Text('Add IO Channel', style: TextStyle(color: dialogOn)),
          content: TextField(
            controller: _newIoId,
            decoration: const InputDecoration(
              labelText: 'Channel ID',
              hintText: '1',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: dialogOn)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor:
                    ThemeData.estimateBrightnessForColor(accent) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black,
              ),
              onPressed: () {
                final id = int.tryParse(_newIoId.text) ?? 0;
                if (id > 0 && !_ioChannels.any((c) => c.id == id)) {
                  setState(() => _ioChannels.add(_IOChannel(id: id)));
                }
                _newIoId.clear();
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  // ========== Helpers ==========

  Widget _section({
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                trailing ?? const SizedBox.shrink(),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _coordField(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      textAlign: TextAlign.center,
    );
  }

  Widget _cmdChip(String label, String cmd, IconData icon) {
    final accent = _tokens(context).accent;
    final chipBg = accent.withValues(alpha: 0.45);
    final chipFg = adaptiveOnColor(chipBg);
    return ActionChip(
      avatar: Icon(icon, size: 16, color: chipFg),
      label: Text(label, style: TextStyle(color: chipFg)),
      backgroundColor: chipBg,
      side: BorderSide(color: accent.withValues(alpha: 0.5)),
      visualDensity: VisualDensity.compact,
      onPressed: () {
        widget.mc!.runCommand(cmd);
        _snack(cmd);
      },
    );
  }
}

class _IOChannel {
  final int id;
  int lastValue = 0;
  bool isOutput = false;
  int outputLevel = 15;
  _IOChannel({required this.id});
}
