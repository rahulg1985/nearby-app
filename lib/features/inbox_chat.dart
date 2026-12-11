import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/components.dart';

/// Waves inbox (first-class, §14.4) + matches list.
class InboxScreen extends StatelessWidget {
  const InboxScreen(
      {super.key, required this.state, required this.onOpenThread});

  final AppState state;
  final void Function(MatchThread) onOpenThread;

  @override
  Widget build(BuildContext context) {
    final waves = state.incomingWaves;
    final threads = state.threads;
    return Scaffold(
      appBar: AppBar(title: const Text('Waves & Matches')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text('WAVES FOR YOU',
              style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 10),
          if (waves.isEmpty)
            _EmptyNote(
              icon: Icons.waving_hand_outlined,
              text:
                  'No waves yet. When someone nearby waves at you, they '
                  'appear here — wave back to match and open chat.',
            )
          else
            for (final person in waves)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Avatar(profile: person, size: 52),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(person.displayName,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium),
                            Text(person.headline,
                                style: TextStyle(
                                    color: context.tokens.textSecondary),
                                overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Ignore wave',
                        icon: const Icon(Icons.close),
                        onPressed: () => state.ignoreWave(person),
                      ),
                      WaveButton(
                        state:
                            state.waveStates[person.id] ?? WaveState.none,
                        onWave: () => state.wave(person),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 24),
          Text('MATCHES', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 10),
          if (threads.isEmpty)
            _EmptyNote(
              icon: Icons.chat_bubble_outline,
              text:
                  'No matches yet. Wave at people on the radar — when '
                  'they wave back, chat opens here.',
            )
          else
            for (final thread in threads)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  leading: Avatar(profile: thread.other, size: 52),
                  title: Text(thread.other.displayName),
                  subtitle: Text(
                    thread.lastMessage?.text ??
                        'You matched — say hello 👋',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onOpenThread(thread),
                ),
              ),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, color: context.tokens.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(color: context.tokens.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Text-only chat (FR-7.3) with block/report/unmatch one tap away.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.state, required this.threadId});
  final AppState state;
  final String threadId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text;
    _input.clear();
    final ok = await widget.state.sendChat(widget.threadId, text);
    if (!ok && mounted && text.trim().isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Message held for review by safety filters.')),
      );
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final thread = widget.state.threads
            .where((t) => t.id == widget.threadId)
            .firstOrNull;
        if (thread == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('This match has ended.')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Avatar(profile: thread.other, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(thread.other.displayName,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600)),
                      if (thread.sharedTags.isNotEmpty)
                        Text(thread.sharedTags.take(3).join(' • '),
                            style: TextStyle(
                                fontSize: 12,
                                color: context.tokens.accent),
                            overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Chat options',
                onSelected: (action) async {
                  if (action == 'unmatch') {
                    await widget.state.unmatch(thread);
                    if (context.mounted) Navigator.pop(context);
                  } else if (action == 'block') {
                    await widget.state.block(thread.other);
                    if (context.mounted) Navigator.pop(context);
                  } else if (action == 'report') {
                    await widget.state
                        .report(thread.other, ReportReason.harassment);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Report sent for review.')),
                      );
                    }
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'report', child: Text('Report')),
                  PopupMenuItem(value: 'block', child: Text('Block')),
                  PopupMenuItem(value: 'unmatch', child: Text('Unmatch')),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: thread.messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            'You both waved 🎉\nSay hello — you share '
                            '${thread.sharedTags.isEmpty ? 'this place' : thread.sharedTags.take(3).join(', ')}.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: context.tokens.textSecondary),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(16),
                        itemCount: thread.messages.length,
                        itemBuilder: (context, i) {
                          final m = thread.messages[i];
                          return Align(
                            alignment: m.fromMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width *
                                          0.75),
                              decoration: BoxDecoration(
                                color: m.fromMe
                                    ? context.tokens.accent
                                    : context.tokens.surfaceMuted,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                m.text,
                                style: TextStyle(
                                    color: m.fromMe ? Colors.white : null),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          decoration: const InputDecoration(
                            hintText: 'Message…',
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send message',
                        icon: const Icon(Icons.send),
                        onPressed: _send,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
