import 'package:flutter/material.dart';

import '../core/icebreakers.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/app_config.dart';
import '../state/app_state.dart';
import '../widgets/components.dart';
import 'photo_flow.dart';
import 'profile_card.dart';

/// Event Mode (FR-8): join by 6-digit code, create an event, attendee list
/// sorted by match score — "who should I talk to here".
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  final _code = TextEditingController();
  bool _joining = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    final event = await widget.state.joinEvent(_code.text);
    if (!mounted) return;
    setState(() => _joining = false);
    if (event == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No event found with that code.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final event = state.currentEvent;
    return Scaffold(
      appBar: AppBar(title: const Text('Events')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (event != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.event,
                          color: context.tokens.accent,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                event.venue,
                                style: TextStyle(
                                  color: context.tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Join code ${event.joinCode} · '
                      '${event.attendeeCount} attending. '
                      'Inside an event you are discoverable only to '
                      'attendees, only during the event.',
                      style: TextStyle(color: context.tokens.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: state.leaveEvent,
                      child: const Text('Leave event'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'WHO TO TALK TO HERE',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 10),
            if (!state.isVisible)
              const Text(
                'Go visible on the Nearby tab to see attendees ranked '
                'by match score.',
              )
            else
              for (final p in state.nearby)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Avatar(
                      profile: p.profile,
                      size: 52,
                      ring: p.person.bleDetected,
                    ),
                    title: Text(p.profile.displayName),
                    subtitle: Text(
                      p.match.sharedTags.isEmpty
                          ? p.profile.headline
                          : p.match.sharedTags.take(3).join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: ScoreRing(score: p.match.score, size: 48),
                    onTap: () => showProfileSheet(context, state, p),
                  ),
                ),
          ] else ...[
            Text(
              'Join an event',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Events are where ${AppConfig.appName} shines: a room full '
              'of people, ranked by what you share. Enter the 6-digit '
              'code from the organizer.'
              '${state.isDemo ? ' Demo code: 123456.' : ''}',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: '6-digit join code',
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _joining ? null : _join,
              child: Text(_joining ? 'Joining…' : 'Join event'),
            ),
            const SizedBox(height: 32),
            Text(
              'Host an event',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Create an event and share the join code with attendees.',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              icon: const Icon(Icons.add),
              label: const Text('Create event'),
              onPressed: () => _showCreate(context),
            ),
          ],
        ],
      ),
    );
  }

  void _showCreate(BuildContext context) {
    final name = TextEditingController();
    final venue = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          28 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Create event', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Event name'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: venue,
              decoration: const InputDecoration(labelText: 'Venue'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                final event = await widget.state.createEvent(
                  name.text.trim().isEmpty ? 'My Event' : name.text.trim(),
                  venue.text.trim(),
                );
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Event created — join code ${event.joinCode}',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Create & get join code'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Profile, privacy, notifications, safety centre, account (FR-9/10/11).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final me = state.me;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (me != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Avatar(profile: me, size: 64, ring: true),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.displayName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            me.headline,
                            style: TextStyle(
                              color: context.tokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                            value: me.completeness,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(999),
                            color: context.tokens.accent,
                            backgroundColor: context.tokens.surfaceMuted,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Profile ${(me.completeness * 100).round()}%'
                            '${me.completeness < 1 ? ' — add more tags to match better' : ''}',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 48),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit profile'),
                    onPressed: () => _showEditProfile(context, me),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 48),
                    ),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('What others see'),
                    onPressed: () => _showPreview(context, me),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          Text('PRIVACY', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          for (final field in state.fieldSharing.keys)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(field),
              trailing: DropdownButton<FieldSharing>(
                value: state.fieldSharing[field],
                underline: const SizedBox.shrink(),
                items: [
                  for (final s in FieldSharing.values)
                    DropdownMenuItem(value: s, child: Text(s.label)),
                ],
                onChanged: (s) {
                  if (s != null) {
                    state.fieldSharing[field] = s;
                    state.refreshNearby();
                  }
                },
              ),
            ),
          const SizedBox(height: 16),
          Text('NOTIFICATIONS', style: Theme.of(context).textTheme.labelSmall),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Waves received'),
            value: state.notifyWaves,
            onChanged: (on) {
              state.notifyWaves = on;
              state.refreshInbox();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mutual matches & messages'),
            value: state.notifyMatches,
            onChanged: (on) {
              state.notifyMatches = on;
              state.refreshInbox();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('High-score people nearby'),
            subtitle: const Text('Max one per 15 minutes'),
            value: state.notifyNearby,
            onChanged: (on) {
              state.notifyNearby = on;
              state.refreshInbox();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Minimum score for nearby alerts'),
            subtitle: Slider(
              value: state.minScoreForNotification.toDouble(),
              min: 0,
              max: 90,
              divisions: 9,
              label: '${state.minScoreForNotification}',
              onChanged: (v) {
                state.minScoreForNotification = v.round();
                state.refreshInbox();
              },
            ),
          ),
          const SizedBox(height: 16),
          Text('SAFETY', style: Theme.of(context).textTheme.labelSmall),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.shield_outlined),
            title: const Text('Safety centre'),
            subtitle: const Text(
              'How matching works, what others see, meeting tips',
            ),
            onTap: () => _showSafety(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.block_outlined),
            title: Text('Blocked people (${state.blockedIds.length})'),
            subtitle: const Text('Blocked people never appear in discovery'),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
            onPressed: state.signOut,
            child: const Text('Sign out'),
          ),
          const SizedBox(height: 12),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.tokens.danger,
              minimumSize: const Size(44, 48),
            ),
            onPressed: () => _confirmDelete(context),
            child: const Text('Delete account'),
          ),
          if (state.isDemo) ...[
            const SizedBox(height: 16),
            Text(
              'Demo mode — no data leaves this phone. Connect Firebase '
              '(see README) to go live.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.tokens.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showEditProfile(BuildContext context, UserProfile me) {
    final name = TextEditingController(text: me.displayName);
    final headline = TextEditingController(text: me.headline);
    final answer = TextEditingController(text: me.promptAnswer);
    var question = me.promptQuestion.isEmpty
        ? profilePrompts.first
        : me.promptQuestion;
    String? photo = me.photoBase64;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            28 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit profile',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Center(
                child: PhotoPickerAvatar(
                  onPicked: (b64) => setSheet(() => photo = b64),
                  child: Avatar(
                    profile: me.copyWith(photoBase64: photo),
                    size: 96,
                    ring: true,
                  ),
                ),
              ),
              if (photo != null)
                TextButton(
                  onPressed: () => setSheet(() => photo = null),
                  child: const Text('Remove photo'),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Display name'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: headline,
                decoration: const InputDecoration(labelText: 'Headline'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 20),
              Text(
                'Your prompt',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in profilePrompts)
                    ChoiceChip(
                      label: Text(q),
                      selected: question == q,
                      onSelected: (_) => setSheet(() => question = q),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: answer,
                decoration: const InputDecoration(labelText: 'Your answer'),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () async {
                  await state.updateProfile(
                    me.copyWith(
                      displayName: name.text.trim().isEmpty
                          ? me.displayName
                          : name.text.trim(),
                      headline: headline.text.trim(),
                      photoBase64: photo,
                      clearPhoto: photo == null && me.photoBase64 != null,
                      promptQuestion: answer.text.trim().isEmpty
                          ? ''
                          : question,
                      promptAnswer: answer.text.trim(),
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPreview(BuildContext context, UserProfile me) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'What others see',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Exactly your public card when you are visible. Your exact '
              'location, date of birth, and contact details are never shown.',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Avatar(profile: me, size: 64, ring: true),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.displayName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            me.headline,
                            style: TextStyle(
                              color: context.tokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final t in [
                                if (me.tags.college.isNotEmpty) me.tags.college,
                                ...me.tags.hobbies.take(3),
                                ...me.tags.languages.take(2),
                              ])
                                TagChip(label: t),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSafety(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Safety centre',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const _SafetyPoint(
              title: 'You control visibility',
              body:
                  'Off by default, always time-boxed, ghost mode anytime. '
                  'Only people who are also visible can see your card.',
            ),
            _SafetyPoint(
              title: 'Location stays approximate',
              body:
                  'Others see a distance band ("< 500 m"), never your exact '
                  'position or direction. No location history is stored.',
            ),
            _SafetyPoint(
              title: 'Chat needs two waves',
              body:
                  'Nobody can message you until you have both waved. '
                  'Block and report are always one tap away, and reports '
                  'are reviewed within 24 hours.',
            ),
            _SafetyPoint(
              title: 'Meeting in person',
              body:
                  'Meet in public places, tell a friend where you are, '
                  'and trust your instincts. ${AppConfig.appName} is for '
                  'networking and friendship.',
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'Your profile, matches, chats, and presence are removed '
          'immediately from discovery and deleted within 30 days. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.tokens.danger,
            ),
            onPressed: () async {
              Navigator.pop(context);
              await state.deleteAccount();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _SafetyPoint extends StatelessWidget {
  const _SafetyPoint({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(body, style: TextStyle(color: context.tokens.textSecondary)),
        ],
      ),
    );
  }
}
