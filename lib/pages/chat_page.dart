import 'package:flutter/material.dart';
import 'package:mcapibridge/mcapibridge.dart';

class ChatPage extends StatefulWidget {
  final Minecraft? mc;
  final List<BlockHit> blockHits;
  final List<ChatPost> chatPosts;
  final VoidCallback onClearHits;
  final VoidCallback onClearChats;
  final Map<int, String> playerNames;

  const ChatPage({
    super.key,
    required this.mc,
    required this.blockHits,
    required this.chatPosts,
    required this.onClearHits,
    required this.onClearChats,
    required this.playerNames,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _inputController = TextEditingController();

  bool get _isConnected => widget.mc?.connected ?? false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _inputController.text.trim();
    if (text.isEmpty || !_isConnected) return;
    if (text.startsWith('/')) {
      widget.mc!.runCommand(text.substring(1));
    } else {
      widget.mc!.postToChat(text);
    }
    _inputController.clear();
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

    // Snapshot runtime data to avoid index mismatch while parent keeps polling.
    final chatPosts = List<ChatPost>.unmodifiable(widget.chatPosts);
    final blockHits = List<BlockHit>.unmodifiable(widget.blockHits);
    final playerNames = Map<int, String>.unmodifiable(widget.playerNames);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: TabBar(
              controller: _tabController,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              tabs: [
                _buildTab(
                  icon: Icons.chat,
                  label: 'Chat',
                  count: chatPosts.length,
                  color: Colors.greenAccent,
                ),
                _buildTab(
                  icon: Icons.touch_app,
                  label: 'Hits',
                  count: blockHits.length,
                  color: Colors.orangeAccent,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildChatTab(chatPosts),
              _buildHitsTab(blockHits, playerNames),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTab({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
  }) {
    return Tab(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Text(label),
          if (count > 0) ...[
            const SizedBox(width: 6),
            Container(
              constraints: const BoxConstraints(minWidth: 18),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChatTab(List<ChatPost> chatPosts) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Text(
                '${chatPosts.length} messages',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: widget.onClearChats,
                icon: const Icon(Icons.clear_all, size: 16),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: chatPosts.isEmpty
              ? _emptyState(
                  icon: Icons.chat_bubble_outline,
                  text: 'No messages yet',
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: chatPosts.length,
                  reverse: true,
                  itemBuilder: (context, index) {
                    final chat = chatPosts[chatPosts.length - 1 - index];
                    return _chatCard(chat);
                  },
                ),
        ),
        _buildInput(),
      ],
    );
  }

  Widget _chatCard(ChatPost chat) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Colors.green.withValues(alpha: 0.2),
              child: Text(
                chat.name.isNotEmpty ? chat.name[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: Colors.greenAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    chat.message,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInput() {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inputController,
                decoration: const InputDecoration(
                  hintText: 'Message or /command...',
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _send,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor:
                    ThemeData.estimateBrightnessForColor(
                          Theme.of(context).colorScheme.primary,
                        ) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Icon(Icons.send, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHitsTab(List<BlockHit> blockHits, Map<int, String> playerNames) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Text(
                '${blockHits.length} events',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: widget.onClearHits,
                icon: const Icon(Icons.clear_all, size: 16),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.blue, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'LEFT_CLICK / RIGHT_CLICK / KEY_MACRO_1~5',
                  style: TextStyle(color: Colors.blue[200], fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: blockHits.isEmpty
              ? _emptyState(
                  icon: Icons.touch_app,
                  text: 'No block hits yet',
                  sub: 'Click blocks in-game to see events here',
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: blockHits.length,
                  reverse: true,
                  itemBuilder: (context, index) {
                    final hit = blockHits[blockHits.length - 1 - index];
                    return _hitCard(hit, playerNames[hit.entityId]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _hitCard(BlockHit hit, String? playerName) {
    final isLeft = hit.type == 'LEFT_CLICK';
    final isMacro = hit.type.startsWith('KEY_MACRO');
    final color = isLeft
        ? Colors.orange
        : isMacro
        ? Colors.blue
        : Colors.teal;
    final icon = isLeft
        ? Icons.touch_app
        : isMacro
        ? Icons.keyboard
        : Icons.ads_click;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.2),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(
          '(${hit.pos.x.toInt()}, ${hit.pos.y.toInt()}, ${hit.pos.z.toInt()})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Row(
          children: [
            const Icon(Icons.person, size: 14, color: Colors.white70),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                playerName ?? 'ID: ${hit.entityId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ),
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 100),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              hit.type.replaceAll('_', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String text,
    String? sub,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: Colors.white70),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 15)),
          if (sub != null) ...[
            const SizedBox(height: 6),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
