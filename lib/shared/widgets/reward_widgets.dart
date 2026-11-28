import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Turns a badge's icon *name* (from core code) into a Flutter icon.
IconData achievementIcon(String name) => switch (name) {
  'flag' => Icons.flag,
  'trophy' => Icons.emoji_events,
  'repeat' => Icons.repeat,
  'explore' => Icons.explore,
  'school' => Icons.school,
  'bolt' => Icons.bolt,
  'fire' => Icons.local_fire_department,
  'calendar' => Icons.calendar_month,
  'savings' => Icons.savings,
  _ => Icons.military_tech,
};

/// A round gold coin.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(colors: [Color(0xFFFFD54F), AppTheme.coin]),
      border: Border.all(color: const Color(0xFFB45309), width: size / 14),
    ),
    alignment: Alignment.center,
    child: Text(
      '₹',
      style: TextStyle(fontSize: size * 0.55, fontWeight: FontWeight.w900, color: const Color(0xFF78350F), height: 1),
    ),
  );
}

/// A number that counts up smoothly whenever it changes (e.g. coins 120 → 166).
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({super.key, required this.value, this.style, this.prefix = '', this.duration});

  final int value;
  final TextStyle? style;
  final String prefix;
  final Duration? duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.toDouble()),
    duration: duration ?? const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => Text('$prefix${v.round()}', style: style),
  );
}

/// A coin with the player's coin count, in a pill. Used in app bars.
class CoinPill extends StatelessWidget {
  const CoinPill({super.key, required this.coins, this.onTap});

  final int coins;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$coins coins',
      button: onTap != null,
      child: Material(
        color: scheme.tertiaryContainer,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CoinIcon(size: 22),
                const SizedBox(width: 6),
                AnimatedCount(
                  value: coins,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: scheme.onTertiaryContainer),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A burst of confetti that plays once (for wins, level-ups and badges).
/// Purely decorative, so screen readers skip it.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.pieces = 40, this.duration = const Duration(milliseconds: 1800)});

  final int pieces;
  final Duration duration;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration)..forward();

  // UI-only randomness for where the confetti flies (not game logic).
  late final List<_Piece> _pieces = () {
    final r = math.Random();
    return [
      for (var i = 0; i < widget.pieces; i++)
        _Piece(
          angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 0.9,
          speed: 0.6 + r.nextDouble() * 0.7,
          spin: (r.nextDouble() - 0.5) * 12,
          colorIndex: r.nextInt(5),
          size: 6 + r.nextDouble() * 6,
        ),
    ];
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = [scheme.primary, scheme.tertiary, AppTheme.coin, scheme.secondary, AppTheme.win];
    return ExcludeSemantics(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) =>
              CustomPaint(painter: _ConfettiPainter(_pieces, _c.value, colors), size: Size.infinite),
        ),
      ),
    );
  }
}

class _Piece {
  const _Piece({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.colorIndex,
    required this.size,
  });

  final double angle;
  final double speed;
  final double spin;
  final int colorIndex;
  final double size;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t, this.colors);

  final List<_Piece> pieces;
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final origin = Offset(size.width / 2, size.height * 0.35);
    final reach = size.shortestSide * 0.9;
    for (final p in pieces) {
      // Thrown outwards, then pulled down by "gravity" (the t² term).
      final dx = math.cos(p.angle) * p.speed * reach * t;
      final dy = math.sin(p.angle) * p.speed * reach * t + 0.9 * reach * t * t;
      final paint = Paint()..color = colors[p.colorIndex].withValues(alpha: 1 - t);
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(p.spin * t);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
