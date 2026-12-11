import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';

/// Component library (§14.9): ScoreRing, TagChip, BandPill, WaveButton,
/// VisibilityPill, Avatar. All targets ≥44pt, all labelled for VoiceOver.

const _avatarColors = [
  Color(0xFF7C5CFF),
  Color(0xFF1F9D66),
  Color(0xFFE8A13A),
  Color(0xFF3A86FF),
  Color(0xFFD64545),
  Color(0xFF00A6A6),
];

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.profile, this.size = 48, this.ring = false});

  final UserProfile profile;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final color =
        _avatarColors[profile.id.hashCode.abs() % _avatarColors.length];
    return Semantics(
      label: profile.displayName,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [color, color.withValues(alpha: 0.65)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: ring
              ? Border.all(color: context.tokens.accent, width: 2.5)
              : Border.all(
                  color: Theme.of(context).colorScheme.surface, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          profile.initials,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.36,
          ),
        ),
      ),
    );
  }
}

/// Animated match-score ring; ring + number together, never colour alone
/// (§14.3, §14.8).
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 64});

  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Match score $score out of 100',
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: score / 100),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOut,
          builder: (context, value, _) => Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _RingPainter(
                  value: value,
                  color: context.tokens.accent,
                  track: context.tokens.surfaceMuted,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$score',
                      style: TextStyle(
                          fontSize: size * 0.3,
                          fontWeight: FontWeight.w800,
                          height: 1)),
                  Text('match',
                      style: TextStyle(
                          fontSize: size * 0.15,
                          color: context.tokens.textSecondary,
                          height: 1.1)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.track});
  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    paint.color = track;
    canvas.drawArc(rect.deflate(3), 0, math.pi * 2, false, paint);
    paint.color = color;
    canvas.drawArc(
        rect.deflate(3), -math.pi / 2, math.pi * 2 * value, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.label, this.shared = false});

  final String label;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final accent = context.tokens.accent;
    return Chip(
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: shared ? FontWeight.w600 : FontWeight.w400,
        color: shared ? accent : context.tokens.textSecondary,
      ),
      backgroundColor:
          shared ? accent.withValues(alpha: 0.16) : context.tokens.surfaceMuted,
      visualDensity: VisualDensity.compact,
    );
  }
}

class BandPill extends StatelessWidget {
  const BandPill({super.key, required this.band, this.ble = false});

  final DistanceBand band;
  final bool ble;

  @override
  Widget build(BuildContext context) {
    final accent = context.tokens.accent;
    return Semantics(
      label: ble ? 'In this room, detected by Bluetooth' : band.label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: ble
              ? accent.withValues(alpha: 0.2)
              : context.tokens.surfaceMuted,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ble ? Icons.bluetooth : Icons.place_outlined,
                size: 14, color: ble ? accent : context.tokens.textSecondary),
            const SizedBox(width: 4),
            Text(
              ble ? 'In this room' : band.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ble ? accent : context.tokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wave button with spring morph (§14.4): Wave → Waved ✓ (48 h expiry).
class WaveButton extends StatelessWidget {
  const WaveButton({
    super.key,
    required this.state,
    required this.onWave,
    this.expanded = false,
  });

  final WaveState state;
  final VoidCallback onWave;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final waved = state == WaveState.sent;
    final matched = state == WaveState.matched;
    final label = matched ? 'Matched ✓' : (waved ? 'Waved ✓' : 'Wave 👋');
    final button = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, anim) =>
          ScaleTransition(scale: anim, child: child),
      child: waved || matched
          ? OutlinedButton(
              key: ValueKey(label),
              onPressed: null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 48),
                foregroundColor: context.tokens.accent,
                side: BorderSide(color: context.tokens.accent),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(label),
            )
          : FilledButton(
              key: ValueKey(label),
              onPressed: () {
                HapticFeedback.lightImpact();
                onWave();
              },
              child: Text(label),
            ),
    );
    return Semantics(
      button: true,
      label: waved
          ? 'Waved, expires in 2 days'
          : matched
              ? 'Matched'
              : 'Wave',
      child: expanded ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}

/// The trust control (§14.5): always visible above the tab bar on discovery.
class VisibilityPill extends StatelessWidget {
  const VisibilityPill({
    super.key,
    required this.isVisible,
    required this.ghostMode,
    required this.remaining,
    required this.onTap,
  });

  final bool isVisible;
  final bool ghostMode;
  final Duration? remaining;
  final VoidCallback onTap;

  String get _label {
    if (ghostMode) return 'Ghost mode — invisible to everyone';
    if (!isVisible) return "You're invisible — tap to be seen nearby";
    final r = remaining ?? Duration.zero;
    final h = r.inHours;
    final m = r.inMinutes.remainder(60);
    final left = h > 0 ? '${h}h ${m}m left' : '${m}m left';
    return 'Visible · $left';
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.tokens.accent;
    return Semantics(
      button: true,
      label: '$_label. Tap to change visibility.',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isVisible
                  ? accent.withValues(alpha: 0.18)
                  : context.tokens.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: isVisible
                      ? accent
                      : context.tokens.surfaceMuted),
              boxShadow: isVisible
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.35),
                        blurRadius: 18,
                        spreadRadius: 1,
                      )
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isVisible ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                  color: isVisible ? accent : context.tokens.textSecondary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isVisible
                          ? accent
                          : context.tokens.textSecondary,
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
}
