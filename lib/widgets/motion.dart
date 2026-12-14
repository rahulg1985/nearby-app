import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// V2 motion layer. Every animation here softens under Reduce Motion
/// (MediaQuery.disableAnimations) but never hides or gates functionality —
/// content is always present and tappable, motion is decoration only.
bool reduceMotion(BuildContext context) =>
    MediaQuery.of(context).disableAnimations;

/// Fade + slide-up entrance with a per-index stagger (list cards, chips).
class StaggerEntrance extends StatelessWidget {
  const StaggerEntrance({
    super.key,
    required this.index,
    required this.child,
    this.step = const Duration(milliseconds: 40),
  });

  final int index;
  final Widget child;
  final Duration step;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    final delay = step * math.min(index, 10);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420) + delay,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        // Hold at 0 during this item's stagger delay, then animate.
        final total = 420 + delay.inMilliseconds;
        final start = delay.inMilliseconds / total;
        final local = ((t - start) / (1 - start)).clamp(0.0, 1.0);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - local)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Springy arrival (radar avatars): scale 0.6→1 elastic + fade.
class ArrivalSpring extends StatelessWidget {
  const ArrivalSpring({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
      ),
      child: child,
    );
  }
}

/// Expanding fading ring behind a child — BLE "in this room" pulse and the
/// breathing centre of the radar. Static ring under Reduce Motion.
class PulseRing extends StatefulWidget {
  const PulseRing({
    super.key,
    required this.child,
    required this.diameter,
    this.period = const Duration(milliseconds: 2200),
    this.breathe = false,
  });

  final Widget child;
  final double diameter;
  final Duration period;

  /// Breathing = gentle scale pulse instead of an expanding ring.
  final bool breathe;

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    final accent = context.tokens.accent;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        if (widget.breathe) {
          final s = 1 + 0.05 * math.sin(_c.value * math.pi * 2);
          return Transform.scale(scale: s, child: child);
        }
        final t = _c.value;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: widget.diameter * (1 + 0.55 * t),
              height: widget.diameter * (1 + 0.55 * t),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent.withValues(alpha: 0.45 * (1 - t)),
                  width: 2,
                ),
              ),
            ),
            child!,
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// One-shot particle burst (wave button, match ring burst). Replays when
/// [burstKey] changes. Renders nothing under Reduce Motion.
class ParticleBurst extends StatefulWidget {
  const ParticleBurst({
    super.key,
    required this.burstKey,
    this.radius = 44,
    this.particles = 10,
  });

  final Object? burstKey;
  final double radius;
  final int particles;

  @override
  State<ParticleBurst> createState() => _ParticleBurstState();
}

class _ParticleBurstState extends State<ParticleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );

  @override
  void didUpdateWidget(ParticleBurst old) {
    super.didUpdateWidget(old);
    if (old.burstKey != widget.burstKey && widget.burstKey != null) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.radius * 2),
          painter: _BurstPainter(
            t: Curves.easeOut.transform(_c.value),
            color: context.tokens.accent,
            particles: widget.particles,
          ),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.t,
    required this.color,
    required this.particles,
  });
  final double t;
  final Color color;
  final int particles;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    final paint = Paint()..color = color.withValues(alpha: 1 - t);
    for (var i = 0; i < particles; i++) {
      final angle = i / particles * math.pi * 2 + 0.35;
      final dist = size.width / 2 * t;
      final pos = center + Offset(math.cos(angle), math.sin(angle)) * dist;
      canvas.drawCircle(pos, 3.2 * (1 - t) + 0.8, paint);
    }
    // Expanding ring.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * (1 - t)
      ..color = color.withValues(alpha: 0.7 * (1 - t));
    canvas.drawCircle(center, size.width / 2 * t, ring);
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// Violet confetti rain for the match celebration. Hand-rolled, $0.
class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({super.key, this.pieces = 70});
  final int pieces;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(t: _c.value, pieces: widget.pieces),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.t, required this.pieces});
  final double t;
  final int pieces;

  static const _colors = [
    Color(0xFF7C5CFF),
    Color(0xFFB79CFF),
    Color(0xFF1F9D66),
    Color(0xFFE8A13A),
    Color(0xFF3A86FF),
    Color(0xFFFF7AC6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final rng = math.Random(7); // deterministic layout
    for (var i = 0; i < pieces; i++) {
      final x0 = rng.nextDouble();
      final delay = rng.nextDouble() * 0.35;
      final speed = 0.75 + rng.nextDouble() * 0.5;
      final sway = rng.nextDouble() * math.pi * 2;
      final w = 5 + rng.nextDouble() * 6;
      final color = _colors[i % _colors.length];
      final local = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final y = -20 + local * speed * (size.height + 40);
      final x = x0 * size.width + math.sin(sway + local * 6) * 18;
      final alpha = local > 0.85 ? (1 - local) / 0.15 : 1.0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(sway + local * 9);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.55),
          const Radius.circular(2),
        ),
        Paint()..color = color.withValues(alpha: alpha.clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Shimmer sweep over skeleton blocks. Static under Reduce Motion.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    final base = context.tokens.surfaceMuted;
    final highlight = Color.lerp(base, Colors.white, 0.22)!;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) {
          final x = -rect.width + _c.value * rect.width * 3;
          return LinearGradient(
            colors: [base, highlight, base],
            stops: const [0.35, 0.5, 0.65],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            transform: _SlideGradient(x / rect.width),
          ).createShader(rect);
        },
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.fraction);
  final double fraction;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * fraction, 0, 0);
}
