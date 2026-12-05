// lib/screens/vehicles_screen.dart — v5 (design system)
// Search, status filters (same six statuses as the dashboard), vehicle cards.
// Tapping a card opens VehicleDetailScreen.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../models/api_models.dart';
import '../utils/theme.dart';
import '../utils/external_maps.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';
import '../widgets/shared_widgets.dart' show StatusBadge;
import 'vehicle_detail_screen.dart';

class VehiclesScreen extends StatefulWidget {
  final DeviceStatus? initialFilter;
  final bool showBackButton;
  const VehiclesScreen({super.key, this.initialFilter, this.showBackButton = false});
  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> with AutomaticKeepAliveClientMixin {
  @override bool get wantKeepAlive => true;

  final _searchCtrl = TextEditingController();
  String _query = '';
  DeviceStatus? _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = context.watch<AppState>();
    final counts = state.statusCounts;
    final q = _query.trim().toLowerCase();
    final filtered = state.devices.where((d) {
      if (_filter != null && state.statusFor(d) != _filter) return false;
      if (q.isNotEmpty &&
          !d.name.toLowerCase().contains(q) &&
          !d.uniqueId.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(bottom: false, child: Column(children: [
          // Header
          Padding(
            padding: EdgeInsets.fromLTRB(widget.showBackButton ? 8 : 20, 12, 12, 0),
            child: Row(children: [
              if (widget.showBackButton) ...[
                const AppBackButton(),
                const SizedBox(width: 4),
              ],
              Expanded(child: Semantics(
                header: true,
                child: Text('Vehicles', style: AppText.numberLg(context)),
              )),
              // Pull-to-refresh is unreachable with a D-pad, so TV gets an
              // explicit control (zero-width elsewhere).
              if (state.isLoading)
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: SizedBox(
                    width: AppIconSize.md, height: AppIconSize.md,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.electricBlue),
                  ),
                )
              else
                TvRefreshButton(onRefresh: state.refresh),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: AppSearchField(
              controller: _searchCtrl,
              hint: 'Search by name or ID',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          // Filter chips: All + the six statuses
          SizedBox(
            height: kMinTapTarget + 4,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('All', null, state.devices.length),
                for (final st in kStatusOrder)
                  _chip(statusLabel(st), st, counts[st] ?? 0),
              ],
            ),
          ),

          // List
          Expanded(child: state.isLoading && state.devices.isEmpty
            ? const SkeletonList(count: 5, itemHeight: 150)
            : filtered.isEmpty
              ? _empty(state)
              : RefreshIndicator(
                  onRefresh: state.refresh,
                  color: AppColors.electricBlue,
                  backgroundColor: AppColors.cardOf(context),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final d = filtered[i];
                      return _VehicleCard(
                        device: d, pos: state.posFor(d.id), status: state.statusFor(d),
                        onTap: () => Navigator.push(ctx, MaterialPageRoute(
                          builder: (_) => VehicleDetailScreen(device: d))),
                      );
                    },
                  ),
                ),
          ),
        ])),
      ),
    );
  }

  Widget _empty(AppState state) {
    final noDevices = state.devices.isEmpty;
    final filtering = _filter != null || _query.trim().isNotEmpty;
    return ListView(
      // Scrollable so pull-to-refresh still works on the empty state.
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 64),
        GlassEmptyState(
          icon: noDevices ? Icons.directions_car_outlined : Icons.search_off_rounded,
          title: noDevices ? 'No vehicles yet' : 'No vehicles match',
          subtitle: noDevices
              ? 'Vehicles assigned to your account will appear here.'
              : 'Try a different search or status filter.',
          actionLabel: !noDevices && filtering ? 'Clear filters' : null,
          onAction: !noDevices && filtering
              ? () => setState(() { _filter = null; _query = ''; _searchCtrl.clear(); })
              : null,
        ),
      ],
    );
  }

  Widget _chip(String label, DeviceStatus? status, int count) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: FilterChipPill(
      label: label,
      count: count,
      selected: _filter == status,
      color: status == null ? null : AppColors.forStatus(status),
      onTap: () => setState(() => _filter = status),
    ),
  );
}

// ── Vehicle card ──────────────────────────────────────────────────────────
class _VehicleCard extends StatelessWidget {
  final Device device;
  final Position? pos;
  final DeviceStatus status;
  final VoidCallback onTap;
  const _VehicleCard({required this.device, required this.pos, required this.status, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final col  = AppColors.forStatus(status);
    final hasLoc = pos != null;
    final ign = pos?.ignition;
    final blocked = pos?.blocked;
    final lastSeen = pos?.serverTime ?? pos?.fixTime ?? device.lastUpdate;
    final accent = AppColors.readable(context, AppColors.electricBlue);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(color: col.withValues(alpha: 0.16), shape: BoxShape.circle),
                child: Icon(Icons.directions_car_rounded, color: AppColors.readable(context, col), size: AppIconSize.lg)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(device.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheading(context)),
                Text(device.model ?? device.uniqueId, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption(context)),
              ])),
              const SizedBox(width: 8),
              StatusBadge(status),
            ]),
          ),

          // Location strip
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Semantics(
              button: hasLoc,
              label: hasLoc ? 'Open ${device.name} location in maps' : 'Location unavailable',
              excludeSemantics: true,
              child: TvFocusable(
                ringRadius: AppRadius.small,
                enabled: hasLoc,
                onActivate: hasLoc
                    ? () => openInGoogleMaps(context, pos!.latitude, pos!.longitude, label: device.name)
                    : null,
                child: Container(
                  constraints: const BoxConstraints(minHeight: kMinTapTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.insetChip(context),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: Row(children: [
                    Icon(Icons.location_on_rounded, size: AppIconSize.md,
                      color: hasLoc ? accent : AppColors.text4Of(context)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      hasLoc
                        ? (pos!.address ?? '${pos!.latitude.toStringAsFixed(5)}, ${pos!.longitude.toStringAsFixed(5)}')
                        : 'No location reported',
                      style: TextStyle(
                        fontSize: AppType.secondary, fontWeight: FontWeight.w500,
                        color: hasLoc ? accent : AppColors.text3Of(context)),
                      maxLines: 2, overflow: TextOverflow.ellipsis)),
                    if (hasLoc) Icon(Icons.open_in_new_rounded, size: AppIconSize.sm, color: accent),
                  ]),
                ),
              ),
            ),
          ),

          // Telemetry row — unknown values show an em dash, never a guess.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _SensorPill(Icons.speed_rounded, hasLoc ? '${pos!.speedKmh.round()} km/h' : kNoValue),
              _SensorPill(Icons.vpn_key_rounded,
                ign == null ? kNoValue : (ign ? 'ON' : 'OFF'),
                color: ign == true ? AppColors.successGreen : null),
              if (blocked != null)
                _SensorPill(blocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                  blocked ? 'Immobilized' : 'Free',
                  color: blocked ? AppColors.criticalRed : null),
              _SensorPill(Icons.access_time_rounded,
                lastSeen == null ? 'Never reported' : timeAgo(lastSeen)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _SensorPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const _SensorPill(this.icon, this.label, {this.color});
  @override
  Widget build(BuildContext context) {
    final fg = color == null ? AppColors.text3Of(context) : AppColors.readable(context, color!);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: AppIconSize.sm, color: fg),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: fg)),
    ]);
  }
}
