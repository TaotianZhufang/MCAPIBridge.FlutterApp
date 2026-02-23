import 'package:flutter/material.dart';
import 'package:mcapibridge/mcapibridge.dart';

class ConnectPage extends StatefulWidget {
  final Minecraft? mc;
  final String serverAddress;
  final List<String> history;
  final Future<void> Function(String host, int port) onConnect;
  final Future<void> Function() onDisconnect;

  const ConnectPage({
    super.key,
    required this.mc,
    required this.serverAddress,
    required this.history,
    required this.onConnect,
    required this.onDisconnect,
  });

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _hostController = TextEditingController(text: 'localhost');
  final _portController = TextEditingController(text: '4711');
  bool _connecting = false;
  String? _error;

  // 鏈嶅姟鍣ㄤ俊鎭?
  List<Map<String, dynamic>> _players = [];
  int _playerCount = 0;

  bool get _isConnected => widget.mc?.connected ?? false;

  Color _onColor(Color color) {
    final brightness = ThemeData.estimateBrightnessForColor(color);
    return brightness == Brightness.dark ? Colors.white : Colors.black;
  }

  @override
  void initState() {
    super.initState();
    if (widget.history.isNotEmpty) {
      final parts = widget.history.first.split(':');
      if (parts.length == 2) {
        _hostController.text = parts[0];
        _portController.text = parts[1];
      }
    }
    if (_isConnected) {
      _loadServerInfo();
    }
  }

  @override
  void didUpdateWidget(ConnectPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isConnected && widget.mc != oldWidget.mc) {
      _loadServerInfo();
    }
  }

  Future<void> _loadServerInfo() async {
    if (!_isConnected) return;
    try {
      final players = await widget.mc!.getOnlinePlayers();
      setState(() {
        _players = players;
        _playerCount = players.length;
      });
    } catch (_) {}
  }

  Future<void> _connect() async {
    setState(() {
      _connecting = true;
      _error = null;
    });

    try {
      await widget.onConnect(
        _hostController.text.trim(),
        int.tryParse(_portController.text.trim()) ?? 4711,
      );
      await _loadServerInfo();
    } on MCConnectionException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: _isConnected ? _buildServerOverview() : _buildConnectForm(),
    );
  }

  Widget _buildConnectForm() {
    final accent = Theme.of(context).colorScheme.primary;
    final accentBg = accent.withValues(alpha: 0.2);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Logo
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: accentBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.sports_esports,
                    size: 64,
                    color: _onColor(accentBg),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'MCAPIBridge',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Connect to Minecraft Server',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 32),

                // Host
                TextField(
                  controller: _hostController,
                  decoration: const InputDecoration(
                    labelText: 'Host / IP',
                    prefixIcon: Icon(Icons.computer),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // Port
                TextField(
                  controller: _portController,
                  decoration: const InputDecoration(
                    labelText: 'Port',
                    prefixIcon: Icon(Icons.numbers),
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 24),

                // Error
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error, color: Colors.red, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Connect Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _connecting ? null : _connect,
                    icon: _connecting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.link),
                    label: Text(_connecting ? 'Connecting...' : 'Connect'),
                  ),
                ),

                // History
                if (widget.history.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text(
                    'Recent Connections',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...widget.history
                      .take(5)
                      .map(
                        (addr) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.history, size: 20),
                          title: Text(addr),
                          onTap: () {
                            final parts = addr.split(':');
                            if (parts.length == 2) {
                              _hostController.text = parts[0];
                              _portController.text = parts[1];
                            }
                          },
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildServerOverview() {
    final accent = Theme.of(context).colorScheme.primary;
    final accentBg = accent.withValues(alpha: 0.2);
    final accentFg = _onColor(accentBg);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 杩炴帴鐘舵€佸崱鐗?
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: accentBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: accentFg,
                        size: 40,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Connected',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.serverAddress,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await widget.onDisconnect();
                    },
                    icon: const Icon(Icons.link_off),
                    label: const Text('Disconnect'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // 鏈嶅姟鍣ㄧ粺璁?
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 600) {
              return Row(
                children: [
                  Expanded(
                    child: _statCard(
                      'Players Online',
                      '$_playerCount',
                      Icons.people,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _statCard(
                      'Server Port',
                      widget.serverAddress.split(':').last,
                      Icons.numbers,
                    ),
                  ),
                ],
              );
            } else {
              return Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: _statCard(
                      'Players Online',
                      '$_playerCount',
                      Icons.people,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: _statCard(
                      'Server Port',
                      widget.serverAddress.split(':').last,
                      Icons.numbers,
                    ),
                  ),
                ],
              );
            }
          },
        ),

        const SizedBox(height: 16),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Online Players',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _loadServerInfo,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Refresh',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_players.isEmpty)
                  const Text(
                    'No players online',
                    style: TextStyle(color: Colors.white70),
                  )
                else
                  ...List.generate(_players.length, (i) {
                    final p = _players[i];
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text('${p['name']}'),
                      subtitle: Text('Entity ID: ${p['id']}'),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCard(String title, String value, IconData icon) {
    final accent = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, size: 40, color: accent),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white70)),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
