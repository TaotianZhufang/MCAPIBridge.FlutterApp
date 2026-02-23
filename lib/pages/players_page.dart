import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mcapibridge/mcapibridge.dart';
import 'player_detail_page.dart';

class PlayersPage extends StatefulWidget {
  final Minecraft? mc;

  const PlayersPage({super.key, required this.mc});

  @override
  State<PlayersPage> createState() => _PlayersPageState();
}

class _PlayersPageState extends State<PlayersPage> {
  bool get _isConnected => widget.mc?.connected ?? false;

  List<Map<String, dynamic>> _players = [];
  Map<String, PlayerPos> _playerPositions = {};
  bool _loading = false;
  bool _refreshInFlight = false;
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    if (_isConnected) _refresh();
    _startAutoRefresh();
  }

  @override
  void didUpdateWidget(PlayersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isConnected && widget.mc != oldWidget.mc) {
      _refresh();
    }
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _refresh(silent: true);
    });
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!_isConnected) return;
    if (_refreshInFlight) return;
    _refreshInFlight = true;

    if (!silent && mounted) {
      setState(() => _loading = true);
    }

    try {
      final players = await widget.mc!.getOnlinePlayers();
      final positions = <String, PlayerPos>{};

      for (final p in players) {
        try {
          final pos = await widget.mc!.getPlayerPos(p['name']);
          positions[p['name']] = pos;
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _players = players;
        _playerPositions = positions;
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              const Text(
                'Players',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 16),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_players.length} online',
                    style: const TextStyle(
                      color: Colors.greenAccent,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _loading ? null : _refresh,
                icon: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                tooltip: 'Refresh',
              ),
            ],
          ),
        ),

        Expanded(
          child: _players.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 64,
                        color: Colors.white70,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _loading ? 'Loading...' : 'No players online',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _players.length,
                  itemBuilder: (context, index) {
                    final player = _players[index];
                    final name = player['name'] as String;
                    final id = player['id'] as int;
                    final pos = _playerPositions[name];

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          radius: 22,
                          backgroundColor: Colors.green.withValues(alpha: 0.2),
                          child: Text(
                            name[0].toUpperCase(),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.greenAccent,
                            ),
                          ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              'Entity ID: $id',
                              style: const TextStyle(color: Colors.white70),
                            ),
                            if (pos != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on,
                                    size: 14,
                                    color: Colors.white70,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      '${pos.x.toInt()}, ${pos.y.toInt()}, ${pos.z.toInt()}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => Theme(
                                data: Theme.of(context),
                                child: PlayerDetailPage(
                                  mc: widget.mc!,
                                  playerName: name,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
