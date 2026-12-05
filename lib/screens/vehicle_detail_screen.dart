import 'dart:math' as math;
// lib/screens/vehicle_detail_screen.dart — v8 (design system; lazy scrollable tabs; real sensor data only)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../services/api_service.dart' show ApiAuthException, ApiValidationException;
import '../models/api_models.dart';
import '../utils/theme.dart';
import '../utils/external_maps.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';
import '../widgets/shared_widgets.dart' show StatusBadge, EmptyState;
import 'history_screen.dart';
import 'live_tracking_screen.dart';
import 'report_viewer_screen.dart';

class VehicleDetailScreen extends StatefulWidget {
  final Device device;
  // Which tab to open on first: 0=Dashboard, 1=Trips, 2=Alerts, 3=Reports,
  // 4=Sensor, 5=Commands. Lets shortcuts (e.g. the Status screen's action
  // sheet) jump straight to the relevant panel.
  final int initialTab;
  const VehicleDetailScreen({super.key, required this.device, this.initialTab = 0});
  @override State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  late int _tab;

  /// Tabs that have been opened at least once. Tabs are built lazily — a
  /// tab's network calls only start the first time it is shown — and then
  /// kept alive so switching back is instant.
  final Set<int> _built = {};

  final ScrollController _tabScroll = ScrollController();
  late final List<GlobalKey> _tabKeys = List.generate(_tabs.length, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, _tabs.length - 1);
    _built.add(_tab);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealTab(_tab));
  }

  @override
  void dispose() {
    _tabScroll.dispose();
    super.dispose();
  }

  static const _tabs = ['Overview', 'Trips', 'Alerts', 'Reports', 'Sensors', 'Commands'];

  void _selectTab(int i) {
    if (i < 0 || i >= _tabs.length) return;
    setState(() { _tab = i; _built.add(i); });
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealTab(i));
  }

  /// Scrolls the tab strip so the selected tab is fully visible.
  void _revealTab(int i) {
    final ctx = _tabKeys[i].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
      alignment: 0.5,
      duration: AppMotion.standard,
      curve: AppMotion.easeOut);
  }

  Widget _page(int i) {
    if (!_built.contains(i)) return const SizedBox.shrink();
    switch (i) {
      case 0: return _VehicleDashTab(device: widget.device);
      case 1: return _TripsTab(device: widget.device);
      case 2: return _VehicleAlertsTab(device: widget.device);
      case 3: return _ReportsTab(device: widget.device);
      case 4: return _SensorTab(device: widget.device);
      default: return _CommandsTab(device: widget.device);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final st    = state.statusFor(widget.device);

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(bottom: false, child: Column(children: [
          AppScreenHeader(
            title: widget.device.name,
            subtitle: widget.device.model ?? widget.device.uniqueId,
            actions: [StatusBadge(st), const SizedBox(width: AppSpacing.sm)],
          ),
          // Scrollable tab strip; the selected tab is scrolled into view.
          SizedBox(
            height: kMinTapTarget + 4,
            child: ListView.builder(
              controller: _tabScroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _tabs.length,
              itemBuilder: (context, i) => Padding(
                key: _tabKeys[i],
                padding: const EdgeInsets.only(right: 8),
                // Left/right walks the strip on a D-pad instead of hopping
                // out of it into the page below.
                child: Focus(
                  canRequestFocus: false,
                  onKeyEvent: (node, event) {
                    if (!TvPlatform.isTv || event is! KeyDownEvent) return KeyEventResult.ignored;
                    if (event.logicalKey == LogicalKeyboardKey.arrowRight && i + 1 < _tabs.length) {
                      _selectTab(i + 1);
                      return KeyEventResult.handled;
                    }
                    if (event.logicalKey == LogicalKeyboardKey.arrowLeft && i > 0) {
                      _selectTab(i - 1);
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: FilterChipPill(
                    label: _tabs[i],
                    selected: _tab == i,
                    onTap: () => _selectTab(i),
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),

          // Body — only opened tabs are built.
          Expanded(child: IndexedStack(index: _tab, children: [
            for (var i = 0; i < _tabs.length; i++) _page(i),
          ])),
        ])),
      ),
    );
  }
}

// ══════════════════ TAB 0: DASHBOARD ══════════════════════════════════════
class _VehicleDashTab extends StatefulWidget {
  final Device device;
  const _VehicleDashTab({required this.device});
  @override State<_VehicleDashTab> createState() => _VehicleDashTabState();
}

class _VehicleDashTabState extends State<_VehicleDashTab> {
  List<Trip> _todayTrips = [];
  bool _tripsLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTodayTrips();
  }

  Future<void> _loadTodayTrips() async {
    final svc = context.read<AppState>().service;
    if (svc == null) { setState(() => _tripsLoading = false); return; }
    // Use local time so it matches the user's local "today".
    // api_service.dart will convert these local DateTimes to UTC for the API.
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final to = now;
    try {
      final trips = await svc.getTrips(deviceId: widget.device.id, from: from, to: to);
      if (mounted) setState(() { _todayTrips = trips; _tripsLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _tripsLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state   = context.watch<AppState>();
    final pos     = state.posFor(widget.device.id);
    final st      = state.statusFor(widget.device);
    final spd     = pos?.speedKmh ?? 0.0;

    final todayDist   = _todayTrips.fold(0.0, (s, t) => s + t.distance) / 1000;
    final todayDur    = _todayTrips.fold(0,   (s, t) => s + t.duration);
    final todayMaxSpd = _todayTrips.fold(0.0, (m, t) => t.maxSpeedKmh > m ? t.maxSpeedKmh : m);
    final todayAvgSpd = _todayTrips.isEmpty ? 0.0
        : _todayTrips.fold(0.0, (s, t) => s + t.averageSpeedKmh) / _todayTrips.length;

    final now = DateTime.now();
    final todayAlerts = state.events.where((e) {
      if (e.deviceId != widget.device.id) return false;
      final t = (e.serverTime ?? e.eventTime)?.toLocal();
      if (t == null) return false;
      return t.year == now.year && t.month == now.month && t.day == now.day;
    }).toList();
    final todayOverspeed = todayAlerts.where((e) => e.type == 'deviceOverspeed').length;
    final todayIdle      = todayAlerts.where((e) => e.type == 'deviceStopped' || e.type == 'deviceMoving').length;
    final todayGeozone   = todayAlerts.where((e) => e.type.startsWith('geofence')).length;

    return ListView(padding: const EdgeInsets.all(16), children: [
      // Live speed + live-track shortcut
      GlassCard(
        radius: AppRadius.cardLg,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _SpeedArc(speed: spd, known: pos != null),
          const SizedBox(height: 8),
          AppButton(
            label: 'Live track vehicle',
            icon: Icons.navigation_rounded,
            onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => LiveTrackingScreen(device: widget.device))),
          ),
        ]),
      ),
      const SizedBox(height: 14),

      // Today's stats (real trip data for today, local time)
      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("Today's activity", style: AppText.title(context)),
          const SizedBox(height: 12),
          if (_tripsLoading)
            const SizedBox(height: 48, child: Center(child: SizedBox(width: AppIconSize.md, height: AppIconSize.md,
              child: CircularProgressIndicator(strokeWidth: 2))))
          else
            LayoutBuilder(builder: (context, box) {
              final w = (box.maxWidth - 12) / 2;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                SizedBox(width: w, child: SensorTile(icon: Icons.route_rounded, label: 'Distance',
                  value: '${todayDist.toStringAsFixed(1)} km')),
                SizedBox(width: w, child: SensorTile(icon: Icons.timer_outlined, label: 'Drive time',
                  value: fmtDuration(todayDur), color: AppColors.cyan)),
                SizedBox(width: w, child: SensorTile(icon: Icons.speed_rounded, label: 'Max speed',
                  value: _todayTrips.isEmpty ? null : '${todayMaxSpd.round()} km/h', color: AppColors.warningAmber)),
                SizedBox(width: w, child: SensorTile(icon: Icons.av_timer_rounded, label: 'Avg speed',
                  value: _todayTrips.isEmpty ? null : '${todayAvgSpd.round()} km/h', color: AppColors.expired)),
              ]);
            }),
        ]),
      ),
      const SizedBox(height: 14),

      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          _DetailRow('Status', statusLabel(st), valueColor: AppColors.statusText(context, st), bold: true),
          Divider(height: 16, color: AppColors.dividerOf(context)),
          _DetailRow('Vehicle', widget.device.model ?? widget.device.name),
          Divider(height: 16, color: AppColors.dividerOf(context)),
          // Real last-report time (local). Never a static placeholder.
          _DetailRow('Last update', fmtDateTime(pos?.serverTime ?? pos?.fixTime ?? widget.device.lastUpdate)),
          if (pos != null) ...[
            Divider(height: 16, color: AppColors.dividerOf(context)),
            Semantics(
              button: true,
              label: 'Open last known location in maps',
              excludeSemantics: true,
              child: TvFocusable(
                ringRadius: AppRadius.small,
                onActivate: () => openInGoogleMaps(context, pos.latitude, pos.longitude, label: widget.device.name),
                child: Container(
                  constraints: const BoxConstraints(minHeight: kMinTapTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.insetChip(context),
                    borderRadius: BorderRadius.circular(AppRadius.small)),
                  child: Row(children: [
                    Icon(Icons.location_on_rounded, size: AppIconSize.md, color: AppColors.linkOf(context)),
                    const SizedBox(width: 8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Last known location', style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.linkOf(context))),
                      Text(pos.address ?? '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}',
                        style: TextStyle(fontSize: AppType.secondary, color: AppColors.text2Of(context))),
                    ])),
                    Icon(Icons.open_in_new_rounded, size: AppIconSize.sm, color: AppColors.linkOf(context)),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 14),

      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text("Today's alerts", style: AppText.title(context))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (todayAlerts.isEmpty ? AppColors.successGreen : AppColors.criticalRed).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Text('${todayAlerts.length} total',
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700,
                  color: AppColors.readable(context, todayAlerts.isEmpty ? AppColors.successGreen : AppColors.criticalRed))),
            ),
          ]),
          const SizedBox(height: 12),
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _AlertPill('Overspeed', todayOverspeed, AppColors.criticalRed),
            const SizedBox(width: 8),
            _AlertPill('Stop / move', todayIdle, AppColors.warningAmber),
            const SizedBox(width: 8),
            _AlertPill('Geofence', todayGeozone, AppColors.expired),
          ])),
          if (todayAlerts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Recent', style: AppText.label(context)),
            const SizedBox(height: 8),
            ...todayAlerts.take(3).map((e) {
              final meta = eventMeta(e.type);
              final col  = Color(meta['color'] as int);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Container(width: 36, height: 36,
                    decoration: BoxDecoration(color: col.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppRadius.chip)),
                    child: Icon(meta['icon'] as IconData, color: AppColors.readable(context, col), size: AppIconSize.md)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(meta['label'] as String,
                      style: TextStyle(fontSize: AppType.secondary, fontWeight: FontWeight.w700, color: AppColors.text1Of(context))),
                    Text(fmtDateTime(e.serverTime ?? e.eventTime), style: AppText.caption(context)),
                  ])),
                ]),
              );
            }),
          ],
          if (todayAlerts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('No alerts today', style: AppText.secondary(context))),
        ]),
      ),
      const SizedBox(height: 24),
    ]);
  }
}

class _AlertPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _AlertPill(this.label, this.count, this.color);
  @override
  Widget build(BuildContext context) => Expanded(child: Semantics(
    label: '$label: $count',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppRadius.small)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('$count', style: TextStyle(fontSize: AppType.h2, fontWeight: FontWeight.w700, color: AppColors.readable(context, color))),
        Text(label, textAlign: TextAlign.center,
          style: TextStyle(fontSize: AppType.caption, color: AppColors.text2Of(context), fontWeight: FontWeight.w600)),
      ]),
    ),
  ));
}

// ══════════════════ TAB 1: TRIPS ══════════════════════════════════════════
class _TripsTab extends StatefulWidget {
  final Device device;
  const _TripsTab({required this.device});
  @override State<_TripsTab> createState() => _TripsTabState();
}

class _TripsTabState extends State<_TripsTab> {
  static DateTime _today()     => DateTime.now();
  static DateTime _midnight(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _from = _midnight(DateTime.now());
  DateTime _to   = _midnight(DateTime.now());
  List<Trip> _trips = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _trips = []; _error = null; });
    final svc = context.read<AppState>().service;
    if (svc == null) {
      if (mounted) setState(() { _loading = false; _error = 'Not connected to server'; });
      return;
    }
    try {
      final fromMidnight = _midnight(_from);
      final toEndOfDay   = DateTime(_to.year, _to.month, _to.day, 23, 59, 59);
      final t = await svc.getTrips(
        deviceId: widget.device.id,
        from: fromMidnight,
        to: toEndOfDay,
      );
      if (mounted) setState(() => _trips = t);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: _today(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: AppColors.primary)),
        child: child!),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) _from = _midnight(picked); 
        else        _to   = _midnight(picked); 
      });
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalDist = _trips.fold(0.0, (s, t) => s + t.distance);
    final totalDur  = _trips.fold(0,   (s, t) => s + t.duration);

    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('QUICK SELECT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text4Of(context), letterSpacing: 0.6)),
          const SizedBox(height: 10),
          SingleChildScrollView(scrollDirection: Axis.horizontal,
            child: Row(children: [
              _QuickBtn('Today', () {
                final today = _midnight(_today());
                setState(() { _from = today; _to = today; });
                _load();
              }),
              _QuickBtn('Yesterday', () {
                final y = _midnight(_today().subtract(const Duration(days: 1)));
                setState(() { _from = y; _to = y; });
                _load();
              }),
              _QuickBtn('This Week', () {
                final now = _today();
                setState(() {
                  _from = _midnight(now.subtract(Duration(days: now.weekday - 1)));
                  _to   = _midnight(now);
                });
                _load();
              }),
              _QuickBtn('Last Week', () {
                final now   = _today();
                final start = _midnight(now.subtract(Duration(days: now.weekday + 6)));
                setState(() {
                  _from = start;
                  _to   = _midnight(start.add(const Duration(days: 6)));
                });
                _load();
              }),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('START DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text4Of(context), letterSpacing: 0.6)),
              const SizedBox(height: 6),
              TvFocusable(
                ringRadius: 12,
                onActivate: () => _pickDate(true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: AppColors.insetChip(context), borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.insetChipBorder(context))),
                  child: Row(children: [
                    const Icon(Icons.calendar_month_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(fmtDateShort(_from), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text1Of(context))),
                  ]),
                ),
              ),
            ])),
            Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
              child: Icon(Icons.arrow_forward_rounded, color: AppColors.text4Of(context), size: 16)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('END DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text4Of(context), letterSpacing: 0.6)),
              const SizedBox(height: 6),
              TvFocusable(
                ringRadius: 12,
                onActivate: () => _pickDate(false),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: AppColors.insetChip(context), borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.insetChipBorder(context))),
                  child: Row(children: [
                    const Icon(Icons.calendar_month_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(fmtDateShort(_to), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text1Of(context))),
                  ]),
                ),
              ),
            ])),
          ]),
        ]),
      ),
      const SizedBox(height: 14),

      // Complete Playback Action Button
      SizedBox(
        width: double.infinity,
        height: 46,
        child: OutlinedButton.icon(
          onPressed: () {
            Navigator.push(context, MaterialPageRoute(
              builder: (_) => HistoryScreen(
                device: widget.device, 
                jumpToTrip: null,
                initialDate: _from,
                initialEndDate: _to,
              )));
          },
          icon: const Icon(Icons.play_circle_outline_rounded, size: 16),
          label: const Text(
            'Complete History Playback',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'Inter'),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4), width: 1.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: AppColors.primary.withValues(alpha: 0.02),
          ),
        ),
      ),
      const SizedBox(height: 16),

      Text('Trips History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text1Of(context))),
      const SizedBox(height: 10),

      // Summary
      if (_trips.isNotEmpty) GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        glowColor: AppColors.electricBlue,
        glowOpacity: 0.10,
        child: Row(children: [
          Expanded(child: _TripStat('Total Trips',    '${_trips.length}',   AppColors.electricBlue)),
          Container(width: 1, height: 36, color: AppColors.electricBlue.withValues(alpha: 0.2)),
          Expanded(child: _TripStat('Total Distance', fmtKm(totalDist),     AppColors.electricBlue)),
          Container(width: 1, height: 36, color: AppColors.electricBlue.withValues(alpha: 0.2)),
          Expanded(child: _TripStat('Total Time',     fmtDuration(totalDur), AppColors.electricBlue)),
        ]),
      ),
      const SizedBox(height: 10),

      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(32),
        child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2))),

      if (!_loading && _error != null) Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.red.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.red.withValues(alpha: 0.25)),
        ),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.red),
            const SizedBox(width: 10),
            Expanded(child: Text(_error!,
              style: const TextStyle(fontSize: 13, color: AppColors.red))),
          ]),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.red,
              side: BorderSide(color: AppColors.red.withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          )),
        ]),
      ),

      ..._trips.map((t) => _TripCard(trip: t, onReplay: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) =>
          HistoryScreen(device: widget.device, jumpToTrip: t)));
      })),

      if (!_loading && _error == null && _trips.isEmpty) Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('No trips in this period', style: TextStyle(color: AppColors.text3Of(context))))),
    ]);
  }
}

class _TripCard extends StatelessWidget {
  final Trip trip;
  final VoidCallback onReplay;
  const _TripCard({required this.trip, required this.onReplay});
  @override
  Widget build(BuildContext context) {
    final startLocal = trip.startTime?.toLocal();
    final endLocal   = trip.endTime?.toLocal();
    final dateStr = startLocal != null
      ? '${startLocal.month}/${startLocal.day}/${startLocal.year} ${fmtTimeOnly(trip.startTime)}'
      : '—';
    final endStr = endLocal != null
      ? fmtTimeOnly(trip.endTime)
      : '—';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 36, height: 36,
            decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: const Icon(Icons.route_rounded, color: AppColors.electricBlue, size: 16)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dateStr,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text1Of(context))),
            Text('End: $endStr',
              style: TextStyle(fontSize: 12, color: AppColors.text3Of(context))),
          ])),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _TripInfo('Distance', '${trip.distanceKm.toStringAsFixed(1)} km'),
          const SizedBox(width: 16),
          _TripInfo('Duration', trip.durationStr),
          const SizedBox(width: 16),
          _TripInfo('Max Spd',  '${trip.maxSpeedKmh.round()} km/h'),
        ]),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: onReplay,
          icon: const Icon(Icons.play_circle_outline_rounded, size: 16),
          label: const Text('Replay on Map'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 10),
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        )),
      ]),
    ));
  }
}

class _TripInfo extends StatelessWidget {
  final String label, value;
  const _TripInfo(this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: TextStyle(fontSize: 11, color: AppColors.text4Of(context))),
    Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text1Of(context))),
  ]);
}

class _TripStat extends StatelessWidget {
  final String label, value; final Color color;
  const _TripStat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(label, style: TextStyle(fontSize: 11, color: AppColors.text3Of(context))),
    const SizedBox(height: 4),
    Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
  ]);
}

class _QuickBtn extends StatelessWidget {
  final String label; final VoidCallback onTap;
  const _QuickBtn(this.label, this.onTap);
  @override
  Widget build(BuildContext context) => TvFocusable(
    ringRadius: 20,
    onActivate: onTap,
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: AppColors.insetChip(context), borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.insetChipBorder(context) == Colors.transparent ? AppColors.divider : AppColors.insetChipBorder(context))),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2Of(context))),
    ),
  );
}

// ══════════════════ TAB 2: VEHICLE ALERTS ═════════════════════════════════
// One list, one terminology ("Alerts"). Rows are lightweight cards — no map
// per row (a FlutterMap instance + tile requests per row made long lists
// slow and swallowed scroll gestures). Location is a tap away via the maps
// app button.
class _VehicleAlertsTab extends StatelessWidget {
  final Device device;
  const _VehicleAlertsTab({required this.device});
  @override
  Widget build(BuildContext context) {
    final state  = context.watch<AppState>();
    final events = state.events.where((e) => e.deviceId == device.id).toList();
    if (events.isEmpty) {
      return const Center(child: EmptyState(icon: Icons.notifications_none_rounded, message: 'No alerts for this vehicle'));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: events.length,
      itemBuilder: (_, i) => _VehicleAlertRow(event: events[i], deviceName: device.name),
    );
  }
}

class _VehicleAlertRow extends StatelessWidget {
  final AppEvent event;
  final String deviceName;
  const _VehicleAlertRow({required this.event, required this.deviceName});
  @override
  Widget build(BuildContext context) {
    final meta  = eventMeta(event.type);
    final col   = Color(meta['color'] as int);
    final spd   = event.speedKmh != null ? '${event.speedKmh!.round()} km/h' : null;
    final hasLoc = event.hasLocation;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(color: col.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppRadius.small)),
            child: Icon(meta['icon'] as IconData, color: AppColors.readable(context, col), size: AppIconSize.lg)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(meta['label'] as String, style: AppText.subheading(context)),
            const SizedBox(height: 2),
            Text(fmtDateTime(event.serverTime ?? event.eventTime), style: AppText.caption(context)),
            if (spd != null) ...[
              const SizedBox(height: 4),
              Row(children: [
                Icon(Icons.speed_rounded, size: AppIconSize.sm, color: AppColors.text3Of(context)),
                const SizedBox(width: 4),
                Text(spd, style: AppText.secondary(context)),
              ]),
            ],
            if (hasLoc) ...[
              const SizedBox(height: 4),
              Row(children: [
                Icon(Icons.location_on_outlined, size: AppIconSize.sm, color: AppColors.text3Of(context)),
                const SizedBox(width: 4),
                Flexible(child: Text('${event.latitude!.toStringAsFixed(4)}, ${event.longitude!.toStringAsFixed(4)}',
                  style: AppText.secondary(context))),
              ]),
            ],
          ])),
          if (hasLoc)
            AppIconButton(
              icon: Icons.open_in_new_rounded,
              tooltip: 'Open alert location in maps',
              filled: false,
              color: AppColors.linkOf(context),
              onPressed: () => openInGoogleMaps(context, event.latitude!, event.longitude!, label: deviceName),
            ),
        ]),
      ),
    );
  }
}

// ══════════════════ TAB 3: REPORTS ════════════════════════════════════════
class _ReportsTab extends StatefulWidget {
  final Device device;
  const _ReportsTab({required this.device});
  @override State<_ReportsTab> createState() => _ReportsTabState();
}
class _ReportsTabState extends State<_ReportsTab> {
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  DateTime _to   = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day, 23, 59, 59);

  // Six tiles, six real backends — every one of these maps to an actual
  // GET /api/reports/* or /api/events endpoint (see ReportViewerScreen);
  // nothing here is placeholder data. "Fleet Summary" was renamed to
  // "Stop Report" because there's no fleet-wide report endpoint to back
  // it on a single-vehicle screen — GET /api/reports/stops for this one
  // device is real and more useful here than a fabricated fleet number.
  static const _reports = [
    {'icon': Icons.directions_car_rounded, 'label': 'Vehicle Master', 'color': 0xFF9B7CF0, 'bg': 0xFFF5F3FF, 'kind': ReportKind.master},
    {'icon': Icons.pause_circle_outline_rounded, 'label': 'Stop Report',   'color': 0xFF78869C, 'bg': 0xFFF1F5F9, 'kind': ReportKind.stops},
    {'icon': Icons.calendar_month_rounded, 'label': 'Daily Summary',  'color': 0xFF356DFF, 'bg': 0xFFDBEAFE, 'kind': ReportKind.summary},
    {'icon': Icons.route_rounded,          'label': 'Trip Report',    'color': 0xFF16B978, 'bg': 0xFFDCFCE7, 'kind': ReportKind.trips},
    {'icon': Icons.speed_rounded,          'label': 'Speed Report',   'color': 0xFFE9A23B, 'bg': 0xFFFEF3C7, 'kind': ReportKind.speed},
    {'icon': Icons.warning_amber_rounded,  'label': 'Alert Report',   'color': 0xFFEF5350, 'bg': 0xFFFEE2E2, 'kind': ReportKind.alerts},
  ];

  void _openReport(ReportKind kind, String label) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ReportViewerScreen(
      device: widget.device,
      kind: kind,
      title: label,
      from: _from,
      to: _to,
    )));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('QUICK SELECT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text4Of(context), letterSpacing: 0.6)),
        const SizedBox(height: 10),
        SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: Row(children: [
            _QuickBtn('Today',     () { final n = DateTime.now(); setState(() { _from = DateTime(n.year, n.month, n.day); _to = DateTime(n.year, n.month, n.day, 23, 59, 59); }); }),
            _QuickBtn('Yesterday', () { final y = DateTime.now().subtract(const Duration(days: 1)); setState(() { _from = DateTime(y.year, y.month, y.day); _to = DateTime(y.year, y.month, y.day, 23, 59, 59); }); }),
            _QuickBtn('This Week', () { final n = DateTime.now(); final s = n.subtract(Duration(days: n.weekday - 1)); setState(() { _from = DateTime(s.year, s.month, s.day); _to = DateTime(n.year, n.month, n.day, 23, 59, 59); }); }),
            _QuickBtn('Last Week', () { final n = DateTime.now(); final s = n.subtract(Duration(days: n.weekday + 6)); final e = s.add(const Duration(days: 6)); setState(() { _from = DateTime(s.year, s.month, s.day); _to = DateTime(e.year, e.month, e.day, 23, 59, 59); }); }),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _DateBtn(label: 'START DATE', date: _from, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: _from, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now());
            // showDatePicker returns midnight of the picked day, which is
            // exactly what a range *start* should be — no adjustment needed.
            if (p != null) setState(() => _from = p);
          })),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Icon(Icons.arrow_forward_rounded, color: AppColors.text4Of(context), size: 16)),
          Expanded(child: _DateBtn(label: 'END DATE', date: _to, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: _to, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now());
            // Unlike start, a range *end* needs to reach 23:59:59, not
            // midnight — showDatePicker returns midnight, which would
            // otherwise silently exclude the entire picked day's data from
            // every report below.
            if (p != null) setState(() => _to = DateTime(p.year, p.month, p.day, 23, 59, 59));
          })),
        ]),
      ]),
    ),
    const SizedBox(height: 16),
    Text('Functional Reports', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text1Of(context))),
    const SizedBox(height: 12),
    LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 12) / 2;
      return Wrap(spacing: 12, runSpacing: 12,
        children: _reports.map((r) {
        final col = Color(r['color'] as int);
        final bg  = col.withValues(alpha: 0.16);
        final label = r['label'] as String;
        return SizedBox(width: w, child: GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
          onTap: () => _openReport(r['kind'] as ReportKind, label),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 52, height: 52, decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(r['icon'] as IconData, color: AppColors.readable(context, col), size: AppIconSize.lg)),
            const SizedBox(height: 12),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text1Of(context)), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text('View report', style: TextStyle(fontSize: AppType.caption, color: AppColors.linkOf(context), fontWeight: FontWeight.w600)),
          ]),
        ));
      }).toList());
    }),
  ]);
}

class _DateBtn extends StatelessWidget {
  final String label; final DateTime date; final VoidCallback onTap;
  const _DateBtn({required this.label, required this.date, required this.onTap});
  @override
  Widget build(BuildContext context) => TvFocusable(
    ringRadius: 12,
    onActivate: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.insetChip(context), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.insetChipBorder(context))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text4Of(context), letterSpacing: 0.6)),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.calendar_month_rounded, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(fmtDateShort(date), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text1Of(context))),
        ]),
      ]),
    ),
  );
}

// ══════════════════ TAB 4: SENSORS ════════════════════════════════════════
// Only real readings are shown. A value the device did not report is "—"
// (never 0, never a guessed state); health is derived from the real status.
class _SensorTab extends StatelessWidget {
  final Device device;
  const _SensorTab({required this.device});

  static String? _volts(double? v) => v == null ? null : '${v.toStringAsFixed(1)} V';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pos   = state.posFor(device.id);
    final st    = state.statusFor(device);
    final attrs = pos?.attributes ?? {};
    final rssi  = pos?.rssi;
    final sat   = pos?.satellites;
    final ign   = pos?.ignition;
    final blocked = pos?.blocked;
    final odo   = pos?.odometer;
    final hrs   = pos?.hours;
    final din1  = pos?.digitalInput1;
    final charge = pos?.charging;

    Widget grid(List<Widget> tiles) => LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 520 ? 3 : 2;
      final w = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (final t in tiles) SizedBox(width: w, child: t),
      ]);
    });

    return ListView(padding: const EdgeInsets.all(16), children: [
      if (pos == null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: AppColors.text3Of(context)),
              const SizedBox(width: 10),
              Expanded(child: Text('This vehicle has not reported any telemetry yet.', style: AppText.secondary(context))),
            ]),
          ),
        ),

      _SensorGroup(
        icon: Icons.battery_charging_full_rounded,
        color: AppColors.successGreen,
        title: 'Power & battery',
        children: [
          grid([
            SensorTile(icon: Icons.electric_bolt_rounded, label: 'External battery', value: _volts(pos?.power), color: AppColors.warningAmber),
            SensorTile(icon: Icons.battery_5_bar_rounded, label: 'Internal battery', value: _volts(pos?.batteryVoltage), color: AppColors.successGreen),
            SensorTile(icon: Icons.bolt_rounded, label: 'Charging',
              value: charge == null ? null : (charge ? 'Charging' : 'Not charging'), color: AppColors.warningAmber),
          ]),
        ],
      ),
      const SizedBox(height: 14),

      _SensorGroup(
        icon: Icons.wifi_rounded,
        color: AppColors.cyan,
        title: 'Connectivity',
        children: [
          grid([
            SensorTile(icon: Icons.signal_cellular_alt_rounded, label: 'Network signal',
              value: rssi == null ? null : '$rssi% (${((rssi / 100) * 5).round()}/5 bars)', color: AppColors.cyan),
            // Real connection state from the same status the rest of the app uses.
            SensorTile(icon: Icons.link_rounded, label: 'Connection', value: statusLabel(st), color: AppColors.forStatus(st)),
            SensorTile(icon: Icons.memory_rounded, label: 'Terminal info',
              value: attrs['terminalInfo']?.toString(), color: AppColors.expired),
          ]),
        ],
      ),
      const SizedBox(height: 14),

      _SensorGroup(
        icon: Icons.navigation_rounded,
        color: AppColors.warningAmber,
        title: 'GPS & motion',
        children: [
          grid([
            SensorTile(icon: Icons.speed_rounded, label: 'Speed',
              value: pos == null ? null : '${pos.speedKmh.round()} km/h', color: AppColors.electricBlue),
            SensorTile(icon: Icons.explore_rounded, label: 'Course',
              value: pos == null ? null : '${pos.course.round()}° ${_bearing(pos.course)}', color: AppColors.warningAmber),
            SensorTile(icon: Icons.satellite_alt_rounded, label: 'GPS satellites',
              value: sat == null ? null : '$sat', color: AppColors.expired),
            SensorTile(icon: Icons.gps_fixed_rounded, label: 'GPS fix',
              value: pos == null ? null : (pos.valid ? 'Valid' : 'No fix'),
              color: pos != null && !pos.valid ? AppColors.criticalRed : AppColors.successGreen),
          ]),
          if (pos != null) ...[
            const SizedBox(height: 12),
            Semantics(
              button: true,
              label: 'Open coordinates in maps',
              excludeSemantics: true,
              child: TvFocusable(
                ringRadius: AppRadius.small,
                onActivate: () => openInGoogleMaps(context, pos.latitude, pos.longitude, label: device.name),
                child: Container(
                  constraints: const BoxConstraints(minHeight: kMinTapTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: AppColors.insetChip(context), borderRadius: BorderRadius.circular(AppRadius.small),
                    border: Border.all(color: AppColors.borderOf(context))),
                  child: Row(children: [
                    Icon(Icons.public_rounded, size: AppIconSize.md, color: AppColors.linkOf(context)),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}',
                      style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.linkOf(context)))),
                    Icon(Icons.open_in_new_rounded, size: AppIconSize.sm, color: AppColors.linkOf(context)),
                  ]),
                ),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 14),

      _SensorGroup(
        icon: Icons.handyman_rounded,
        color: AppColors.expired,
        title: 'Relays & diagnostics',
        children: [
          grid([
            SensorTile(icon: Icons.vpn_key_rounded, label: 'Ignition',
              value: ign == null ? null : (ign ? 'On' : 'Off'),
              color: ign == true ? AppColors.successGreen : AppColors.offline),
            // Same wording/colours as the Commands tab: red = immobilized.
            SensorTile(icon: blocked == true ? Icons.lock_rounded : Icons.lock_open_rounded, label: 'Immobilizer',
              value: blocked == null ? null : (blocked ? 'Immobilized' : 'Not immobilized'),
              caption: blocked == null ? 'Not reported by device' : null,
              color: blocked == true ? AppColors.criticalRed : AppColors.successGreen),
            SensorTile(icon: Icons.speed_rounded, label: 'Odometer',
              value: odo == null ? null : '${(odo / 1000).toStringAsFixed(1)} km', color: AppColors.electricBlue),
            SensorTile(icon: Icons.timer_rounded, label: 'Engine hours',
              value: hrs == null ? null : '${hrs.toStringAsFixed(1)} h', color: AppColors.electricBlue),
            SensorTile(icon: Icons.input_rounded, label: 'Digital input 1',
              value: din1 == null ? null : (din1 ? 'High (1)' : 'Low (0)'), color: AppColors.offline),
          ]),
        ],
      ),
      const SizedBox(height: 24),
    ]);
  }

  String _bearing(double c) {
    const dirs = ['N','NE','E','SE','S','SW','W','NW'];
    return dirs[((c + 22.5) ~/ 45) % 8];
  }
}

class _SensorGroup extends StatelessWidget {
  final IconData icon; final Color color;
  final String title; final List<Widget> children;
  const _SensorGroup({required this.icon, required this.color, required this.title, required this.children});
  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
          child: Icon(icon, color: AppColors.readable(context, color), size: AppIconSize.lg)),
        const SizedBox(width: 12),
        Expanded(child: Semantics(header: true, child: Text(title, style: AppText.title(context)))),
      ]),
      const SizedBox(height: 14),
      ...children,
    ]),
  );
}

// ══════════════════ TAB 5: COMMANDS ═══════════════════════════════════════
// Remote Immobilization — backed by POST/GET /api/devices/:id/commands
// (backend/src/routes/devices.js). Sending is admin-only server-side;
// non-admins get a read-only view of history/state instead of buttons
// that would just 403.
//
// "Immobilized" state shown here is inferred from the latest command's
// status (queued/sent/acked/failed), not live telemetry — no protocol
// decoder reports a live relay-state IO yet (see Position.blocked's doc
// comment in api_models.dart). If that ever lands, prefer pos.blocked
// when non-null and fall back to command history as done below.
class _CommandsTab extends StatefulWidget {
  final Device device;
  const _CommandsTab({required this.device});
  @override State<_CommandsTab> createState() => _CommandsTabState();
}
class _CommandsTabState extends State<_CommandsTab> {
  List<Command> _commands = [];
  bool _loading = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final svc = context.read<AppState>().service;
    if (svc == null) {
      if (mounted) setState(() { _loading = false; _error = 'Not connected to server'; });
      return;
    }
    try {
      final c = await svc.getCommands(widget.device.id);
      if (mounted) setState(() => _commands = c);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    }
    if (mounted) setState(() => _loading = false);
  }

  // Best-effort current state: the most recent command's type, as long as
  // it isn't 'failed' (a failed attempt never changed the vehicle's actual
  // state, so it shouldn't flip the indicator).
  bool? get _isBlocked {
    final pos = Provider.of<AppState>(context, listen: false).posFor(widget.device.id);
    if (pos?.blocked != null) return pos!.blocked;
    for (final c in _commands) {
      if (c.status == 'failed') continue;
      return c.isEngineStop;
    }
    return null;
  }

  Future<void> _send(String type) async {
    final appState = context.read<AppState>();
    final svc = appState.service;
    if (svc == null || _sending) return;

    final isStop = type == 'engineStop';
    // Immobilizing a moving vehicle can be dangerous — call it out explicitly.
    final livePos = appState.posFor(widget.device.id);
    final movingKmh = (livePos != null && livePos.speedKmh >= 5) ? livePos.speedKmh.round() : null;
    final message = isStop
        ? 'This cuts the ignition/fuel relay on ${widget.device.name}.'
          '${movingKmh != null ? '\n\n⚠ The vehicle is currently moving at $movingKmh km/h. Cutting the engine at speed can cause loss of control. Only continue if it is safe to do so.' : '\n\nMake sure the vehicle is stationary and safe to stop.'}'
        : 'This restores the ignition/fuel relay on ${widget.device.name}.';
    final confirmed = await showConfirmDialog(
      context,
      title: isStop ? 'Immobilize engine?' : 'Restore engine?',
      message: message,
      confirmLabel: isStop ? 'Confirm cut' : 'Confirm restore',
      destructive: isStop,
      icon: isStop ? Icons.warning_amber_rounded : Icons.lock_open_rounded,
    );
    if (!confirmed || !mounted) return;

    // Biometric safety confirmation if available
    if (appState.biometricAvailable && appState.biometricEnabled) {
      final authOk = await appState.authenticateWithBiometrics(
        reason: 'Authorize remote ${isStop ? "engine cut" : "engine restore"} for ${widget.device.name}',
      );
      if (!authOk) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Biometric authorization failed or cancelled.')),
          );
        }
        return;
      }
    }

    setState(() => _sending = true);
    try {
      final cmd = await svc.sendCommand(widget.device.id, type);
      if (mounted) {
        final verb = isStop ? 'Immobilize' : 'Restore';
        final msg = switch (cmd.status) {
          'sent'   => '$verb command sent to device.',
          'acked'  => '$verb command acknowledged by tracker.',
          'failed' => '$verb command failed: ${cmd.error ?? "unknown error"}',
          _        => '$verb command queued — will execute upon tracker connection.',
        };
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
      await _load();
    } on ApiValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Command rejected: ${e.message}'),
        ));
      }
    } on ApiAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
        ));
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  Color _statusColor(String status) => switch (status) {
    'acked' => AppColors.successGreen,
    'sent' => AppColors.electricBlue,
    'failed' => AppColors.criticalRed,
    _ => AppColors.warningAmber, // queued
  };

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AppState>().session?.administrator ?? false;
    final blocked = _isBlocked;
    // One colour language everywhere: red = immobilized, green = free.
    final stateColor = blocked == null
        ? AppColors.offline
        : (blocked ? AppColors.criticalRed : AppColors.successGreen);

    return ListView(padding: const EdgeInsets.all(16), children: [
      Semantics(header: true, child: Text('Remote immobilization', style: AppText.heading(context))),
      const SizedBox(height: 14),

      if (!isAdmin) GlassCard(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: AppColors.readable(context, AppColors.warningAmber)),
          const SizedBox(width: 10),
          Expanded(child: Text(
            'Sending immobilizer commands requires an admin account. You can still view status and history below.',
            style: AppText.secondary(context),
          )),
        ]),
      ),

      GlassCard(
        padding: const EdgeInsets.all(16),
        glowColor: stateColor,
        child: Row(children: [
          Icon(blocked == true ? Icons.lock_rounded : Icons.lock_open_rounded,
            size: AppIconSize.xl, color: AppColors.readable(context, stateColor)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              blocked == null ? 'Immobilizer state unknown' : (blocked ? 'Engine immobilized' : 'Engine not immobilized'),
              style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700,
                color: blocked == null ? AppColors.text2Of(context) : AppColors.readable(context, stateColor)),
            ),
            Text(
              blocked == null
                  ? 'No commands sent yet for this vehicle.'
                  : 'Based on the latest command sent — not a live device reading.',
              style: AppText.caption(context),
            ),
          ])),
        ]),
      ),
      const SizedBox(height: 14),

      if (isAdmin) ...[
        AppButton(
          label: 'Immobilize engine',
          icon: Icons.lock_rounded,
          kind: AppButtonKind.danger,
          loading: _sending,
          onPressed: () => _send('engineStop'),
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Restore engine relay',
          icon: Icons.lock_open_rounded,
          loading: _sending,
          onPressed: () => _send('engineResume'),
        ),
        const SizedBox(height: 8),
        Center(child: Text('Commands are queued and sent once the device is connected.',
          textAlign: TextAlign.center, style: AppText.caption(context))),
      ],
      const SizedBox(height: 20),

      Row(children: [
        Expanded(child: Semantics(header: true, child: Text('Command history', style: AppText.title(context)))),
        AppIconButton(icon: Icons.refresh_rounded, tooltip: 'Refresh command history',
          filled: false, onPressed: _loading ? null : _load),
      ]),
      const SizedBox(height: 6),

      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(24),
        child: CircularProgressIndicator(strokeWidth: 2))),

      if (!_loading && _error != null) Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Icon(Icons.error_outline_rounded, size: AppIconSize.md, color: AppColors.readable(context, AppColors.criticalRed)),
          const SizedBox(width: 8),
          Expanded(child: Text(_error!, style: TextStyle(color: AppColors.readable(context, AppColors.criticalRed), fontSize: AppType.secondary))),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ]),
      ),

      if (!_loading && _error == null && _commands.isEmpty) Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text('No commands sent yet.', style: AppText.secondary(context))),
      ),

      if (!_loading) ..._commands.map((c) {
        final sc = _statusColor(c.status);
        return GlassCard(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Icon(c.isEngineStop ? Icons.lock_rounded : Icons.lock_open_rounded,
              size: AppIconSize.md, color: c.isEngineStop
                ? AppColors.readable(context, AppColors.criticalRed) : AppColors.readable(context, AppColors.successGreen)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.isEngineStop ? 'Immobilize' : 'Restore', style: AppText.subheading(context)),
              // Local, formatted time — not a raw DateTime.toString().
              if (c.createdAt != null) Text(fmtDateTime(c.createdAt), style: AppText.caption(context)),
              if (c.status == 'queued') Text('Waiting for device to connect',
                style: TextStyle(fontSize: AppType.caption, color: AppColors.readable(context, AppColors.warningAmber))),
              if (c.status == 'failed') Text(c.error ?? 'Device never connected — retry budget exhausted',
                style: TextStyle(fontSize: AppType.caption, color: AppColors.readable(context, AppColors.criticalRed))),
            ])),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: sc.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadius.chip),
              ),
              child: Text(c.status.toUpperCase(),
                style: TextStyle(fontSize: AppType.min, fontWeight: FontWeight.w700, color: AppColors.readable(context, sc))),
            ),
          ]),
        );
      }),
    ]);
  }
}

// ── Shared helpers ──────────────────────────────────────────────────────────
class _DetailRow extends StatelessWidget {
  final String label, value; final Color? valueColor; final bool bold;
  const _DetailRow(this.label, this.value, {this.valueColor, this.bold = false});
  @override
  Widget build(BuildContext context) => Row(children: [
    Text(label, style: AppText.secondary(context)),
    const SizedBox(width: 12),
    Expanded(child: Text(value, textAlign: TextAlign.right,
      style: TextStyle(fontSize: AppType.bodySm, fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
        color: valueColor ?? AppColors.text1Of(context)))),
  ]);
}

class _SpeedArc extends StatelessWidget {
  final double speed;
  final bool known;
  const _SpeedArc({required this.speed, this.known = true});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      height: 140,
      child: CustomPaint(
        painter: _ArcPainter(speed, isDark: isDark),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(known ? '${speed.round()}' : kNoValue, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w700, color: AppColors.text1Of(context), height: 1)),
              Text('km/h', style: AppText.secondary(context)),
              const SizedBox(height: 12), 
            ],
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double speed;
  final bool isDark;
  _ArcPainter(this.speed, {this.isDark = false});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - 20;
    final r = size.height - 40; 
    
    const startAngle = math.pi;
    const sweep = math.pi;
    final arcRect = Rect.fromCircle(center: Offset(cx, cy), radius: r);

    // Track Background
    canvas.drawArc(
      arcRect, 
      startAngle, 
      sweep, 
      false,
      Paint()
        ..color = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E7EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
    );

    // Track Active Fill Progress
    final pct = (speed / 200).clamp(0.0, 1.0);
    if (pct > 0) {
      canvas.drawArc(
        arcRect, 
        startAngle, 
        sweep * pct, 
        false,
        Paint()
          ..color = speed > 100 
              ? AppColors.criticalRed
              : speed > 60 
                  ? AppColors.warningAmber
                  : AppColors.electricBlue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
      );
    }

    // Ticks & Overlay Values
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final v in [0, 100, 200]) {
      final a = startAngle + sweep * (v / 200);
      
      tp..text = TextSpan(
        text: '$v', 
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFF8B9AB8) : const Color(0xFF94A3B8))
      )..layout();
      
      canvas.drawLine(
        Offset(cx + (r - 12) * math.cos(a), cy + (r - 12) * math.sin(a)),
        Offset(cx + (r - 2) * math.cos(a), cy + (r - 2) * math.sin(a)),
        Paint()..color = isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFCBD5E1)..strokeWidth = 2.0
      );
      
      final textRadius = r + 14;
      canvas.save();
      canvas.translate(cx + textRadius * math.cos(a), cy + textRadius * math.sin(a));
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override bool shouldRepaint(_ArcPainter o) => o.speed != speed || o.isDark != isDark;
}