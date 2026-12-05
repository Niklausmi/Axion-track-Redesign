// lib/screens/alerts_screen.dart — Alerts list + Alert detail (v2, design system)
//
// Terminology: the feature is called "Alerts" everywhere (tab, header,
// vehicle tab, empty states). Colours/icons/labels come from eventMeta()
// and the real AppEvent — nothing is hard-coded per row.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/api_models.dart';
import '../services/app_state.dart';
import '../utils/external_maps.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';
import '../widgets/shared_widgets.dart' show EmptyState;

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});
  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int _tab = 0; // 0=All, 1=Unread, 2=Read

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state  = context.watch<AppState>();
    final devMap = {for (final d in state.devices) d.id: d};

    final all = state.events.where((e) {
      final pref = state.eventPrefs[e.type];
      return pref == null || pref.showInApp;
    }).toList();
    final unread = all.where((e) => !e.read).toList();
    final read   = all.where((e) => e.read).toList();
    final display = _tab == 0 ? all : _tab == 1 ? unread : read;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(bottom: false, child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text('Alerts', style: AppText.numberLg(context)))),
              if (unread.isNotEmpty)
                TextButton.icon(
                  onPressed: () => state.markAllRead(),
                  icon: const Icon(Icons.done_all_rounded, size: AppIconSize.md),
                  label: const Text('Mark all read'),
                ),
            ]),
          ),
          SizedBox(
            height: kMinTapTarget + 4,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(padding: const EdgeInsets.only(right: 8),
                  child: FilterChipPill(label: 'All', count: all.length, selected: _tab == 0, onTap: () => setState(() => _tab = 0))),
                Padding(padding: const EdgeInsets.only(right: 8),
                  child: FilterChipPill(label: 'Unread', count: unread.length, selected: _tab == 1, onTap: () => setState(() => _tab = 1))),
                FilterChipPill(label: 'Read', count: read.length, selected: _tab == 2, onTap: () => setState(() => _tab = 2)),
              ],
            ),
          ),

          Expanded(child: state.isLoading && state.events.isEmpty
            ? const SkeletonList(count: 6, itemHeight: 84)
            : display.isEmpty
              ? EmptyState(
                  icon: Icons.notifications_none_rounded,
                  message: _tab == 1 ? 'No unread alerts' : (_tab == 2 ? 'No read alerts' : 'No alerts yet'))
              : RefreshIndicator(
                  onRefresh: state.refresh,
                  color: AppColors.electricBlue,
                  backgroundColor: AppColors.cardOf(context),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: display.length,
                    itemBuilder: (ctx, i) {
                      final e   = display[i];
                      final dev = devMap[e.deviceId];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AlertCard(
                          event: e,
                          deviceName: dev?.name ?? 'Vehicle #${e.deviceId}',
                          onTap: () {
                            state.markRead(e.id);
                            Navigator.push(ctx, MaterialPageRoute(
                              builder: (_) => AlertDetailScreen(event: e, device: dev)));
                          },
                        ),
                      );
                    },
                  ),
                ),
          ),
        ])),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// ALERT DETAIL
// ══════════════════════════════════════════════════════════════════════════
class AlertDetailScreen extends StatelessWidget {
  final AppEvent event;
  final Device? device;
  const AlertDetailScreen({super.key, required this.event, required this.device});

  @override
  Widget build(BuildContext context) {
    final meta = eventMeta(event.type);
    final col  = Color(meta['color'] as int);
    // Position snapshot comes from top-level fields on the event (joined
    // from the positions table server-side), not from event.attributes.
    final lat = event.latitude;
    final lon = event.longitude;
    final spd = event.speedKmh;
    final hasLoc = event.hasLocation;
    final when = event.eventTime ?? event.serverTime;
    // Live read-state: the card reflects the real event, never a fixed label.
    final isRead = context.select<AppState, bool>((s) {
      for (final e in s.events) { if (e.id == event.id) return e.read; }
      return event.read;
    });

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(child: Column(children: [
          const AppScreenHeader(title: 'Alert details'),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            GlassCard(
              radius: AppRadius.cardLg,
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Container(width: 56, height: 56,
                  decoration: BoxDecoration(color: col.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppRadius.card)),
                  child: Icon(meta['icon'] as IconData, color: AppColors.readable(context, col), size: AppIconSize.lg)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(meta['label'] as String, style: AppText.title(context)),
                  const SizedBox(height: 2),
                  Text(device?.name ?? 'Unknown vehicle', style: AppText.body(context)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isRead ? AppColors.offline : AppColors.electricBlue).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Text(isRead ? 'Read' : 'Unread',
                      style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600,
                        color: isRead ? AppColors.text2Of(context) : AppColors.linkOf(context))),
                  ),
                ])),
              ]),
            ),
            const SizedBox(height: 14),

            // Static preview map (one map, only on this screen). Interaction
            // is off so it can never steal the page's scroll gesture; the
            // button opens the full interactive map in the maps app.
            if (hasLoc) ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.cardLg),
              child: SizedBox(
                height: 200,
                child: Stack(children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(lat!, lon!),
                      initialZoom: 14,
                      interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                    ),
                    children: [
                      TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.axiontrack.technology'),
                      MarkerLayer(markers: [
                        Marker(
                          point: LatLng(lat, lon),
                          width: 44, height: 44,
                          child: Container(
                            decoration: BoxDecoration(color: col, shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5)),
                            child: Icon(meta['icon'] as IconData,
                              color: ThemeData.estimateBrightnessForColor(col) == Brightness.dark ? Colors.white : AppColors.navy,
                              size: AppIconSize.md)),
                        ),
                      ]),
                      RichAttributionWidget(
                        alignment: AttributionAlignment.bottomLeft,
                        showFlutterMapAttribution: false,
                        attributions: const [TextSourceAttribution('© OpenStreetMap contributors')],
                      ),
                    ],
                  ),
                  Positioned(bottom: 8, right: 8, child: Material(
                    color: AppColors.elevatedOf(context),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    child: TvFocusable(
                      ringRadius: AppRadius.small,
                      onActivate: () => openInGoogleMaps(context, lat, lon, label: device?.name),
                      child: Semantics(
                        button: true,
                        label: 'Open alert location in maps',
                        excludeSemantics: true,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: kMinTapTarget),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.open_in_new_rounded, size: AppIconSize.md, color: AppColors.linkOf(context)),
                              const SizedBox(width: 6),
                              Text('Open in maps', style: TextStyle(fontSize: AppType.secondary, fontWeight: FontWeight.w600, color: AppColors.linkOf(context))),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  )),
                ]),
              ),
            ) else GlassCard(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Icon(Icons.location_off_rounded, size: AppIconSize.lg, color: AppColors.text3Of(context)),
                const SizedBox(height: 8),
                Text('Location for this alert is not available', style: AppText.secondary(context), textAlign: TextAlign.center),
              ]),
            ),
            const SizedBox(height: 14),

            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Details', style: AppText.title(context)),
                const SizedBox(height: 14),
                _DetailItem(Icons.label_outline_rounded, 'Alert type', meta['label'] as String),
                Divider(height: 18, color: AppColors.dividerOf(context)),
                _DetailItem(Icons.access_time_rounded, 'Occurred at', fmtDateTime(when)),
                Divider(height: 18, color: AppColors.dividerOf(context)),
                _DetailItem(Icons.speed_rounded, 'Speed', spd != null ? '${spd.round()} km/h' : kNoValue),
                if (hasLoc) ...[
                  Divider(height: 18, color: AppColors.dividerOf(context)),
                  _DetailItem(Icons.location_on_outlined, 'Coordinates',
                    '${lat!.toStringAsFixed(6)}, ${lon!.toStringAsFixed(6)}'),
                ],
                if (device != null) ...[
                  Divider(height: 18, color: AppColors.dividerOf(context)),
                  _DetailItem(Icons.directions_car_rounded, 'Vehicle', device!.name),
                ],
              ]),
            ),
          ])),
        ])),
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _DetailItem(this.icon, this.label, this.value);
  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 40, height: 40,
      decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppRadius.chip)),
      // The icon passed by the caller is actually used (it used to be ignored).
      child: Icon(icon, size: AppIconSize.md, color: AppColors.linkOf(context))),
    const SizedBox(width: 12),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: AppText.caption(context)),
      const SizedBox(height: 2),
      Text(value, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.text1Of(context))),
    ])),
  ]);
}
