// lib/screens/dashboard_screen.dart — v7 (design system; six-status summary)
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../models/api_models.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';
import '../widgets/shared_widgets.dart' show EmptyState;
import 'vehicles_screen.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback? onSeeAllAlerts;
  final VoidCallback? onSeeMap;
  const DashboardScreen({super.key, this.onSeeAllAlerts, this.onSeeMap});

  static IconData _iconFor(DeviceStatus s) {
    switch (s) {
      case DeviceStatus.running: return Icons.navigation_rounded;
      case DeviceStatus.idle:    return Icons.hourglass_empty_rounded;
      case DeviceStatus.stopped: return Icons.stop_circle_rounded;
      case DeviceStatus.offline: return Icons.cloud_off_rounded;
      case DeviceStatus.nodata:  return Icons.help_outline_rounded;
      case DeviceStatus.expired: return Icons.event_busy_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state  = context.watch<AppState>();
    final sess   = state.session;
    final counts = state.statusCounts;
    final total  = state.devices.length;
    int c(DeviceStatus s) => counts[s] ?? 0;
    final connected = c(DeviceStatus.running) + c(DeviceStatus.idle) + c(DeviceStatus.stopped);
    final notReporting = total - connected;
    final overspeed = state.overspeedToday;
    final criticalAlerts = state.criticalEventCount;
    final totalAlerts = state.events.length;
    final recent = state.events.take(5).toList();

    final now = DateTime.now();
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final dayStr = '${days[now.weekday-1]}, ${months[now.month-1]} ${now.day}';

    void goToVehicles(DeviceStatus? filter) {
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => VehiclesScreen(initialFilter: filter, showBackButton: true)));
    }

    final live = state.wsConnected;
    final liveColor = live ? AppColors.successGreen : AppColors.warningAmber;

    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: state.refresh,
          color: AppColors.electricBlue,
          backgroundColor: AppColors.cardOf(context),
          child: LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= AppBreakpoints.compact ? 3 : 2;
            const gap = 12.0;
            final tileW = (box.maxWidth - 32 - gap * (cols - 1)) / cols;
            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
              // ── Header ──
              SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(dayStr, style: AppText.caption(context)),
                      Semantics(
                        label: live ? 'Live updates connected' : 'Live updates unavailable, polling',
                        excludeSemantics: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: liveColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(width: 6, height: 6,
                              decoration: BoxDecoration(color: liveColor, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Text(live ? 'Live' : 'Polling',
                              style: TextStyle(
                                fontSize: AppType.min, fontWeight: FontWeight.w700,
                                color: AppColors.readable(context, liveColor))),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text('Hello, ${sess?.name ?? "there"}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.numberLg(context)),
                  ])),
                  TvRefreshButton(onRefresh: state.refresh),
                ]),
              )),

              if (total == 0)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: state.isLoading
                    ? const Padding(padding: EdgeInsets.only(top: 16), child: SizedBox(height: 400, child: SkeletonList(count: 4)))
                    : const EmptyState(icon: Icons.directions_car_outlined, message: 'No vehicles on this account yet'),
                )
              else ...[
                // ── Fleet summary ──
                SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: GlassCard(
                    radius: AppRadius.cardLg,
                    padding: const EdgeInsets.all(20),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('TOTAL FLEET', style: AppText.label(context)),
                        const SizedBox(height: 6),
                        Text('$total', style: AppText.numberXl(context)),
                        const SizedBox(height: 12),
                        Wrap(spacing: 16, runSpacing: 4, children: [
                          _Legend(color: AppColors.successGreen, text: '$connected reporting'),
                          _Legend(color: AppColors.offline, text: '$notReporting not reporting'),
                        ]),
                      ])),
                      const SizedBox(width: 12),
                      Semantics(
                        button: true,
                        label: 'Fleet status chart, show all vehicles',
                        excludeSemantics: true,
                        child: TvFocusable(
                          onActivate: () => goToVehicles(null),
                          ringRadius: 44,
                          child: _FleetDonut(counts: counts, total: total, size: 96),
                        ),
                      ),
                    ]),
                  ),
                )),

                // ── Status grid (all six statuses, same set as the Vehicles filters) ──
                _SectionHeader(title: 'Fleet status', actionLabel: 'See map', onAction: onSeeMap),
                SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(spacing: gap, runSpacing: gap, children: [
                    for (final st in kStatusOrder)
                      SizedBox(
                        width: tileW,
                        child: StatCard(
                          value: '${c(st)}',
                          label: statusLabel(st),
                          icon: _iconFor(st),
                          color: AppColors.forStatus(st),
                          onTap: () => goToVehicles(st),
                        ),
                      ),
                  ]),
                )),

                // ── Alert summary ──
                _SectionHeader(title: 'Alert activity', actionLabel: 'See alerts', onAction: onSeeAllAlerts),
                SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                    child: IntrinsicHeight(child: Row(children: [
                      Expanded(child: _ActivityStat(label: 'Total', value: '$totalAlerts', color: AppColors.text1Of(context))),
                      VerticalDivider(width: 1, color: AppColors.dividerOf(context)),
                      Expanded(child: _ActivityStat(label: 'Overspeed', value: '$overspeed',
                        color: overspeed > 0 ? AppColors.readable(context, AppColors.warningAmber) : AppColors.text1Of(context))),
                      VerticalDivider(width: 1, color: AppColors.dividerOf(context)),
                      Expanded(child: _ActivityStat(label: 'Critical', value: '$criticalAlerts',
                        color: criticalAlerts > 0 ? AppColors.readable(context, AppColors.criticalRed) : AppColors.text1Of(context))),
                    ])),
                  ),
                )),

                // ── Recent alerts ──
                _SectionHeader(title: 'Recent alerts', actionLabel: 'See all', onAction: onSeeAllAlerts),
                if (recent.isEmpty)
                  const SliverToBoxAdapter(child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(icon: Icons.notifications_none_rounded, message: 'No recent alerts'),
                  ))
                else
                  SliverList(delegate: SliverChildBuilderDelegate((ctx, i) {
                    final e = recent[i];
                    final dev = state.devices.where((d) => d.id == e.deviceId);
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: AlertCard(
                        event: e,
                        deviceName: dev.isEmpty ? 'Unknown vehicle' : dev.first.name,
                        onTap: () => onSeeAllAlerts?.call(),
                      ),
                    );
                  }, childCount: recent.length)),

                const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
              ],
            ]);
          }),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend({required this.color, required this.text});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 6),
    Flexible(child: Text(text, style: AppText.secondary(context))),
  ]);
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String actionLabel;
  final VoidCallback? onAction;
  const _SectionHeader({required this.title, required this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(child: Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
    child: Row(children: [
      Expanded(child: Semantics(header: true, child: Text(title, style: AppText.title(context)))),
      TextButton(onPressed: onAction, child: Text(actionLabel)),
    ]),
  ));
}

class _ActivityStat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _ActivityStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $value',
    excludeSemantics: true,
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(label, style: AppText.caption(context)),
      const SizedBox(height: 4),
      Text(value, style: AppText.numberLg(context).copyWith(color: color)),
    ]),
  );
}

/// Donut chart showing the fleet's status breakdown at a glance
class _FleetDonut extends StatelessWidget {
  final Map<DeviceStatus, int> counts;
  final int total;
  final double size;
  const _FleetDonut({required this.counts, required this.total, required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size, height: size,
      child: CustomPaint(
        painter: _DonutPainter(
          segments: total == 0 ? [] : [
            for (final st in kStatusOrder)
              _DonutSeg((counts[st] ?? 0) / total, AppColors.forStatus(st)),
          ],
          trackColor: AppColors.text4Of(context).withValues(alpha: 0.14),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$total', style: TextStyle(
                fontSize: AppType.h3, fontWeight: FontWeight.w700, color: AppColors.text1Of(context))),
              Text('ALL', style: TextStyle(
                fontSize: AppType.min, fontWeight: FontWeight.w600, color: AppColors.text3Of(context), letterSpacing: 0.6)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DonutSeg {
  final double fraction;
  final Color color;
  _DonutSeg(this.fraction, this.color);
}

class _DonutPainter extends CustomPainter {
  final List<_DonutSeg> segments;
  final Color trackColor;
  _DonutPainter({required this.segments, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 12) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const strokeWidth = 9.0;

    canvas.drawArc(rect, 0, 2 * math.pi, false,
      Paint()..color = trackColor..style = PaintingStyle.stroke..strokeWidth = strokeWidth);

    double start = -math.pi / 2;
    for (final seg in segments) {
      if (seg.fraction <= 0) continue;
      final sweep = 2 * math.pi * seg.fraction;
      canvas.drawArc(rect, start, sweep - 0.04, false,
        Paint()
          ..color = seg.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.segments != segments || oldDelegate.trackColor != trackColor;
}
