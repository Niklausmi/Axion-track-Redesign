// lib/screens/live_tracking_screen.dart  — v5 (design system, drag-safe follow mode)
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/app_state.dart';
import '../models/api_models.dart';
import '../utils/theme.dart';
import '../utils/external_maps.dart';
import '../utils/tv.dart';
import '../utils/map_dpad.dart';
import '../widgets/app_components.dart';
import '../widgets/shared_widgets.dart';
import '../widgets/glass_widgets.dart';

class LiveTrackingScreen extends StatefulWidget {
  final Device device;
  const LiveTrackingScreen({super.key, required this.device});
  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  final _mapCtrl = MapController();
  bool _followVehicle = true;
  bool _showInfo = true;
  bool _mapReady = false;
  int _mapStyle = 0;   // 0=streets, 1=satellite, 2=dark
  final List<LatLng> _trail = [];
  Position? _lastPos;
  int? _lastFollowedPosId;

  static const _tileUrls = [
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
  ];
  static const _styleLabels = ['Streets', 'Satellite', 'Dark'];

  void _updateTrail(Position pos) {
    if (_lastPos == null || pos.id != _lastPos!.id) {
      final pt = LatLng(pos.latitude, pos.longitude);
      if (_trail.isEmpty || (_trail.last.latitude - pos.latitude).abs() > 0.00005
          || (_trail.last.longitude - pos.longitude).abs() > 0.00005) {
        _trail.add(pt);
        if (_trail.length > 200) _trail.removeAt(0);
      }
      _lastPos = pos;
    }
  }

  void _setFollow(bool on, LatLng center) {
    setState(() => _followVehicle = on);
    if (on && _mapReady) {
      _lastFollowedPosId = null; // force a re-centre on the next frame
      _mapCtrl.move(center, _mapCtrl.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state  = context.watch<AppState>();
    final pos    = state.posFor(widget.device.id);
    final status = state.statusFor(widget.device);
    final col    = AppColors.forStatus(status);
    final center = pos != null ? LatLng(pos.latitude, pos.longitude) : const LatLng(31.5, 74.3);
    final totalKm = pos?.totalDistance != null ? pos!.totalDistance! / 1000 : null;

    if (pos != null) _updateTrail(pos);

    // Follow mode: re-centre only when a *new* position arrives, never on
    // unrelated rebuilds — otherwise the camera fights the user's finger.
    if (_followVehicle && pos != null && _mapReady && pos.id != _lastFollowedPosId) {
      _lastFollowedPosId = pos.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _followVehicle) {
          _mapCtrl.move(center, _mapCtrl.camera.zoom);
        }
      });
    }

    final onMarker = ThemeData.estimateBrightnessForColor(col) == Brightness.dark ? Colors.white : AppColors.navy;
    final infoMaxH = MediaQuery.sizeOf(context).height * 0.45;

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: SafeArea(child: Column(children: [
        AppScreenHeader(
          title: widget.device.name,
          subtitle: 'Live tracking',
          actions: [
            AppIconButton(
              icon: _followVehicle ? Icons.my_location_rounded : Icons.location_searching_rounded,
              tooltip: _followVehicle ? 'Following vehicle. Tap to stop following' : 'Not following. Tap to follow vehicle',
              color: _followVehicle ? AppColors.readable(context, AppColors.electricBlue) : null,
              onPressed: () => _setFollow(!_followVehicle, center),
            ),
          ],
        ),

        // ── Map ──
        Expanded(child: Stack(children: [
          // On TV the D-pad pans/zooms this map. It takes initial focus so
          // the remote is useful the moment the screen opens.
          TvMapDpad(
            controller: _mapCtrl,
            autofocus: TvPlatform.isTv,
            onSelect: () => _setFollow(!_followVehicle, center),
            onRecenter: () => _setFollow(true, center),
            child: FlutterMap(
              mapController: _mapCtrl,
              options: MapOptions(
                initialCenter: center,
                initialZoom: 15,
                onMapReady: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _mapReady = true);
                }),
                // Any user drag/pinch/fling turns follow off — dragging the
                // map away and having it snap back is the bug this fixes.
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture && _followVehicle) setState(() => _followVehicle = false);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: _tileUrls[_mapStyle],
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName: 'com.axiontrack.technology',
                ),
                if (_trail.length >= 2) PolylineLayer<Object>(polylines: [
                  Polyline(points: _trail, strokeWidth: 4, color: col.withValues(alpha: 0.8)),
                ]),
                if (pos != null) MarkerLayer(markers: [
                  Marker(
                    point: center, width: 48, height: 48,
                    child: Semantics(
                      label: '${widget.device.name} position',
                      excludeSemantics: true,
                      child: Center(child: Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(
                          color: col,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 1))],
                        ),
                        child: Transform.rotate(
                          angle: pos.course * math.pi / 180,
                          child: Icon(Icons.navigation_rounded, color: onMarker, size: AppIconSize.lg),
                        ),
                      )),
                    ),
                  ),
                ]),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomLeft,
                  showFlutterMapAttribution: false,
                  attributions: const [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                    TextSourceAttribution('© CARTO'),
                    TextSourceAttribution('Esri, Maxar'),
                  ],
                ),
              ],
            ),
          ),

          // ── Top pill ──
          Positioned(top: 8, left: 12, right: 12,
            child: GlassCard(
              level: GlassLevel.nav,
              radius: AppRadius.card,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(children: [
                StatusBadge(status),
                const SizedBox(width: 12),
                Expanded(child: Text('Total distance', style: AppText.caption(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(totalKm == null ? kNoValue : '${totalKm.toStringAsFixed(1)} km',
                  style: AppText.subheading(context), maxLines: 1),
              ]),
            ),
          ),

          // ── Map controls (inside the map area, so never behind the panel) ──
          Positioned(right: 12, bottom: 12, child: Column(mainAxisSize: MainAxisSize.min, children: [
            _MapBtn(icon: Icons.add_rounded, tooltip: 'Zoom in',
              onTap: () => _mapCtrl.move(_mapCtrl.camera.center, _mapCtrl.camera.zoom + 1)),
            const SizedBox(height: 8),
            _MapBtn(icon: Icons.remove_rounded, tooltip: 'Zoom out',
              onTap: () => _mapCtrl.move(_mapCtrl.camera.center, _mapCtrl.camera.zoom - 1)),
            const SizedBox(height: 8),
            _MapBtn(icon: Icons.layers_outlined,
              tooltip: 'Map layer: ${_styleLabels[_mapStyle]}. Tap to change',
              onTap: () => setState(() => _mapStyle = (_mapStyle + 1) % 3)),
            const SizedBox(height: 8),
            _MapBtn(icon: _showInfo ? Icons.expand_more_rounded : Icons.expand_less_rounded,
              tooltip: _showInfo ? 'Hide details' : 'Show details',
              onTap: () => setState(() => _showInfo = !_showInfo)),
            if (pos != null) ...[
              const SizedBox(height: 8),
              _MapBtn(icon: Icons.open_in_new_rounded, tooltip: 'Open in maps app',
                onTap: () => openInGoogleMaps(context, pos.latitude, pos.longitude, label: widget.device.name)),
            ],
          ])),

          // ── Coordinates ──
          if (pos != null) Positioned(bottom: 40, left: 12,
            child: GlassCard(
              level: GlassLevel.nav,
              radius: AppRadius.small,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}',
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.text2Of(context)),
              ),
            ),
          ),
        ])),

        // ── Bottom info panel (real layout space; scrolls on small screens / large fonts) ──
        AnimatedSize(
          duration: AppMotion.standard,
          curve: AppMotion.easeOut,
          alignment: Alignment.topCenter,
          child: !_showInfo ? const SizedBox(width: double.infinity) : ConstrainedBox(
            constraints: BoxConstraints(maxHeight: infoMaxH),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.elevatedOf(context),
                border: Border(top: BorderSide(color: AppColors.borderOf(context))),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _InfoRow(Icons.link_rounded, statusLabel(status), valueColor: AppColors.statusText(context, status)),
                      const SizedBox(height: 8),
                      _InfoRow(Icons.access_time_rounded, fmtDateTime(pos?.serverTime ?? pos?.fixTime)),
                      const SizedBox(height: 8),
                      _InfoRow(Icons.explore_rounded, pos != null ? '${pos.course.round()}° · ${pos.altitude.round()} m alt' : kNoValue),
                      const SizedBox(height: 8),
                      Semantics(
                        button: pos != null,
                        label: 'Open location in maps app',
                        excludeSemantics: true,
                        child: TvFocusable(
                          ringRadius: 8,
                          enabled: pos != null,
                          onActivate: pos != null
                              ? () => openInGoogleMaps(context, pos.latitude, pos.longitude, label: widget.device.name)
                              : null,
                          child: _InfoRow(Icons.location_on_outlined,
                            pos?.address ?? (pos != null ? '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}' : kNoValue),
                            valueColor: pos != null ? AppColors.readable(context, AppColors.electricBlue) : null),
                        ),
                      ),
                    ])),
                    const SizedBox(width: 12),
                    Speedometer(speedKmh: pos?.speedKmh ?? 0.0, size: 100),
                  ]),
                  if (pos != null) ...[
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 8, runSpacing: 8, children: [
                      if (pos.ignition != null)
                        SensorChip(icon: Icons.power_settings_new_rounded,
                          label: pos.ignition! ? 'Ignition on' : 'Ignition off',
                          color: pos.ignition! ? AppColors.successGreen : null),
                      if (pos.satellites != null)
                        SensorChip(icon: Icons.satellite_alt_rounded, label: '${pos.satellites} sat', color: AppColors.expired),
                      if (pos.rssi != null)
                        SensorChip(icon: Icons.signal_cellular_alt_rounded, label: '${pos.rssi}%',
                          color: pos.rssi! > 50 ? AppColors.successGreen : AppColors.warningAmber),
                      if (pos.power != null)
                        SensorChip(icon: Icons.electric_bolt_rounded, label: '${pos.power!.toStringAsFixed(1)} V', color: AppColors.warningAmber),
                    ])),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ])),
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

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color? valueColor;
  const _InfoRow(this.icon, this.value, {this.valueColor});
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, size: AppIconSize.md, color: AppColors.text3Of(context)),
    const SizedBox(width: 8),
    Expanded(child: Text(value, style: TextStyle(fontSize: AppType.bodySm,
      color: valueColor ?? AppColors.text1Of(context),
      fontWeight: valueColor != null ? FontWeight.w700 : FontWeight.w500))),
  ]);
}
