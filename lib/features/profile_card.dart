import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/components.dart';

/// Profile card (§14.3): photo area, name + verified + band pill, headline,
/// match ring, shared-tag chips (the explanation), Wave button, and a quiet
/// overflow for block/report (FR-9).
void showProfileSheet(
    BuildContext context, AppState state, ScoredPerson scored) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => ProfileCardSheet(state: state, scored: scored),
  );
}

class ProfileCardSheet extends StatelessWidget {
  const ProfileCardSheet(
      {super.key, required this.state, required this.scored});

  final AppState state;
  final ScoredPerson scored;

  @override
  Widget build(BuildContext context) {
    final profile = scored.profile;
    final tags = profile.tags;
    final shared = scored.match.sharedTags.toSet();
    final allTags = <String>[
      if (tags.company.isNotEmpty) tags.company,
      if (tags.college.isNotEmpty) tags.college,
      if (tags.profession.isNotEmpty) tags.profession,
      if (tags.hometown.isNotEmpty) tags.hometown,
      ...tags.hobbies,
      ...tags.sports,
      ...tags.languages,
      ...tags.goals,
    ];

    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 28 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Avatar(
                    profile: profile,
                    size: 72,
                    ring: scored.person.bleDetected),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(profile.displayName,
                                style:
                                    Theme.of(context).textTheme.titleLarge),
                          ),
                          if (profile.verified) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.verified,
                                size: 18, color: context.tokens.accent),
                          ],
                        ],
                      ),
                      Text(profile.headline,
                          style: TextStyle(
                              color: context.tokens.textSecondary)),
                      const SizedBox(height: 6),
                      BandPill(
                          band: scored.person.band,
                          ble: scored.person.bleDetected),
                    ],
                  ),
                ),
                ScoreRing(score: scored.match.score, size: 72),
                PopupMenuButton<String>(
                  tooltip: 'More options',
                  onSelected: (action) async {
                    if (action == 'block') {
                      await state.block(profile);
                      if (context.mounted) Navigator.pop(context);
                    } else if (action == 'report') {
                      _showReport(context, state, profile);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                        value: 'report', child: Text('Report')),
                    PopupMenuItem(value: 'block', child: Text('Block')),
                  ],
                ),
              ],
            ),
            if (profile.bio.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(profile.bio),
            ],
            const SizedBox(height: 16),
            Text(
              scored.match.sharedTags.isEmpty
                  ? 'No shared tags yet'
                  : 'You share: ${scored.match.sharedTags.join(' • ')}',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: context.tokens.accent),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in allTags)
                  TagChip(label: tag, shared: shared.contains(tag)),
              ],
            ),
            const SizedBox(height: 24),
            WaveButton(
              expanded: true,
              state: state.waveStates[profile.id] ?? WaveState.none,
              onWave: () => state.wave(profile),
            ),
            const SizedBox(height: 8),
            Text(
              'Chat opens only if you both wave. Waves expire in 48 hours.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, color: context.tokens.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  void _showReport(
      BuildContext context, AppState state, UserProfile profile) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Report ${profile.displayName}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Reports are reviewed within 24 hours.',
                style: TextStyle(color: context.tokens.textSecondary)),
            const SizedBox(height: 12),
            for (final reason in ReportReason.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(reason.label),
                onTap: () async {
                  await state.report(profile, reason);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Thanks — report sent for review.')),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// The match moment (§14.4): both avatars, shared tags, Start chat /
/// Keep browsing. The app's one celebratory screen.
class MatchMomentScreen extends StatelessWidget {
  const MatchMomentScreen({
    super.key,
    required this.state,
    required this.thread,
    required this.onStartChat,
  });

  final AppState state;
  final MatchThread thread;
  final void Function(MatchThread) onStartChat;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('You both waved! 🎉',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (state.me != null)
                    Avatar(profile: state.me!, size: 96, ring: true),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Icon(Icons.favorite,
                        color: context.tokens.accent, size: 32),
                  ),
                  Avatar(profile: thread.other, size: 96, ring: true),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'You and ${thread.other.displayName}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (thread.sharedTags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in thread.sharedTags)
                      TagChip(label: tag, shared: true),
                  ],
                ),
              ],
              const SizedBox(height: 40),
              FilledButton(
                onPressed: () => onStartChat(thread),
                child: const Text('Start chat'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style:
                    OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                onPressed: () {
                  state.clearPendingMatch();
                  Navigator.pop(context);
                },
                child: const Text('Keep browsing'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
