// lib/screens/map_screen.dart — fleet map tab (v2, design system)
//
// Layout: a Column of [map area (Expanded) | selected-vehicle sheet]. The
// sheet takes real layout space instead of floating over the map, so the
// zoom/layer/fit controls always sit at the bottom of the *visible* map and
// can never end up behind the sheet or the bottom navigation.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/api_models.dart';
import '../services/app_state.dart';
import '../utils/map_dpad.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';
import '../widgets/shared_widgets.dart' show StatusBadge;
import 'history_screen.dart';
import 'live_tracking_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _mapCtrl = MapController();
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _showResults = false;
  Device? _selected;
  int _mapStyle = 0; // 0 = street, 1 = satellite
  bool _mapReady = false;
  bool _didInitialFit = false;

  static const _tiles = [
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
  ];
  static const _layerNames = ['Street map', 'Satellite'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LatLng> _points(AppState state) => [
        for (final d in state.devices)
          if (state.positions[d.id] != null)
            LatLng(state.positions[d.id]!.latitude, state.positions[d.id]!.longitude),
      ];

  /// Frames every located vehicle.
  void _fitAll(List<LatLng> pts) {
    if (!_mapReady || pts.isEmpty) return;
    if (pts.length == 1) {
      _mapCtrl.move(pts.first, 14);
      return;
    }
    _mapCtrl.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(pts),
      padding: const EdgeInsets.fromLTRB(48, 96, 48, 48),
      maxZoom: 16,
    ));
  }

  void _focus(Device d, AppState state) {
    final p = state.positions[d.id];
    setState(() => _selected = d);
    if (p != null && _mapReady) {
      _mapCtrl.move(LatLng(p.latitude, p.longitude), math.max(_mapCtrl.camera.zoom, 14));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = context.watch<AppState>();
    final pts = _points(state);
    final isTv = TvPlatform.isTv;

    // Fit the whole fleet once, as soon as there is something to fit.
    if (!_didInitialFit && _mapReady && pts.isNotEmpty) {
      _didInitialFit = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitAll(pts);
      });
    }

    final q = _query.trim().toLowerCase();
    final results = q.isEmpty
        ? state.devices
        : state.devices.where((d) =>
            d.name.toLowerCase().contains(q) || d.uniqueId.toLowerCase().contains(q)).toList();

    final markers = <Marker>[
      for (final d in state.devices)
        if (state.positions[d.id] != null)
          _marker(context, d, state.positions[d.id]!, state.statusFor(d)),
    ];

    final center = pts.isNotEmpty ? pts.first : const LatLng(31.5, 74.3);

    // Selects the vehicle nearest the viewport centre — what OK does when the
    // map itself holds focus (TV), standing in for "tap the pin".
    void selectNearestVehicle() {
      if (_selected != null) return;
      final cam = _mapCtrl.camera.center;
      Device? best;
      double bestDist = double.infinity;
      for (final d in state.devices) {
        final p = state.positions[d.id];
        if (p == null) continue;
        final dx = (p.longitude - cam.longitude) * math.cos(cam.latitude * math.pi / 180);
        final dy = p.latitude - cam.latitude;
        final dist = dx * dx + dy * dy;
        if (dist < bestDist) { bestDist = dist; best = d; }
      }
      if (best != null) _focus(best, state);
    }

    return AmbientBackground(
      child: Column(children: [
        Expanded(child: Stack(children: [
          // ── Map ──
          TvMapDpad(
            controller: _mapCtrl,
            autofocus: isTv,
            onSelect: selectNearestVehicle,
            onRecenter: () => _fitAll(pts),
            child: FlutterMap(
              mapController: _mapCtrl,
              options: MapOptions(
                initialCenter: center,
                initialZoom: 11,
                onMapReady: () {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _mapReady = true);
                  });
                },
                onTap: (_, __) {
                  FocusScope.of(context).unfocus();
                  setState(() { _selected = null; _showResults = false; });
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: _tiles[_mapStyle],
                  userAgentPackageName: 'com.axiontrack.technology',
                ),
                MarkerLayer(markers: markers),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomLeft,
                  showFlutterMapAttribution: false,
                  attributions: const [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                    TextSourceAttribution('Esri, Maxar'),
                  ],
                ),
              ],
            ),
          ),

          // ── Search + results ──
          Positioned(top: 0, left: 0, right: 0,
            child: SafeArea(bottom: false, child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: AppSearchField(
                  controller: _searchCtrl,
                  hint: 'Search vehicle',
                  onChanged: (v) => setState(() { _query = v; _showResults = v.trim().isNotEmpty; }),
                  onClear: () => setState(() { _query = ''; _showResults = false; }),
                ),
              ),
              if (_showResults)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: GlassCard(
                    level: GlassLevel.sheet,
                    padding: EdgeInsets.zero,
                    child: results.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text('No vehicle matches “${_query.trim()}”', style: AppText.secondary(context)),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: results.length,
                            itemBuilder: (_, i) {
                              final d = results[i];
                              final st = state.statusFor(d);
                              return Semantics(
                                button: true,
                                label: '${d.name}, ${statusLabel(st)}',
                                excludeSemantics: true,
                                child: TvFocusable(
                                  ringRadius: AppRadius.chip,
                                  onActivate: () {
                                    FocusScope.of(context).unfocus();
                                    setState(() { _showResults = false; _searchCtrl.text = d.name; _query = d.name; });
                                    _focus(d, state);
                                  },
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(minHeight: kMinTapTarget),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      child: Row(children: [
                                        Container(width: 10, height: 10,
                                          decoration: BoxDecoration(color: AppColors.forStatus(st), shape: BoxShape.circle)),
                                        const SizedBox(width: 12),
                                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheading(context)),
                                          Text(d.model ?? d.uniqueId, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption(context)),
                                        ])),
                                        const SizedBox(width: 8),
                                        Text(statusLabel(st),
                                          style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600,
                                            color: AppColors.statusText(context, st))),
                                      ]),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
            ])),
          ),

          // ── Controls (bottom-right of the visible map area) ──
          Positioned(right: 12, bottom: 12,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _MapBtn(icon: Icons.add_rounded, tooltip: 'Zoom in',
                onTap: () => _mapCtrl.move(_mapCtrl.camera.center, _mapCtrl.camera.zoom + 1)),
              const SizedBox(height: 8),
              _MapBtn(icon: Icons.remove_rounded, tooltip: 'Zoom out',
                onTap: () => _mapCtrl.move(_mapCtrl.camera.center, _mapCtrl.camera.zoom - 1)),
              const SizedBox(height: 8),
              _MapBtn(icon: Icons.layers_outlined,
                tooltip: 'Map layer: ${_layerNames[_mapStyle]}. Switch to ${_layerNames[1 - _mapStyle]}',
                onTap: () => setState(() => _mapStyle = 1 - _mapStyle)),
              const SizedBox(height: 8),
              _MapBtn(icon: Icons.fit_screen_rounded, tooltip: 'Fit all vehicles', onTap: () => _fitAll(pts)),
            ]),
          ),

          // ── Located count ──
          Positioned(bottom: 40, left: 12,
            child: Semantics(
              label: '${markers.length} of ${state.devices.length} vehicles located',
              excludeSemantics: true,
              child: GlassCard(
                level: GlassLevel.nav,
                radius: AppRadius.small,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.directions_car_rounded, size: AppIconSize.sm,
                    color: AppColors.readable(context, AppColors.electricBlue)),
                  const SizedBox(width: 6),
                  Text('${markers.length} of ${state.devices.length} located',
                    style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.text1Of(context))),
                ]),
              ),
            ),
          ),

          if (state.devices.isNotEmpty && markers.isEmpty && !state.isLoading)
            Center(child: Padding(
              padding: const EdgeInsets.all(32),
              child: GlassCard(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.location_off_rounded, size: AppIconSize.xl, color: AppColors.text3Of(context)),
                  const SizedBox(height: 8),
                  Text('No vehicle has reported a location yet',
                    textAlign: TextAlign.center, style: AppText.body(context)),
                ]),
              ),
            )),

          // TV vehicle rail — a remote can't hit a small map pin.
          if (isTv && _selected == null)
            _VehicleRail(
              devices: state.devices,
              statusFor: state.statusFor,
              posFor: state.posFor,
              onSelect: (d) => _focus(d, state),
            ),
        ])),

        // ── Selected vehicle sheet (real layout space) ──
        if (_selected != null)
          _MapVehicleSheet(
            device: _selected!,
            pos: state.posFor(_selected!.id),
            status: state.statusFor(_selected!),
            onClose: () => setState(() => _selected = null),
            onTrack: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => LiveTrackingScreen(device: _selected!))),
            onHistory: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => HistoryScreen(device: _selected!))),
          ),
      ]),
    );
  }

  Marker _marker(BuildContext context, Device d, Position p, DeviceStatus st) {
    final col = AppColors.forStatus(st);
    final sel = _selected?.id == d.id;
    final onCol = ThemeData.estimateBrightnessForColor(col) == Brightness.dark
        ? Colors.white
        : AppColors.navy;
    return Marker(
      point: LatLng(p.latitude, p.longitude),
      // Icon stays at the box centre; the name label sits above it.
      width: sel ? 132 : kMinTapTarget,
      height: sel ? 88 : kMinTapTarget,
      child: Semantics(
        button: true,
        label: '${d.name}, ${statusLabel(st)}',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (sel) {
              setState(() => _selected = null);
            } else {
              _focus(d, context.read<AppState>());
            }
          },
          child: Stack(alignment: Alignment.center, children: [
            if (sel)
              Positioned(
                top: 0,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 128),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.cardOf(context),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    border: Border.all(color: col, width: 1.5),
                  ),
                  child: Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700,
                      color: AppColors.text1Of(context))),
                ),
              ),
            Container(
              width: sel ? 40 : 34,
              height: sel ? 40 : 34,
              decoration: BoxDecoration(
                color: col,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 1))],
              ),
              child: Transform.rotate(
                angle: p.course * math.pi / 180,
                child: Icon(Icons.navigation_rounded, color: onCol, size: AppIconSize.md),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MapBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _MapBtn({required this.icon, required this.tooltip, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    excludeSemantics: true,
    child: Tooltip(
      message: tooltip,
      child: GlassCard(
        level: GlassLevel.nav,
        radius: AppRadius.small,
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: SizedBox(width: kMinTapTarget, height: kMinTapTarget,
          child: Icon(icon, size: AppIconSize.lg, color: AppColors.text1Of(context))),
      ),
    ),
  );
}

/// TV-only horizontal fleet selector. Each chip is a [TvFocusable], so the
/// D-pad walks it and OK opens the vehicle.
class _VehicleRail extends StatelessWidget {
  final List<Device> devices;
  final DeviceStatus Function(Device) statusFor;
  final Position? Function(int) posFor;
  final ValueChanged<Device> onSelect;

  const _VehicleRail({
    required this.devices,
    required this.statusFor,
    required this.posFor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (devices.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 0, right: 0, bottom: 0,
      child: Container(
        height: 92,
        color: AppColors.navy.withValues(alpha: 0.9),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          itemCount: devices.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final d = devices[i];
            final st = statusFor(d);
            final col = AppColors.forStatus(st);
            final p = posFor(d.id);
            return TvFocusable(
              ringRadius: AppRadius.small,
              focusScale: 1.05,
              onActivate: () => onSelect(d),
              child: Container(
                width: 150,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.elevatedNavy,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  border: Border.all(color: col.withValues(alpha: 0.6), width: 1.5),
                ),
                child: Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.text1Dark)),
                      const SizedBox(height: 2),
                      Text(p == null ? statusLabel(st) : '${p.speedKmh.round()} km/h',
                        style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: col)),
                    ],
                  )),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MapVehicleSheet extends StatelessWidget {
  final Device device;
  final Position? pos;
  final DeviceStatus status;
  final VoidCallback onClose, onTrack, onHistory;
  const _MapVehicleSheet({required this.device, required this.pos, required this.status,
    required this.onClose, required this.onTrack, required this.onHistory});

  @override
  Widget build(BuildContext context) {
    final ts = pos?.serverTime ?? pos?.fixTime;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.elevatedOf(context),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(device.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(context)),
              Text(device.model ?? device.uniqueId, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption(context)),
            ])),
            StatusBadge(status),
            AppIconButton(icon: Icons.close_rounded, tooltip: 'Close vehicle details', onPressed: onClose, filled: false),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 16, runSpacing: 4, children: [
                _Fact(Icons.speed_rounded, pos == null ? kNoValue : '${pos!.speedKmh.round()} km/h'),
                _Fact(Icons.access_time_rounded, ts == null ? kNoValue : fmtDateTime(ts)),
              ]),
              if (pos != null) Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _Fact(Icons.location_on_outlined,
                  pos!.address ?? '${pos!.latitude.toStringAsFixed(5)}, ${pos!.longitude.toStringAsFixed(5)}'),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: AppButton(label: 'Live track', icon: Icons.navigation_rounded, onPressed: onTrack)),
                const SizedBox(width: 10),
                Expanded(child: AppButton(label: 'History', icon: Icons.history_rounded,
                  kind: AppButtonKind.secondary, onPressed: onHistory)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Fact(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: AppIconSize.sm, color: AppColors.text3Of(context)),
    const SizedBox(width: 6),
    Flexible(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.secondary(context))),
  ]);
}
