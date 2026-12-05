// lib/widgets/shared_widgets.dart  — v2
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/api_models.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';

// ── Pulsing Dot ────────────────────────────────────────────────────────────
class _PulseDot extends StatefulWidget {
  final Color color;
  final bool pulse;
  const _PulseDot({required this.color, required this.pulse});
  @override
  State<_PulseDot> createState() => _PulseDotState();
}
class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.7, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (!widget.pulse) return Container(width: 7, height: 7,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle));
    return ScaleTransition(scale: _scale,
      child: Container(width: 7, height: 7,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.5), blurRadius: 4, spreadRadius: 1)])));
  }
}

// ── Status Badge ───────────────────────────────────────────────────────────
class StatusBadge extends StatelessWidget {
  final DeviceStatus status;
  const StatusBadge(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final col = AppColors.forStatus(status);
    final bg  = AppColors.bgForStatus(status);
    final txt = AppColors.statusText(context, status);
    return Semantics(
      label: 'Status: ${statusLabel(status)}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _PulseDot(color: col, pulse: status == DeviceStatus.running),
          const SizedBox(width: 6),
          Text(statusLabel(status),
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: txt)),
        ]),
      ),
    );
  }
}

// ── Sensor Chip ────────────────────────────────────────────────────────────
class SensorChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const SensorChip({super.key, required this.icon, required this.label, this.color});
  @override
  Widget build(BuildContext context) {
    final base = color ?? AppColors.text3Of(context);
    final fg = AppColors.readable(context, base);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.sm, color: fg),
        const SizedBox(width: 4),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: fg))),
      ]),
    );
  }
}

// ── Section Header ─────────────────────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Row(children: [
      Expanded(child: Semantics(header: true, child: Text(title, style: AppText.label(context)))),
      if (trailing != null) trailing!,
    ]),
  );
}

// ── Last Updated Bar ───────────────────────────────────────────────────────
class LastUpdatedBar extends StatefulWidget {
  final DateTime? lastRefreshed;
  const LastUpdatedBar({super.key, this.lastRefreshed});
  @override
  State<LastUpdatedBar> createState() => _LastUpdatedBarState();
}
class _LastUpdatedBarState extends State<LastUpdatedBar> {
  late Timer _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }
  @override
  void dispose() { _timer.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Row(children: [
      Icon(Icons.sync_rounded, size: AppIconSize.sm, color: AppColors.text3Of(context)),
      const SizedBox(width: 6),
      Text(
        widget.lastRefreshed != null ? 'Updated ${timeAgo(widget.lastRefreshed)}' : 'Connecting…',
        style: AppText.caption(context),
      ),
    ]),
  );
}

// ── Animated Speedometer ───────────────────────────────────────────────────
class Speedometer extends StatefulWidget {
  final double speedKmh;
  final double size;
  const Speedometer({super.key, required this.speedKmh, this.size = 100});
  @override
  State<Speedometer> createState() => _SpeedometerState();
}
class _SpeedometerState extends State<Speedometer> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _anim;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _anim = Tween<double>(begin: 0, end: widget.speedKmh).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _ctrl.forward();
  }
  @override
  void didUpdateWidget(Speedometer old) {
    super.didUpdateWidget(old);
    if ((widget.speedKmh - old.speedKmh).abs() > 0.5) {
      _anim = Tween<double>(begin: _anim.value, end: widget.speedKmh).animate(
          CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
      _ctrl.forward(from: 0);
    }
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => CustomPaint(
        size: Size(widget.size, widget.size * 0.75),
        painter: _SpeedoPainter(_anim.value, isDark: isDark),
      ),
    );
  }
}
class _SpeedoPainter extends CustomPainter {
  final double speed;
  final bool isDark;
  _SpeedoPainter(this.speed, {this.isDark = false});
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2; final cy = size.height * 0.72;
    final r  = size.width * 0.38;
    const startAngle = math.pi * 0.75;
    const sweepAngle = math.pi * 1.5;
    canvas.drawArc(Rect.fromCircle(center: Offset(cx, cy), radius: r), startAngle, sweepAngle, false,
      Paint()..color = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0)..style = PaintingStyle.stroke..strokeWidth = 7..strokeCap = StrokeCap.round);
    final pct = (speed / 140).clamp(0.0, 1.0);
    final arcColor = speed > 100 ? AppColors.criticalRed : speed > 60 ? AppColors.warningAmber : AppColors.successGreen;
    canvas.drawArc(Rect.fromCircle(center: Offset(cx, cy), radius: r), startAngle, sweepAngle * pct, false,
      Paint()..color = arcColor..style = PaintingStyle.stroke..strokeWidth = 7..strokeCap = StrokeCap.round);
    final labelPaint = TextPainter(textDirection: TextDirection.ltr);
    for (final v in [0, 40, 80, 120]) {
      final angle = startAngle + sweepAngle * (v / 140);
      final tx = cx + (r + 13) * math.cos(angle);
      final ty = cy + (r + 13) * math.sin(angle);
      labelPaint..text = TextSpan(text: '$v', style: TextStyle(fontSize: AppType.min, color: isDark ? AppColors.text3Dark : AppColors.text3))..layout();
      labelPaint.paint(canvas, Offset(tx - labelPaint.width / 2, ty - labelPaint.height / 2));
    }
    final needleAngle = startAngle + sweepAngle * pct;
    canvas.drawLine(Offset(cx, cy),
      Offset(cx + r * 0.75 * math.cos(needleAngle), cy + r * 0.75 * math.sin(needleAngle)),
      Paint()..color = AppColors.criticalRed..strokeWidth = 2.5..strokeCap = StrokeCap.round);
    canvas.drawCircle(Offset(cx, cy), 5, Paint()..color = isDark ? Colors.white : const Color(0xFF1E293B));
    final sp = TextPainter(textDirection: TextDirection.ltr)
      ..text = TextSpan(text: '${speed.round()} km/h',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A)))
      ..layout();
    sp.paint(canvas, Offset(cx - sp.width / 2, cy + 10));
  }
  @override
  bool shouldRepaint(_SpeedoPainter old) => old.speed != speed || old.isDark != isDark;
}

// ── Shimmer Card ───────────────────────────────────────────────────────────
class ShimmerCard extends StatefulWidget {
  const ShimmerCard({super.key});
  @override
  State<ShimmerCard> createState() => _ShimmerCardState();
}
class _ShimmerCardState extends State<ShimmerCard> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
    _anim = Tween<double>(begin: -1, end: 2).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _anim,
    builder: (_, __) => Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: LinearGradient(
          begin: Alignment(_anim.value - 1, 0),
          end: Alignment(_anim.value, 0),
          colors: AppColors.isDark(context)
              ? const [AppColors.cardDark, AppColors.elevatedDark, AppColors.cardDark]
              : const [Color(0xFFE9EDF2), Color(0xFFF5F7FA), Color(0xFFE9EDF2)],
        ),
      ),
    ),
  );
}

// ── Empty State ────────────────────────────────────────────────────────────
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const EmptyState({super.key, required this.icon, required this.message});
  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: AppIconSize.hero, color: AppColors.text4Of(context)),
      const SizedBox(height: 16),
      Text(message, textAlign: TextAlign.center, style: AppText.body(context)),
    ]),
  );
}

// ── Stat Tile ──────────────────────────────────────────────────────────────
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  /// Optional tap target. When provided the tile becomes D-pad focusable as
  /// well as tappable.
  final VoidCallback? onTap;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardOf(context),
        border: Border.all(color: AppColors.borderOf(context)),
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Row(children: [
        Icon(icon, size: AppIconSize.md, color: AppColors.readable(context, color)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption(context)),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.text1Of(context))),
        ])),
      ]),
    );

    if (onTap == null) return body;
    return TvFocusable(
      onActivate: onTap,
      ringRadius: 14,
      child: body,
    );
  }
}
