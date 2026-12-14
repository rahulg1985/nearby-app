import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/components.dart';
import '../widgets/motion.dart';

/// Profile card (§14.3): photo area, name + verified + band pill, headline,
/// match ring, shared-tag chips (the explanation), Wave button, and a quiet
/// overflow for block/report (FR-9).
void showProfileSheet(
  BuildContext context,
  AppState state,
  ScoredPerson scored,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => ProfileCardSheet(state: state, scored: scored),
  );
}

class ProfileCardSheet extends StatelessWidget {
  const ProfileCardSheet({
    super.key,
    required this.state,
    required this.scored,
  });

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
      builder: (context, _) => SingleChildScrollView(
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
            StaggerEntrance(
              index: 0,
              child: ProfilePhotoHeader(
                profile: profile,
                trailing: ScoreRing(score: scored.match.score, size: 64),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                BandPill(
                  band: scored.person.band,
                  ble: scored.person.bleDetected,
                ),
                const Spacer(),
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
                    PopupMenuItem(value: 'report', child: Text('Report')),
                    PopupMenuItem(value: 'block', child: Text('Block')),
                  ],
                ),
              ],
            ),
            if (profile.hasPrompt) ...[
              const SizedBox(height: 8),
              StaggerEntrance(
                index: 1,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.promptQuestion.toUpperCase(),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: context.tokens.accent),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          profile.promptAnswer,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
                color: context.tokens.accent,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < allTags.length; i++)
                  StaggerEntrance(
                    index: i,
                    child: TagChip(
                      label: allTags[i],
                      shared: shared.contains(allTags[i]),
                    ),
                  ),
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
                fontSize: 13,
                color: context.tokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReport(BuildContext context, AppState state, UserProfile profile) {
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
              'Report ${profile.displayName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Reports are reviewed within 24 hours.',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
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
                        content: Text('Thanks — report sent for review.'),
                      ),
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

/// The match moment (§14.4 + V2 celebration): avatars spring in from the
/// sides and converge, ring burst + violet confetti, shared-tag chips
/// stagger up, success haptic pattern. Reduce Motion: gentle fade only,
/// every control present and tappable from the first frame.
class MatchMomentScreen extends StatefulWidget {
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
  State<MatchMomentScreen> createState() => _MatchMomentScreenState();
}

class _MatchMomentScreenState extends State<MatchMomentScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();
  int _burst = 0;
  Timer? _hapticTimer;

  @override
  void initState() {
    super.initState();
    // Success pattern: heavy, then a light echo as the avatars meet.
    HapticFeedback.heavyImpact();
    _hapticTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted) {
        HapticFeedback.lightImpact();
        setState(() => _burst = 1);
      }
    });
  }

  @override
  void dispose() {
    _hapticTimer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thread = widget.thread;
    final still = reduceMotion(context);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: ConfettiOverlay()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AnimatedBuilder(
                          animation: _c,
                          builder: (context, child) {
                            final t = still
                                ? 1.0
                                : Curves.elasticOut.transform(
                                    (_c.value / 0.55).clamp(0.0, 1.0),
                                  );
                            return Transform.scale(
                              scale: 0.7 + 0.3 * t,
                              child: child,
                            );
                          },
                          child: Text(
                            'You both waved! 🎉',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displaySmall,
                          ),
                        ),
                        const SizedBox(height: 32),
                        AnimatedBuilder(
                          animation: _c,
                          builder: (context, _) {
                            final raw = (_c.value / 0.6).clamp(0.0, 1.0);
                            final t = still
                                ? 1.0
                                : Curves.easeOutBack.transform(raw);
                            final slide = (1 - t) * 90;
                            final heart = still
                                ? 1.0
                                : Curves.elasticOut.transform(
                                    ((_c.value - 0.35) / 0.5).clamp(0.0, 1.0),
                                  );
                            return Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                ParticleBurst(
                                  burstKey: _burst == 0 ? null : _burst,
                                  radius: 110,
                                  particles: 14,
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (widget.state.me != null)
                                      Transform.translate(
                                        offset: Offset(-slide, 0),
                                        child: Avatar(
                                          profile: widget.state.me!,
                                          size: 96,
                                          ring: true,
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Transform.scale(
                                        scale: math.max(0.0, heart),
                                        child: Icon(
                                          Icons.favorite,
                                          color: context.tokens.accent,
                                          size: 32,
                                        ),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: Offset(slide, 0),
                                      child: Avatar(
                                        profile: thread.other,
                                        size: 96,
                                        ring: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'You and ${thread.other.displayName}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (thread.other.hasPrompt) ...[
                          const SizedBox(height: 8),
                          Text(
                            '"${thread.other.promptQuestion} '
                            '${thread.other.promptAnswer}"',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.tokens.textSecondary,
                            ),
                          ),
                        ],
                        if (thread.sharedTags.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < thread.sharedTags.length; i++)
                                StaggerEntrance(
                                  index: i + 3,
                                  child: TagChip(
                                    label: thread.sharedTags[i],
                                    shared: true,
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 40),
                        FilledButton(
                          onPressed: () => widget.onStartChat(thread),
                          child: const Text('Start chat'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(44, 48),
                          ),
                          onPressed: () {
                            widget.state.clearPendingMatch();
                            Navigator.pop(context);
                          },
                          child: const Text('Keep browsing'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
