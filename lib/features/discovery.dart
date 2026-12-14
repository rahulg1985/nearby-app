import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/components.dart';
import '../widgets/motion.dart';
import 'profile_card.dart';

/// Signature discovery screen (§14.2): animated radar with distance-band
/// rings (angle decorative, never a real bearing), Radar/List toggle,
/// visibility pill pinned above the tab bar (§14.5).
class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen>
    with SingleTickerProviderStateMixin {
  bool _radarView = true;
  late final AnimationController _sweep;
  Timer? _countdownTick;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _countdownTick = Timer.periodic(
      const Duration(seconds: 20),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _sweep.dispose();
    _countdownTick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final rm = MediaQuery.of(context).disableAnimations;
    final people = state.nearby;
    final inRoom = people.where((p) => p.person.bleDetected).length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nearby', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(
              state.isVisible
                  ? '${people.length} people nearby'
                        '${inRoom > 0 ? ' · $inRoom in this room' : ''}'
                  : 'Turn visible to see who is around',
              style: TextStyle(
                fontSize: 13,
                color: context.tokens.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Filters',
            icon: const Icon(Icons.tune),
            onPressed: () => _showFilters(context),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: state.refreshNearby,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.radar),
                  label: Text('Radar'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.list),
                  label: Text('List'),
                ),
              ],
              selected: {_radarView},
              onSelectionChanged: (s) {
                HapticFeedback.selectionClick();
                setState(() => _radarView = s.first);
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: !state.isVisible
                ? _InvisibleState(onGoVisible: () => _showVisibility(context))
                : state.loadingNearby
                ? const _SkeletonList()
                : people.isEmpty
                ? _EmptyState(state: state)
                : AnimatedSwitcher(
                    duration: rm
                        ? const Duration(milliseconds: 120)
                        : const Duration(milliseconds: 380),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.97, end: 1.0).animate(anim),
                        child: child,
                      ),
                    ),
                    child: _radarView
                        ? _RadarView(
                            key: const ValueKey('radar'),
                            state: state,
                            sweep: rm ? null : _sweep,
                            onTapPerson: (p) =>
                                showProfileSheet(context, state, p),
                          )
                        : _ListView(
                            key: const ValueKey('list'),
                            state: state,
                            onTapPerson: (p) =>
                                showProfileSheet(context, state, p),
                          ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: VisibilityPill(
              isVisible: state.isVisible,
              ghostMode: state.ghostMode,
              remaining: state.visibilityRemaining,
              total: state.visibilityTotal,
              onTap: () => _showVisibility(context),
            ),
          ),
        ],
      ),
    );
  }

  void _showFilters(BuildContext context) {
    final state = widget.state;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filters', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text('MODE', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 8),
              SegmentedButton<MatchMode>(
                segments: const [
                  ButtonSegment(
                    value: MatchMode.network,
                    icon: Icon(Icons.work_outline),
                    label: Text('Network'),
                  ),
                  ButtonSegment(
                    value: MatchMode.social,
                    icon: Icon(Icons.people_outline),
                    label: Text('Social'),
                  ),
                ],
                selected: {state.modeFilter},
                onSelectionChanged: (s) {
                  state.setModeFilter(s.first);
                  setSheet(() {});
                },
              ),
              const SizedBox(height: 20),
              Text('RADIUS', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final km in [0.5, 1.0, 2.0, 5.0])
                    ChoiceChip(
                      label: Text(km < 1 ? '500 m' : '${km.toInt()} km'),
                      selected: state.radiusKm == km,
                      onSelected: (_) {
                        state.radiusKm = km;
                        state.refreshNearby();
                        setSheet(() {});
                      },
                    ),
                ],
              ),
              if (state.currentEvent != null) ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Event only: ${state.currentEvent!.name}'),
                  value: state.eventOnly,
                  onChanged: (on) {
                    state.eventOnly = on;
                    state.refreshNearby();
                    setSheet(() {});
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showVisibility(BuildContext context) {
    final state = widget.state;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                state.isVisible ? 'You are visible' : 'Go visible',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'People within ${state.radiusKm < 1 ? '500 m' : '${state.radiusKm.toInt()} km'} '
                'who are also visible can see your card. Your exact location '
                'is never shown, and visibility ends automatically. '
                'Battery: about 4% per hour while visible.',
                style: TextStyle(color: context.tokens.textSecondary),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in const [
                    Duration(minutes: 15),
                    Duration(hours: 1),
                    Duration(hours: 2),
                    Duration(hours: 4),
                  ])
                    ActionChip(
                      avatar: const Icon(Icons.timer_outlined, size: 18),
                      label: Text(
                        d.inMinutes < 60
                            ? '${d.inMinutes} min'
                            : '${d.inHours} hour${d.inHours > 1 ? 's' : ''}',
                      ),
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        await state.goVisible(d);
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ghost mode'),
                subtitle: const Text('Instantly invisible everywhere'),
                value: state.ghostMode,
                onChanged: (on) async {
                  HapticFeedback.selectionClick();
                  await state.setGhostMode(on);
                  setSheet(() {});
                },
              ),
              if (state.isVisible)
                OutlinedButton(
                  onPressed: () async {
                    await state.endVisibility();
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('End visibility now'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadarView extends StatelessWidget {
  const _RadarView({
    super.key,
    required this.state,
    required this.sweep,
    required this.onTapPerson,
  });

  final AppState state;
  final Animation<double>? sweep;
  final void Function(ScoredPerson) onTapPerson;

  /// 0..1 "ping" strength as the sonar sweep passes a person's angle.
  double _ping(double sweepTurns, double angleRad) {
    final sweepAngle = sweepTurns * math.pi * 2;
    var diff = (sweepAngle - angleRad) % (math.pi * 2);
    if (diff < 0) diff += math.pi * 2;
    // Wedge is 60° wide; strongest right at the leading edge.
    const wedge = math.pi / 3;
    if (diff > wedge) return 0;
    return 1 - diff / wedge;
  }

  @override
  Widget build(BuildContext context) {
    final people = state.nearby;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, constraints.maxHeight);
        final center = size / 2;

        Widget personWidget(ScoredPerson p, double ping) {
          final scale = 1 + 0.18 * ping;
          return Semantics(
            button: true,
            label:
                '${p.profile.displayName}, match score ${p.match.score}, '
                '${p.person.bleDetected ? 'in this room' : p.person.band.label}',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => onTapPerson(p),
              child: ArrivalSpring(
                key: ValueKey('arrive-${p.profile.id}'),
                child: Transform.scale(
                  scale: scale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.person.bleDetected)
                        PulseRing(
                          diameter: 44,
                          child: Avatar(
                            profile: p.profile,
                            size: 44,
                            ring: true,
                          ),
                        )
                      else
                        Avatar(profile: p.profile, size: 44),
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: context.tokens.accent,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: ping > 0.05
                              ? [
                                  BoxShadow(
                                    color: context.tokens.accent.withValues(
                                      alpha: 0.65 * ping,
                                    ),
                                    blurRadius: 12 * ping,
                                    spreadRadius: 2 * ping,
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          '${p.match.score}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        List<Widget> placed(double sweepTurns) {
          // Deterministic decorative angles (never real bearings).
          final out = <Widget>[];
          for (final p in people) {
            final ringRadius = size * (0.14 + p.person.band.ring * 0.085);
            final angle = (p.profile.id.hashCode.abs() % 360) * math.pi / 180;
            final dx = center + ringRadius * math.cos(angle);
            final dy = center + ringRadius * math.sin(angle);
            out.add(
              Positioned(
                left: dx - 28,
                top: dy - 28,
                child: personWidget(
                  p,
                  sweep == null ? 0 : _ping(sweepTurns, angle),
                ),
              ),
            );
          }
          return out;
        }

        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: sweep == null
                      ? CustomPaint(
                          painter: _RadarPainter(
                            sweepAngle: 0,
                            accent: context.tokens.accent,
                            ringColor: context.tokens.surfaceMuted,
                          ),
                        )
                      : AnimatedBuilder(
                          animation: sweep!,
                          builder: (context, _) => CustomPaint(
                            painter: _RadarPainter(
                              sweepAngle: sweep!.value * math.pi * 2,
                              accent: context.tokens.accent,
                              ringColor: context.tokens.surfaceMuted,
                            ),
                          ),
                        ),
                ),
                Center(
                  child: state.me == null
                      ? const SizedBox.shrink()
                      : PulseRing(
                          diameter: 52,
                          breathe: true,
                          period: const Duration(milliseconds: 2800),
                          child: Avatar(
                            profile: state.me!,
                            size: 52,
                            ring: true,
                          ),
                        ),
                ),
                if (sweep == null)
                  ...placed(0)
                else
                  AnimatedBuilder(
                    animation: sweep!,
                    builder: (context, _) =>
                        Stack(children: placed(sweep!.value)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.sweepAngle,
    required this.accent,
    required this.ringColor,
  });

  final double sweepAngle;
  final Color accent;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = size.width / 2;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ringColor;
    for (var i = 1; i <= 5; i++) {
      canvas.drawCircle(
        center,
        maxR * (0.14 + (i - 1) * 0.085) + 10,
        ringPaint,
      );
    }
    // Sonar sweep gradient.
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: sweepAngle,
        endAngle: sweepAngle + math.pi / 3,
        colors: [accent.withValues(alpha: 0.0), accent.withValues(alpha: 0.22)],
      ).createShader(Offset.zero & size);
    canvas.drawCircle(center, maxR, sweepPaint);
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.sweepAngle != sweepAngle;
}

class _ListView extends StatelessWidget {
  const _ListView({super.key, required this.state, required this.onTapPerson});
  final AppState state;
  final void Function(ScoredPerson) onTapPerson;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      itemCount: state.nearby.length,
      itemBuilder: (context, i) {
        final p = state.nearby[i];
        return StaggerEntrance(
          index: i,
          child: Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onTapPerson(p),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Avatar(
                      profile: p.profile,
                      size: 56,
                      ring: p.person.bleDetected,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  p.profile.displayName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (p.profile.verified) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.verified,
                                  size: 16,
                                  color: context.tokens.accent,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            p.profile.headline,
                            style: TextStyle(
                              color: context.tokens.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          BandPill(
                            band: p.person.band,
                            ble: p.person.bleDetected,
                          ),
                          if (p.profile.hasPrompt) ...[
                            const SizedBox(height: 4),
                            Text(
                              '"${p.profile.promptQuestion} '
                              '${p.profile.promptAnswer}"',
                              style: TextStyle(
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                                color: context.tokens.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          if (p.match.sharedTags.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              p.match.sharedTags.take(3).join(' • '),
                              style: TextStyle(
                                fontSize: 13,
                                color: context.tokens.accent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ScoreRing(score: p.match.score, size: 56),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InvisibleState extends StatelessWidget {
  const _InvisibleState({required this.onGoVisible});
  final VoidCallback onGoVisible;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.visibility_off_outlined,
              size: 56,
              color: context.tokens.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              "You're invisible",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Nobody can see you right now. Go visible for a set time to '
              'discover people around you — it switches off by itself.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onGoVisible,
              child: const Text('Go visible'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.radar, size: 56, color: context.tokens.textSecondary),
            const SizedBox(height: 16),
            Text(
              'Quiet here right now',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'No visible people in range. Widen your radius, or join an '
              'event where density is guaranteed.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () {
                state.radiusKm = 5;
                state.refreshNearby();
              },
              child: const Text('Widen radius to 5 km'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        itemCount: 4,
        itemBuilder: (context, _) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: context.tokens.surfaceMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 16,
                        width: 140,
                        color: context.tokens.surfaceMuted,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 12,
                        width: 200,
                        color: context.tokens.surfaceMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
