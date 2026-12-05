// lib/screens/home_screen.dart — v5 (glassmorphism + Android TV D-pad)
// Floating glass bottom nav: Dashboard | Vehicles | Map | Alerts | Settings
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import '../widgets/glass_widgets.dart';
import 'dashboard_screen.dart';
import 'vehicles_screen.dart';
import 'map_screen.dart';
import 'alerts_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  /// The AppState we've subscribed to — kept as a field so dispose() can
  /// unsubscribe, since the provider may not be readable during teardown.
  AppState? _state;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.read<AppState>();
    if (identical(state, _state)) return;
    _state?.removeListener(_onPendingTab);
    _state = state..addListener(_onPendingTab);
    // A notification tapped during a cold start can raise its request before
    // this screen is ever built, so no change event will be waiting for us.
    // Look for a stale one on the first build instead.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onPendingTab();
    });
  }

  /// Reacts to AppState changes — specifically the one raised when a push
  /// notification is tapped (AppState.handlePushNavigation asks for the Alerts
  /// tab). Deferred a frame because this listener can fire while the framework
  /// is mid-build, where setState() would assert.
  void _onPendingTab() {
    final pending = _state?.takeRequestedHomeTab();
    if (pending == null || pending == _tab) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _switchTab(pending);
    });
  }

  // One focus scope per tab. IndexedStack keeps all five tabs alive, and
  // Flutter's Visibility.maintain (which it uses for hidden children) only
  // applies Opacity + IgnorePointer — hidden tabs therefore stay *focusable*.
  // On a D-pad that means arrow keys happily walk into a screen the user
  // cannot see. Wrapping each page in its own scope and keeping non-selected
  // ones Offstage fixes that, and lets us move focus into the new tab on
  // switch instead of dropping it.
  late final List<FocusScopeNode> _tabScopes =
      List.generate(5, (i) => FocusScopeNode(debugLabel: 'tab$i'));

  @override
  void dispose() {
    _state?.removeListener(_onPendingTab);
    for (final node in _tabScopes) {
      node.dispose();
    }
    super.dispose();
  }

  void _switchTab(int index) {
    if (index == _tab) return;
    setState(() => _tab = index);
    if (!TvPlatform.isTv) return;
    // Put focus inside the newly shown tab, otherwise the previously focused
    // node is Offstaged and the remote appears dead until the user presses
    // a direction key.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tabScopes[index].requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final unread = state.unreadEventCount;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTv = TvPlatform.isTv;

    final pages = [
      DashboardScreen(onSeeAllAlerts: () => _switchTab(3), onSeeMap: () => _switchTab(2)),
      const VehiclesScreen(),
      const MapScreen(),
      const AlertsScreen(),
      const SettingsScreen(),
    ];

    final body = isTv
        ? IndexedStack(
            index: _tab,
            children: [
              for (var i = 0; i < pages.length; i++)
                Offstage(
                  offstage: i != _tab,
                  child: FocusScope(node: _tabScopes[i], child: pages[i]),
                ),
            ],
          )
        : IndexedStack(index: _tab, children: pages);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Icon contrast only. Bar *colours* are deliberately left unset:
      // `statusBarColor` and `systemNavigationBarColor` are forwarded to
      // Window.setStatusBarColor / Window.setNavigationBarColor, which are
      // deprecated and no-ops once the app targets Android 15 (SDK 35).
      // Edge-to-edge already makes both bars transparent, so setting them here
      // changed nothing visually — it only tripped Google Play's deprecation
      // check.
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        // Docked (non-floating) bottom bar: the body ends above it, so
        // screens never have content or map controls hidden behind the nav.
        backgroundColor: AppColors.bg(context),
        body: body,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            border: Border(top: BorderSide(color: AppColors.borderOf(context))),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: isTv ? 72 : AppControl.navHeight,
              child: Row(children: [
                _NavItem(icon: Icons.dashboard_rounded,      label: 'Dashboard', selected: _tab == 0, onTap: () => _switchTab(0)),
                _NavItem(icon: Icons.directions_car_rounded, label: 'Vehicles',  selected: _tab == 1, onTap: () => _switchTab(1)),
                _NavItem(icon: Icons.map_rounded,            label: 'Map',       selected: _tab == 2, onTap: () => _switchTab(2)),
                _NavItem(icon: Icons.notifications_rounded,  label: 'Alerts',    selected: _tab == 3,
                  badge: unread > 0 ? (unread > 99 ? '99+' : '$unread') : null,
                  onTap: () => _switchTab(3)),
                _NavItem(icon: Icons.settings_rounded,       label: 'Settings',  selected: _tab == 4, onTap: () => _switchTab(4)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final String? badge;
  final VoidCallback onTap;
  const _NavItem({required this.icon, required this.label, required this.selected, this.badge, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final activeColor = AppColors.isDark(context) ? AppColors.brightBlue : AppColors.primaryDark;
    final inactiveColor = AppColors.text3Of(context);
    final fg = selected ? activeColor : inactiveColor;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: badge == null ? label : '$label, $badge unread',
        excludeSemantics: true,
        child: TvFocusable(
          onActivate: onTap,
          ringRadius: AppRadius.card,
          focusScale: 1.04,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(clipBehavior: Clip.none, children: [
              AnimatedContainer(
                duration: AppMotion.fast,
                curve: AppMotion.easeOut,
                width: 56,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? AppColors.electricBlue.withValues(alpha: 0.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Icon(icon, size: AppIconSize.lg, color: fg),
              ),
              if (badge != null) Positioned(
                top: -4, right: 2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC62828),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppColors.surfaceOf(context), width: 1.5),
                  ),
                  child: Text(badge!, style: const TextStyle(fontSize: AppType.min, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1)),
                ),
              ),
            ]),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(
              fontSize: AppType.caption, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: fg)),
          ]),
        ),
      ),
    );
  }
}
