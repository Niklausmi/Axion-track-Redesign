// lib/widgets/glass_widgets.dart
// AXION TRACK surface components (solid, blur-free cards, states).
import 'package:flutter/material.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';

enum GlassLevel { nav, card, sheet, modal }

/// The app's standard surface. Historically a frosted-glass card; it is now a
/// solid, blur-free surface (no BackdropFilter — expensive on budget GPUs and
/// harmful to text contrast). Class name and API are kept so every screen
/// that already uses it picks up the new look.
///   card  → card colour + 1px border (no shadow in dark, hairline in light)
///   nav   → secondary surface
///   sheet/modal → elevated surface
class GlassCard extends StatelessWidget {
  final Widget child;
  final GlassLevel level;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? glowColor; // kept for API compat; drawn as a subtle border tint
  final double glowOpacity;

  const GlassCard({
    super.key,
    required this.child,
    this.level = GlassLevel.card,
    this.radius = AppRadius.card,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.margin,
    this.onTap,
    this.glowColor,
    this.glowOpacity = 0.18,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final Color fill;
    switch (level) {
      case GlassLevel.nav:
        fill = isDark ? AppColors.surfaceDark : AppColors.surface;
        break;
      case GlassLevel.card:
        fill = AppColors.cardOf(context);
        break;
      case GlassLevel.sheet:
      case GlassLevel.modal:
        fill = AppColors.elevatedOf(context);
        break;
    }
    final border = glowColor != null
        ? glowColor!.withValues(alpha: 0.45)
        : AppColors.borderOf(context);

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
        boxShadow: isDark
            ? null
            : const [BoxShadow(color: Color(0x0F0B1426), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: child,
    );

    if (onTap != null) {
      content = _PressableScale(onTap: onTap!, radius: radius, child: content);
    }

    return margin != null ? Padding(padding: margin!, child: content) : content;
  }
}

/// Wraps a tappable glass card: D-pad focusable on TV, press-to-scale on touch.
///
/// Keeping this in one place is what makes the whole glass component set
/// remotely navigable — [GlassCard] is the primary tap target on the
/// dashboard, vehicles list, alerts feed, geofences and the settings rows, so
/// making it focusable covers the large majority of the app's ~100 tap sites
/// without touching each screen.
class _PressableScale extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  /// Radius of the TV focus ring, matched to the card's own corner radius.
  final double radius;

  const _PressableScale({
    required this.child,
    required this.onTap,
    this.radius = AppRadius.card,
  });

  @override
  Widget build(BuildContext context) {
    if (TvPlatform.isTv) {
      // TvFocusable renders the ring and its own (slight) focus scale, so the
      // touch press animation below is inert on TV and simply passes through.
      return TvFocusable(
        ringRadius: radius,
        focusScale: 1.02,
        onActivate: onTap,
        child: _PressableTouch(onTap: onTap, child: child),
      );
    }
    return _PressableTouch(onTap: onTap, child: child);
  }
}

/// Touch-only press feedback (§29 of the brief).
class _PressableTouch extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _PressableTouch({required this.child, required this.onTap});

  @override
  State<_PressableTouch> createState() => _PressableTouchState();
}

class _PressableTouchState extends State<_PressableTouch> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1.0,
          duration: AppMotion.fast,
          curve: AppMotion.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Flat themed page background. Name kept for existing call sites; the
/// decorative glow blobs were removed (performance + contrast).
class AmbientBackground extends StatelessWidget {
  final Widget child;
  const AmbientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.bg(context),
    child: child,
  );
}

/// Animated pulsing dot used for live/running status and GPS markers.
class GlowDot extends StatefulWidget {
  final Color color;
  final double size;
  const GlowDot({super.key, required this.color, this.size = 8});

  @override
  State<GlowDot> createState() => _GlowDotState();
}

class _GlowDotState extends State<GlowDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value;
        return SizedBox(
          width: widget.size * 3, height: widget.size * 3,
          child: Stack(alignment: Alignment.center, children: [
            Opacity(
              opacity: (1 - t).clamp(0.0, 1.0) * 0.5,
              child: Container(
                width: widget.size * (1 + t * 2), height: widget.size * (1 + t * 2),
                decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
              ),
            ),
            Container(
              width: widget.size, height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// Small uppercase label chip, e.g. status badges inside glass cards.
class GlassLabel extends StatelessWidget {
  final String text;
  final Color color;
  const GlassLabel({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: AppType.min, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.readable(context, color)),
      ),
    );
  }
}

/// Reusable empty state (§34 of the brief) — icon, headline, subtext, and
/// an optional action button, on a glass card.
class GlassEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const GlassEmptyState({
    super.key, required this.icon, required this.title, required this.subtitle,
    this.actionLabel, this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: GlassCard(
        radius: AppRadius.cardLg,
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: AppIconSize.xl, color: AppColors.electricBlue)),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: AppText.subheading(context)),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: AppText.secondary(context)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ]),
      ),
    ));
  }
}

/// Reusable error state (§36 of the brief) — for connection/load failures,
/// with a Retry action.
class GlassErrorState extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onRetry;
  const GlassErrorState({super.key, required this.title, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: GlassCard(
        radius: AppRadius.cardLg,
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(color: AppColors.criticalRed.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: const Icon(Icons.cloud_off_rounded, size: AppIconSize.xl, color: AppColors.criticalRed)),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: AppText.subheading(context)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: AppText.secondary(context)),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: AppIconSize.md),
            label: const Text('Try Again'),
          ),
        ]),
      ),
    ));
  }
}

/// Wraps a subtree so theme (light/dark) changes cross-fade smoothly
/// instead of flashing instantly (§28 of brief). Wrap MaterialApp's home /
/// each screen's Scaffold content in this.
class AnimatedThemeSwitcher extends StatelessWidget {
  final Widget child;
  const AnimatedThemeSwitcher({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedTheme(
      data: Theme.of(context),
      duration: AppMotion.complex,
      curve: AppMotion.easeOut,
      child: AnimatedSwitcher(
        duration: AppMotion.standard,
        child: KeyedSubtree(key: ValueKey(Theme.of(context).brightness), child: child),
      ),
    );
  }
}
