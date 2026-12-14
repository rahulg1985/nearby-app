import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'motion.dart';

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
  const Avatar({
    super.key,
    required this.profile,
    this.size = 48,
    this.ring = false,
  });

  final UserProfile profile;
  final double size;
  final bool ring;

  ImageProvider? get _photo {
    final b64 = profile.photoBase64;
    if (b64 != null && b64.isNotEmpty) {
      try {
        return MemoryImage(base64Decode(b64));
      } catch (_) {
        return null;
      }
    }
    final url = profile.photoUrl;
    if (url != null && url.startsWith('http')) return NetworkImage(url);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final color =
        _avatarColors[profile.id.hashCode.abs() % _avatarColors.length];
    final photo = _photo;
    return Semantics(
      label: profile.displayName,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: photo == null
              ? LinearGradient(
                  colors: [color, color.withValues(alpha: 0.65)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          image: photo == null
              ? null
              : DecorationImage(image: photo, fit: BoxFit.cover),
          border: ring
              ? Border.all(color: context.tokens.accent, width: 2.5)
              : Border.all(
                  color: Theme.of(context).colorScheme.surface,
                  width: 2,
                ),
        ),
        alignment: Alignment.center,
        child: photo == null
            ? Text(
                profile.initials,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.36,
                ),
              )
            : null,
      ),
    );
  }
}

/// Photo-forward profile header (V2): full-bleed photo when present,
/// otherwise a generated gradient placeholder with oversized initials —
/// never a stock photo. Name/headline sit on a bottom scrim.
class ProfilePhotoHeader extends StatelessWidget {
  const ProfilePhotoHeader({
    super.key,
    required this.profile,
    this.height = 210,
    this.trailing,
  });

  final UserProfile profile;
  final double height;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color =
        _avatarColors[profile.id.hashCode.abs() % _avatarColors.length];
    final avatar = Avatar(profile: profile, size: height);
    final hasPhoto = profile.hasPhoto;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              // Reuse Avatar's photo decoding, squared off by the clip.
              FittedBox(fit: BoxFit.cover, child: avatar)
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color,
                      Color.lerp(color, context.tokens.accent, 0.55)!,
                      color.withValues(alpha: 0.6),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Text(
                    profile.initials,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontWeight: FontWeight.w800,
                      fontSize: height * 0.42,
                    ),
                  ),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Colors.black54],
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                profile.displayName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (profile.verified) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified,
                                size: 20,
                                color: Colors.white,
                              ),
                            ],
                          ],
                        ),
                        if (profile.headline.isNotEmpty)
                          Text(
                            profile.headline,
                            style: const TextStyle(color: Colors.white70),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ],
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
                  Text(
                    '$score',
                    style: TextStyle(
                      fontSize: size * 0.3,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                  Text(
                    'match',
                    style: TextStyle(
                      fontSize: size * 0.15,
                      color: context.tokens.textSecondary,
                      height: 1.1,
                    ),
                  ),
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
      rect.deflate(3),
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      paint,
    );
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
      backgroundColor: shared
          ? accent.withValues(alpha: 0.16)
          : context.tokens.surfaceMuted,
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
            Icon(
              ble ? Icons.bluetooth : Icons.place_outlined,
              size: 14,
              color: ble ? accent : context.tokens.textSecondary,
            ),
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

/// Wave button with spring morph + particle burst (V2):
/// Wave 👋 → Waved ✓ (48 h expiry), medium haptic on tap.
class WaveButton extends StatefulWidget {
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
  State<WaveButton> createState() => _WaveButtonState();
}

class _WaveButtonState extends State<WaveButton> {
  int _burst = 0;

  @override
  Widget build(BuildContext context) {
    final waved = widget.state == WaveState.sent;
    final matched = widget.state == WaveState.matched;
    final label = matched ? 'Matched ✓' : (waved ? 'Waved ✓' : 'Wave 👋');
    final button = AnimatedSwitcher(
      duration: reduceMotion(context)
          ? const Duration(milliseconds: 120)
          : const Duration(milliseconds: 420),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween(
          begin: 0.8,
          end: 1.0,
        ).animate(CurvedAnimation(parent: anim, curve: Curves.elasticOut)),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: waved || matched
          ? OutlinedButton(
              key: ValueKey(label),
              onPressed: null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 48),
                foregroundColor: context.tokens.accent,
                side: BorderSide(color: context.tokens.accent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(label),
            )
          : FilledButton(
              key: ValueKey(label),
              onPressed: () {
                HapticFeedback.mediumImpact();
                setState(() => _burst++);
                widget.onWave();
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
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          widget.expanded
              ? SizedBox(width: double.infinity, child: button)
              : button,
          ParticleBurst(burstKey: _burst == 0 ? null : _burst, radius: 52),
        ],
      ),
    );
  }
}

/// The trust control (§14.5): always visible above the tab bar on discovery.
/// V2: breathing glow while visible + countdown ring around the eye icon.
class VisibilityPill extends StatefulWidget {
  const VisibilityPill({
    super.key,
    required this.isVisible,
    required this.ghostMode,
    required this.remaining,
    required this.onTap,
    this.total,
  });

  final bool isVisible;
  final bool ghostMode;
  final Duration? remaining;

  /// Total visibility window chosen, for the countdown ring fraction.
  final Duration? total;
  final VoidCallback onTap;

  @override
  State<VisibilityPill> createState() => _VisibilityPillState();
}

class _VisibilityPillState extends State<VisibilityPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  String get _label {
    if (widget.ghostMode) return 'Ghost mode — invisible to everyone';
    if (!widget.isVisible) return "You're invisible — tap to be seen nearby";
    final r = widget.remaining ?? Duration.zero;
    final h = r.inHours;
    final m = r.inMinutes.remainder(60);
    final left = h > 0 ? '${h}h ${m}m left' : '${m}m left';
    return 'Visible · $left';
  }

  double get _fraction {
    final total = widget.total;
    final remaining = widget.remaining;
    if (total == null || remaining == null || total.inSeconds == 0) {
      return 1;
    }
    return (remaining.inSeconds / total.inSeconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.tokens.accent;
    final isVisible = widget.isVisible;
    final still = reduceMotion(context) || !isVisible;
    return Semantics(
      button: true,
      label: '$_label. Tap to change visibility.',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onTap();
          },
          borderRadius: BorderRadius.circular(999),
          child: AnimatedBuilder(
            animation: _breathe,
            builder: (context, child) {
              final glow = still ? 0.35 : 0.22 + 0.3 * _breathe.value;
              return Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isVisible
                      ? accent.withValues(alpha: 0.18)
                      : context.tokens.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isVisible ? accent : context.tokens.surfaceMuted,
                  ),
                  boxShadow: isVisible
                      ? [
                          BoxShadow(
                            color: accent.withValues(alpha: glow),
                            blurRadius: still ? 18 : 14 + 10 * _breathe.value,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: child,
              );
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (isVisible)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: _fraction, end: _fraction),
                          duration: const Duration(milliseconds: 600),
                          builder: (context, v, _) => CircularProgressIndicator(
                            value: v,
                            strokeWidth: 2.5,
                            color: accent,
                            backgroundColor: accent.withValues(alpha: 0.2),
                          ),
                        ),
                      Icon(
                        isVisible ? Icons.visibility : Icons.visibility_off,
                        size: 18,
                        color: isVisible
                            ? accent
                            : context.tokens.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      _label,
                      key: ValueKey(_label),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isVisible
                            ? accent
                            : context.tokens.textSecondary,
                      ),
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
