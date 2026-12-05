// lib/utils/theme.dart — v5 (Axion Track design system: tokens + light/dark themes)
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import '../models/api_models.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// COLOUR TOKENS
/// Dark-first navy palette with an equally-tuned light theme. Legacy names
/// (primary, background, card, text1-4, running/stopped/..., forStatus) are
/// kept so existing call sites compile and inherit the palette.
/// Prefer the *Of(context) resolvers: they follow the active theme.
/// ─────────────────────────────────────────────────────────────────────────
class AppColors {
  // ── Brand core ────────────────────────────────────────────────────────
  static const navy         = Color(0xFF080F1F); // primary navy (dark bg)
  static const surfaceNavy  = Color(0xFF101A2E); // secondary navy
  static const cardNavy     = Color(0xFF152239); // cards
  static const elevatedNavy = Color(0xFF1B2A43); // elevated surfaces / sheets
  static const surfaceNavy2 = elevatedNavy;      // legacy alias
  static const electricBlue = Color(0xFF356DFF); // primary blue (interactive)
  static const brightBlue   = Color(0xFF4C8DFF); // electric blue (accents on dark)
  static const cyan         = Color(0xFF22C8E5);
  static const successGreen = Color(0xFF16B978); // brand green
  static const warningAmber = Color(0xFFE9A23B);
  static const criticalRed  = Color(0xFFEF5350);

  // ── Light theme ───────────────────────────────────────────────────────
  static const primary     = electricBlue;
  static const primaryDark = Color(0xFF2557E0);
  static const accent      = cyan;
  static const surface     = Color(0xFFFFFFFF);
  static const background  = Color(0xFFF4F7FC);
  static const card        = Color(0xFFFFFFFF);
  static const text1       = Color(0xFF0B1426); // 17:1 on white
  static const text2       = Color(0xFF2E3C54); // 10:1
  static const text3       = Color(0xFF55647C); // 6:1
  static const text4       = Color(0xFF66758C); // 4.6:1 — muted but AA
  static const divider     = Color(0xFFDDE4EF);

  // ── Dark theme ────────────────────────────────────────────────────────
  static const surfaceDark    = surfaceNavy;
  static const backgroundDark = navy;
  static const cardDark       = cardNavy;
  static const elevatedDark   = elevatedNavy;
  static const dividerDark    = Color(0xFF263552);
  static const text1Dark      = Color(0xFFF4F7FC); // primary text
  static const text2Dark      = Color(0xFFC3CDDD);
  static const text3Dark      = Color(0xFFA7B4C8); // secondary text
  static const text4Dark      = Color(0xFF8593A9); // muted (>= 4.5:1 on cards)

  // ── Status ────────────────────────────────────────────────────────────
  static const running = successGreen;
  static const stopped = criticalRed;
  static const idle    = warningAmber;
  static const offline = Color(0xFF78869C);
  static const nodata  = Color(0xFF94A3B8);
  static const expired = Color(0xFF9B7CF0);

  // ── Utility ───────────────────────────────────────────────────────────
  static const green  = successGreen;
  static const red    = criticalRed;
  static const orange = warningAmber;
  static const blue   = electricBlue;
  static const purple = expired;
  static const teal   = cyan;

  static bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

  static Color forStatus(DeviceStatus s) {
    switch (s) {
      case DeviceStatus.running: return running;
      case DeviceStatus.stopped: return stopped;
      case DeviceStatus.idle:    return idle;
      case DeviceStatus.offline: return offline;
      case DeviceStatus.nodata:  return nodata;
      case DeviceStatus.expired: return expired;
    }
  }

  /// Tinted (alpha) background for a status — works on light and dark.
  static Color bgForStatus(DeviceStatus s) => forStatus(s).withValues(alpha: 0.16);

  /// A text/icon-safe version of [c]. Brand hues are tuned for dark
  /// surfaces; on light surfaces they fall below 4.5:1, so darken them.
  static Color readable(BuildContext ctx, Color c) {
    if (isDark(ctx)) return c;
    final hsl = HSLColor.fromColor(c);
    if (hsl.lightness <= 0.34) return c;
    return hsl.withLightness(0.32).withSaturation((hsl.saturation * 0.95).clamp(0.0, 1.0)).toColor();
  }

  static Color statusText(BuildContext ctx, DeviceStatus s) => readable(ctx, forStatus(s));

  /// Link / accent text colour: bright blue on dark, deep blue on light (>= 4.5:1).
  static Color linkOf(BuildContext c) => isDark(c) ? brightBlue : primaryDark;

  /// Context-aware resolution.
  static Color bg(BuildContext c) => isDark(c) ? backgroundDark : background;
  static Color surfaceOf(BuildContext c) => isDark(c) ? surfaceDark : surface;
  static Color cardOf(BuildContext c) => isDark(c) ? cardDark : card;
  static Color elevatedOf(BuildContext c) => isDark(c) ? elevatedDark : surface;
  static Color text1Of(BuildContext c) => isDark(c) ? text1Dark : text1;
  static Color text2Of(BuildContext c) => isDark(c) ? text2Dark : text2;
  static Color text3Of(BuildContext c) => isDark(c) ? text3Dark : text3;
  static Color text4Of(BuildContext c) => isDark(c) ? text4Dark : text4;
  static Color dividerOf(BuildContext c) => isDark(c) ? dividerDark : divider;
  static Color borderOf(BuildContext c) => isDark(c) ? dividerDark : divider;

  /// Fill for small inset chips/boxes that sit inside a card.
  static Color insetChip(BuildContext c) => isDark(c) ? elevatedDark : background;
  static Color insetChipBorder(BuildContext c) => isDark(c) ? dividerDark : Colors.transparent;
}

/// Spacing — 4/8 grid.
class AppSpacing {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 40.0;
  /// Standard screen gutter.
  static const gutter = 16.0;
}

/// Corner radii.
class AppRadius {
  static const chip = 10.0;
  static const small = 12.0;
  static const button = 14.0;
  static const card = 16.0;
  static const cardLg = 20.0;
  static const sheet = 24.0;
  static const pill = 999.0;
}

/// Icon sizes — the only sizes icons may use.
class AppIconSize {
  static const sm = 16.0;
  static const md = 20.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const hero = 48.0;
}

/// Minimum interactive target (dp).
const double kMinTapTarget = 48.0;

/// Elevation tokens (blur-free; used as Material elevation / shadow blur).
class AppElevation {
  static const none = 0.0;
  static const card = 1.0;
  static const raised = 4.0;
  static const overlay = 8.0;
}

/// Responsive breakpoints (logical px width).
class AppBreakpoints {
  static const compact = 600.0;   // phones
  static const medium = 840.0;    // large phones landscape / small tablets
  static const expanded = 1200.0; // tablets / desktop
  static bool isCompact(BuildContext c) => MediaQuery.sizeOf(c).width < compact;
  static bool isTablet(BuildContext c) => MediaQuery.sizeOf(c).width >= medium;
}

/// Control sizing tokens (buttons, inputs, chips, nav).
class AppControl {
  static const buttonHeight = 52.0;
  static const buttonHeightSm = 48.0;
  static const inputHeight = 52.0;
  static const chipHeight = 40.0; // visual; hit area is padded to 48
  static const navHeight = 64.0;
  static const appBarHeight = 56.0;
}

/// Motion.
class AppMotion {
  static const fast = Duration(milliseconds: 180);
  static const standard = Duration(milliseconds: 300);
  static const complex = Duration(milliseconds: 500);

  static const easeOut = Curves.easeOutCubic;
  static const spring = Curves.easeOutBack;
  static const emphasized = Curves.easeOutQuint;
}

/// Font sizes (logical px).
class AppType {
  static const display = 32.0;
  static const h1 = 26.0;
  static const h2 = 22.0;
  static const h3 = 18.0;
  static const body = 15.0;
  static const bodyLg = 16.0;
  static const bodySm = 14.0;
  static const secondary = 13.0;
  static const caption = 12.0;
  static const min = 11.0;
}

/// Typography. Weights: 400 regular / 500 medium / 600 semibold / 700 bold.
class AppText {
  static TextStyle _s(BuildContext c, double size, FontWeight w, {Color? color, double? height, double? ls}) =>
      TextStyle(fontSize: size, fontWeight: w, color: color ?? AppColors.text1Of(c),
          fontFamily: 'Inter', height: height, letterSpacing: ls);

  static TextStyle numberXl(BuildContext c) => _s(c, AppType.display, FontWeight.w700, height: 1.1, ls: -0.4);
  static TextStyle numberLg(BuildContext c) => _s(c, AppType.h1, FontWeight.w700, height: 1.15, ls: -0.2);
  static TextStyle heading(BuildContext c) => _s(c, AppType.h2, FontWeight.w700, height: 1.25);
  static TextStyle title(BuildContext c) => _s(c, AppType.h3, FontWeight.w600, height: 1.3);
  static TextStyle subheading(BuildContext c) => _s(c, AppType.bodyLg, FontWeight.w600, height: 1.35);
  static TextStyle body(BuildContext c) => _s(c, AppType.body, FontWeight.w400, color: AppColors.text2Of(c), height: 1.4);
  static TextStyle secondary(BuildContext c) => _s(c, AppType.secondary, FontWeight.w400, color: AppColors.text3Of(c), height: 1.4);
  static TextStyle caption(BuildContext c) => _s(c, AppType.caption, FontWeight.w500, color: AppColors.text3Of(c), height: 1.3);
  static TextStyle label(BuildContext c) => _s(c, AppType.caption, FontWeight.w600, color: AppColors.text3Of(c), ls: 0.6);
}

/// Gradients — used sparingly (brand mark / hero only).
class AppGradients {
  static const heroBlue = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [AppColors.electricBlue, Color(0xFF2557E0)],
  );
}

/// ─────────────────────────────────────────────────────────────────────────
/// THEMES
/// ─────────────────────────────────────────────────────────────────────────
class AppTheme {
  static ThemeData get theme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final bgc = dark ? AppColors.backgroundDark : AppColors.background;
    final cardc = dark ? AppColors.cardDark : AppColors.card;
    final t1 = dark ? AppColors.text1Dark : AppColors.text1;
    final t3 = dark ? AppColors.text3Dark : AppColors.text3;
    final line = dark ? AppColors.dividerDark : AppColors.divider;
    final primary = dark ? AppColors.brightBlue : AppColors.electricBlue;

    final scheme = ColorScheme(
      brightness: b,
      primary: dark ? AppColors.electricBlue : AppColors.electricBlue,
      onPrimary: Colors.white,
      secondary: AppColors.cyan,
      onSecondary: AppColors.navy,
      error: dark ? AppColors.criticalRed : const Color(0xFFC62828),
      onError: Colors.white,
      surface: dark ? AppColors.surfaceDark : AppColors.surface,
      onSurface: t1,
      onSurfaceVariant: t3,
      outline: line,
      outlineVariant: line,
      surfaceContainerHighest: dark ? AppColors.elevatedDark : const Color(0xFFE9EEF6),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgc,
      canvasColor: bgc,
      dividerColor: line,
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      // Visible D-pad / keyboard focus.
      focusColor: primary.withValues(alpha: dark ? 0.30 : 0.22),
      hoverColor: primary.withValues(alpha: 0.08),
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: t1,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: AppType.h3, fontWeight: FontWeight.w600, color: t1, fontFamily: 'Inter'),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardc,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: line),
        ),
      ),
      iconTheme: IconThemeData(color: t1, size: AppIconSize.lg),
      listTileTheme: ListTileThemeData(iconColor: t3, textColor: t1, minVerticalPadding: 8),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.surfaceDark : AppColors.surface,
        hintStyle: TextStyle(color: dark ? AppColors.text4Dark : AppColors.text4, fontSize: AppType.body),
        labelStyle: TextStyle(color: t3, fontSize: AppType.body),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.electricBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, AppControl.buttonHeight),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, fontFamily: 'Inter'),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.electricBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, AppControl.buttonHeight),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, fontFamily: 'Inter'),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t1,
          minimumSize: const Size(64, AppControl.buttonHeight),
          side: BorderSide(color: line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, fontFamily: 'Inter'),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: dark ? AppColors.brightBlue : AppColors.primaryDark,
          minimumSize: const Size(64, kMinTapTarget),
          textStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, fontFamily: 'Inter'),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(kMinTapTarget, kMinTapTarget)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : (dark ? AppColors.text3Dark : AppColors.text3)),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? AppColors.electricBlue : (dark ? AppColors.elevatedDark : const Color(0xFFD5DDEA))),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.transparent : line),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? AppColors.elevatedDark : const Color(0xFF1B2A43),
        contentTextStyle: const TextStyle(color: Color(0xFFF4F7FC), fontSize: AppType.bodySm, fontFamily: 'Inter'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.small)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? AppColors.elevatedDark : AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.cardLg)),
        titleTextStyle: TextStyle(fontSize: AppType.h3, fontWeight: FontWeight.w600, color: t1, fontFamily: 'Inter'),
        contentTextStyle: TextStyle(fontSize: AppType.body, color: dark ? AppColors.text2Dark : AppColors.text2, fontFamily: 'Inter', height: 1.4),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? AppColors.elevatedDark : AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS:     CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}

// ── Formatters ──────────────────────────────────────────────────────────────
String fmtDateTime(DateTime? dt) {
  if (dt == null) return '—';
  final l = dt.toLocal();
  final d  = l.day.toString().padLeft(2,'0');
  final mo = l.month.toString().padLeft(2,'0');
  final h  = l.hour % 12 == 0 ? 12 : l.hour % 12;
  final mi = l.minute.toString().padLeft(2,'0');
  final s  = l.second.toString().padLeft(2,'0');
  final ap = l.hour >= 12 ? 'PM' : 'AM';
  return '${l.year}/$mo/$d ${h.toString().padLeft(2,'0')}:$mi:$s $ap';
}

String fmtDateShort(DateTime? dt) {
  if (dt == null) return '—';
  final l = dt.toLocal();
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  return '${l.day} ${months[l.month-1]} ${l.year}';
}

String fmtTimeOnly(DateTime? dt) {
  if (dt == null) return '—';
  final l = dt.toLocal();
  final h  = l.hour % 12 == 0 ? 12 : l.hour % 12;
  final mi = l.minute.toString().padLeft(2,'0');
  final s  = l.second.toString().padLeft(2,'0');
  final ap = l.hour >= 12 ? 'PM' : 'AM';
  return '${h.toString().padLeft(2,'0')}:$mi:$s $ap';
}

String timeAgo(DateTime? dt) {
  if (dt == null) return '—';
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60)  return '${diff.inSeconds}s ago';
  if (diff.inMinutes < 60)  return '${diff.inMinutes} min ago';
  if (diff.inHours < 24)    return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

String stoppedFor(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().difference(dt);
  final h = diff.inHours;
  final m = diff.inMinutes % 60;
  final s = diff.inSeconds % 60;
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s}s';
  return '${s}s';
}

String fmtDuration(int ms) {
  final s   = ms ~/ 1000;
  final h   = s ~/ 3600;
  final min = (s % 3600) ~/ 60;
  final sec = s % 60;
  if (h > 0)   return '${h}h ${min}m ${sec}s';
  if (min > 0) return '${min}m ${sec}s';
  return '${sec}s';
}

String fmtKm(double meters) => '${(meters / 1000).toStringAsFixed(1)} km';

Map<String, dynamic> eventMeta(String type) {
  const map = {
    'deviceOverspeed':  {'icon': Icons.speed,                  'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': 'Overspeed'},
    'geofenceEnter':    {'icon': Icons.location_on,            'color': 0xFF8B5CF6, 'bg': 0x248B5CF6, 'label': 'Zone Entry'},
    'geofenceExit':     {'icon': Icons.logout,                 'color': 0xFF8B5CF6, 'bg': 0x248B5CF6, 'label': 'Zone Exit'},
    'ignitionOn':       {'icon': Icons.vpn_key_rounded,        'color': 0xFF16B978, 'bg': 0x2416B978, 'label': 'Engine ON'},
    'ignitionOff':      {'icon': Icons.vpn_key_off_rounded,    'color': 0xFF64748B, 'bg': 0x2464748B, 'label': 'Engine OFF'},
    'deviceOnline':     {'icon': Icons.wifi,                   'color': 0xFF16B978, 'bg': 0x2416B978, 'label': 'Online'},
    'deviceOffline':    {'icon': Icons.wifi_off,               'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Offline'},
    'alarm':            {'icon': Icons.warning_amber_rounded,  'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Alarm'},
    'deviceStopped':    {'icon': Icons.stop_circle_outlined,   'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Vehicle Stopped'},
    'deviceMoving':     {'icon': Icons.directions_car_rounded, 'color': 0xFF356DFF, 'bg': 0x24356DFF, 'label': 'Vehicle Moving'},
    'deviceInactive':   {'icon': Icons.bedtime_rounded,        'color': 0xFF64748B, 'bg': 0x2464748B, 'label': 'Inactive'},
    'hardBraking':      {'icon': Icons.pan_tool_rounded,       'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Hard Braking'},
    'hardAcceleration': {'icon': Icons.flash_on_rounded,       'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': 'Hard Acceleration'},
    'hardCornering':    {'icon': Icons.rotate_right_rounded,   'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': 'Hard Cornering'},
    'lowBattery':       {'icon': Icons.battery_alert_rounded,  'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Low Battery'},
    'powerCut':         {'icon': Icons.power_off_rounded,      'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Power Cut'},
    // ── Engine-emitted types the original 16-key set omitted ──
    'maintenance':        {'icon': Icons.build_rounded,          'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': 'Maintenance Due'},
    'powerTamper':        {'icon': Icons.shield_rounded,         'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Power Tamper'},
    'idleStart':          {'icon': Icons.pause_circle_outline,   'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': 'Idle Start'},
    'idleEnd':            {'icon': Icons.play_circle_outline,    'color': 0xFF16B978, 'bg': 0x2416B978, 'label': 'Idle End'},
    'excessIdleStart':    {'icon': Icons.hourglass_bottom,       'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Excess Idle Start'},
    'excessIdleEnd':      {'icon': Icons.hourglass_top,          'color': 0xFF16B978, 'bg': 0x2416B978, 'label': 'Excess Idle End'},
    'weakSignal':         {'icon': Icons.signal_cellular_alt_1_bar_rounded, 'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': 'Weak Signal'},
    'lowExternalVoltage': {'icon': Icons.battery_charging_full_rounded,     'color': 0xFFEF5350, 'bg': 0x24EF5350, 'label': 'Low External Voltage'},
    'tripStart':          {'icon': Icons.play_arrow_rounded,     'color': 0xFF356DFF, 'bg': 0x24356DFF, 'label': 'Trip Start'},
    'tripEnd':            {'icon': Icons.stop_rounded,           'color': 0xFF64748B, 'bg': 0x2464748B, 'label': 'Trip End'},
  };
  return map[type] ?? {'icon': Icons.notifications_rounded, 'color': 0xFFE9A23B, 'bg': 0x24E9A23B, 'label': type};
}
