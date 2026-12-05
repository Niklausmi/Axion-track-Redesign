// lib/screens/settings_screen.dart — Settings (v2) + Notification preferences
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../utils/app_info.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import '../widgets/app_components.dart';
import '../widgets/glass_widgets.dart';
import 'geofences_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppInfo _info = AppInfo.fallback();

  @override
  void initState() {
    super.initState();
    // Real installed version/build (package_info_plus); fallback constant if
    // the platform call fails.
    AppInfo.load().then((v) { if (mounted) setState(() => _info = v); });
  }

  Future<void> _pickTvMode(AppState state) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('TV mode'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Switches to the large remote-friendly layout. '
              'The app restarts its layout immediately.', style: AppText.secondary(ctx)),
          ),
          for (final o in const [('auto', 'Auto-detect'), ('on', 'Always on'), ('off', 'Always off')])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, o.$1),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinTapTarget - 16),
                child: Align(alignment: Alignment.centerLeft, child: Text(o.$2)),
              ),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    await state.setTvMode(switch (choice) { 'on' => true, 'off' => false, _ => null });
  }

  Future<void> _signOut() async {
    final ok = await showConfirmDialog(context,
      title: 'Sign out?',
      message: 'You will need to sign in again to see your fleet.',
      confirmLabel: 'Sign out',
      destructive: true,
      icon: Icons.logout_rounded);
    if (!ok || !mounted) return;
    await context.read<AppState>().logout();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final sess  = state.session;
    final live  = state.wsConnected;
    final liveCol = AppColors.readable(context, live ? AppColors.successGreen : AppColors.criticalRed);

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(bottom: false, child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Semantics(header: true, child: Text('Settings', style: AppText.numberLg(context))),
          ),

          // Profile — solid surface, no gradient.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: GlassCard(
              radius: AppRadius.cardLg,
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.16), shape: BoxShape.circle),
                  child: Icon(Icons.person_rounded, color: AppColors.linkOf(context), size: AppIconSize.lg)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sess?.name ?? 'Account', style: AppText.title(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(sess?.email ?? kNoValue, style: AppText.secondary(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  _Badge(sess?.administrator == true ? 'Administrator' : 'User'),
                ])),
              ]),
            ),
          ),

          _SettingsSection(title: 'Fleet', items: [
            _SettingsRow(
              icon: Icons.directions_car_rounded, color: AppColors.electricBlue,
              label: 'Vehicles',
              trailing: Text('${state.devices.length}', style: AppText.body(context).copyWith(fontWeight: FontWeight.w700))),
            _SettingsRow(
              icon: live ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              color: live ? AppColors.successGreen : AppColors.criticalRed,
              label: 'Live connection',
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: liveCol, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(live ? 'Connected' : 'Reconnecting',
                  style: TextStyle(fontSize: AppType.secondary, fontWeight: FontWeight.w600, color: liveCol)),
              ])),
            _SettingsRow(
              icon: Icons.fence_rounded, color: AppColors.cyan,
              label: 'Geofences',
              trailing: Text('${state.geofences.length}', style: AppText.body(context).copyWith(fontWeight: FontWeight.w700)),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GeofencesScreen()))),
          ]),

          _SettingsSection(title: 'Notifications & account', items: [
            _SettingsRow(
              icon: Icons.notifications_rounded, color: AppColors.warningAmber,
              label: 'Notification preferences',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationSettingsScreen()))),
            _SettingsRow(
              icon: Icons.badge_rounded, color: AppColors.cyan,
              label: 'User ID',
              trailing: Text('#${sess?.id ?? kNoValue}', style: AppText.secondary(context))),
            _SettingsRow(
              icon: Icons.lock_reset_rounded, color: AppColors.successGreen,
              label: 'Change password',
              // No self-service endpoint exists; explain the real path.
              onTap: () => showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Change password'),
                  content: const Text('Password changes are handled by your fleet administrator. '
                    'Contact them to update the password for your Axion Track account.'),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got it'))],
                ),
              )),
          ]),

          _SettingsSection(title: 'Security', items: [
            _SettingsRow(
              icon: Icons.fingerprint_rounded, color: AppColors.electricBlue,
              label: 'Biometric login',
              trailing: !state.biometricAvailable
                ? Text('Unavailable', style: AppText.secondary(context))
                : Switch(value: state.biometricEnabled, onChanged: (v) => state.setBiometricEnabled(v))),
            _SettingsRow(
              icon: Icons.bookmark_rounded, color: AppColors.cyan,
              label: 'Remember me',
              // Delegated to AppState so the token is cleared from both the
              // Keystore and prefs.
              trailing: Switch(value: state.rememberMe, onChanged: (v) => state.setRememberMe(v))),
          ]),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text('APPEARANCE', style: AppText.label(context)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: GlassCard(
              padding: const EdgeInsets.all(6),
              child: Row(children: [
                _ThemeOption(label: 'System', icon: Icons.brightness_auto_rounded,
                  selected: state.themeMode == ThemeMode.system, onTap: () => state.setThemeMode(ThemeMode.system)),
                _ThemeOption(label: 'Light', icon: Icons.light_mode_rounded,
                  selected: state.themeMode == ThemeMode.light, onTap: () => state.setThemeMode(ThemeMode.light)),
                _ThemeOption(label: 'Dark', icon: Icons.dark_mode_rounded,
                  selected: state.themeMode == ThemeMode.dark, onTap: () => state.setThemeMode(ThemeMode.dark)),
              ]),
            ),
          ),

          _SettingsSection(title: 'About', items: [
            _SettingsRow(
              icon: Icons.info_outline_rounded, color: AppColors.electricBlue,
              label: 'Version',
              trailing: Text(_info.label, style: AppText.secondary(context))),
            // Opens a chooser instead of toggling on a single tap, so TV mode
            // cannot be switched on by accident.
            _SettingsRow(
              icon: Icons.tv_rounded, color: AppColors.warningAmber,
              label: 'TV mode',
              trailing: Text(TvPlatform.isTv ? 'On' : 'Off', style: AppText.secondary(context)),
              onTap: () => _pickTvMode(state)),
          ]),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: AppButton(
              label: 'Sign out',
              icon: Icons.logout_rounded,
              kind: AppButtonKind.danger,
              onPressed: _signOut,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Center(child: Text('Axion Track Technology · © 2026', style: AppText.caption(context))),
          ),
        ])),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  const _Badge(this.text);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppRadius.pill)),
    child: Text(text, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.linkOf(context))),
  );
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> items;
  const _SettingsSection({required this.title, required this.items});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Text(title.toUpperCase(), style: AppText.label(context)),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (int i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1) Divider(height: 1, indent: 68, color: AppColors.dividerOf(context)),
          ],
        ]),
      ),
    ),
  ]);
}

class _ThemeOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeOption({required this.label, required this.icon, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.text2Of(context);
    return Expanded(
      child: Semantics(
        button: true, selected: selected, label: '$label theme', excludeSemantics: true,
        child: TvFocusable(
          ringRadius: AppRadius.small,
          onActivate: onTap,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.easeOut,
            constraints: const BoxConstraints(minHeight: kMinTapTarget + 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.electricBlue : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppIconSize.md, color: fg),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _SettingsRow({required this.icon, required this.color, required this.label, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppRadius.chip)),
            child: Icon(icon, color: AppColors.readable(context, color), size: AppIconSize.md)),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.text1Of(context)))),
          if (trailing != null) trailing!
          else if (onTap != null) Icon(Icons.chevron_right_rounded, color: AppColors.text3Of(context), size: AppIconSize.md),
          if (trailing != null && onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: AppColors.text3Of(context), size: AppIconSize.md),
          ],
        ]),
      ),
    );
    if (onTap == null) return body;
    return TvFocusable(ringRadius: AppRadius.card, onActivate: onTap, child: body);
  }
}

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(child: Column(children: [
         const AppScreenHeader(title: 'Notifications'),
         Expanded(child: ListView(
          padding: const EdgeInsets.all(16),
          children: [

            // ── Per-event preferences ─────────────────────────────
            Padding(
              padding: const EdgeInsets.only(bottom: 10, left: 4),
              child: Text('NOTIFICATION PREFERENCES', style: AppText.label(context)),
            ),

            ...state.eventPrefs.entries.map((entry) {
              final meta = eventMeta(entry.key);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(meta['icon'] as IconData,
                          color: AppColors.readable(context, Color(meta['color'] as int)), size: AppIconSize.md),
                      const SizedBox(width: 8),
                      Text(meta['label'] as String, style: AppText.subheading(context)),
                    ]),
                    const SizedBox(height: 12),
                    _NotifRow(
                        label: 'Show in Feed',
                        value: entry.value.showInApp,
                        onChanged: (v) => state.setEventPref(entry.key, showInApp: v)),
                    const SizedBox(height: 10),
                    _NotifRow(
                        label: 'Push Notifications',
                        value: entry.value.pushEnabled,
                        onChanged: (v) => state.setEventPref(entry.key, pushEnabled: v)),
                  ]),
                ),
              );
            }),
          ],
        )),
        ])),
      ),
    );
  }
}


class _NotifRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _NotifRow({required this.label, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(children: [
    Text(label, style: AppText.body(context)),
    const Spacer(),
    Switch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: AppColors.electricBlue,
    ),
  ]);
}

