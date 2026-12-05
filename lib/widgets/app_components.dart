// lib/widgets/app_components.dart
//
// Reusable Axion Track UI components. Everything here is built on the tokens
// in utils/theme.dart (colours, type, radii, icon sizes) so screens stay
// consistent in both themes. Every tappable control has:
//   • a >= 48x48dp hit area
//   • a Semantics label / tooltip
//   • D-pad focus support via TvFocusable
import 'package:flutter/material.dart';
import '../models/api_models.dart';
import '../utils/theme.dart';
import '../utils/tv.dart';
import 'glass_widgets.dart';

/// Placeholder shown for unknown / missing values. Never show 0 for "unknown".
const String kNoValue = '—';

// ─────────────────────────────────────────────────────────────────────────
// Buttons
// ─────────────────────────────────────────────────────────────────────────

/// Round icon button with a guaranteed 48x48 hit area, tooltip and semantics.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? background;
  final bool filled;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.background,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppColors.text1Of(context);
    final bg = background ?? (filled ? AppColors.cardOf(context) : Colors.transparent);
    return Semantics(
      button: true,
      label: tooltip,
      enabled: onPressed != null,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: TvFocusable(
          onActivate: onPressed,
          ringRadius: kMinTapTarget / 2,
          focusScale: 1.0,
          child: SizedBox(
            width: kMinTapTarget,
            height: kMinTapTarget,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                  border: filled && background == null
                      ? Border.all(color: AppColors.borderOf(context))
                      : null,
                ),
                child: Icon(icon, size: AppIconSize.lg,
                    color: onPressed == null ? AppColors.text4Of(context) : fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one back button used by every pushed screen.
class AppBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  const AppBackButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) => AppIconButton(
        icon: Icons.arrow_back_rounded,
        tooltip: 'Back',
        onPressed: onPressed ?? () => Navigator.maybePop(context),
      );
}

/// Standard header for pushed screens: back button, title (+ optional
/// subtitle) and trailing actions. Use inside SafeArea.
class AppScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;

  const AppScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
      child: Row(children: [
        if (showBack) const AppBackButton() else const SizedBox(width: AppSpacing.sm),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(
              header: true,
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(context)),
            ),
            if (subtitle != null)
              Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption(context)),
          ]),
        ),
        ...actions,
      ]),
    );
  }
}

/// Primary / secondary / destructive button with consistent sizing.
enum AppButtonKind { primary, secondary, danger }

class AppButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final bool loading;
  final bool expand;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = AppButtonKind.primary,
    this.loading = false,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(
            width: AppIconSize.md,
            height: AppIconSize.md,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: AppIconSize.md), const SizedBox(width: 8)],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]);
    final VoidCallback? cb = loading ? null : onPressed;

    Widget btn;
    switch (kind) {
      case AppButtonKind.secondary:
        btn = OutlinedButton(onPressed: cb, child: child);
        break;
      case AppButtonKind.danger:
        btn = FilledButton(
          onPressed: cb,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFC62828),
            foregroundColor: Colors.white,
          ),
          child: child,
        );
        break;
      case AppButtonKind.primary:
        btn = FilledButton(onPressed: cb, child: child);
        break;
    }
    return SizedBox(
      width: expand ? double.infinity : null,
      height: AppControl.buttonHeight,
      child: btn,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Inputs & filters
// ─────────────────────────────────────────────────────────────────────────

class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  const AppSearchField({
    super.key,
    required this.controller,
    this.hint = 'Search',
    this.onChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TvTextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(fontSize: AppType.body, color: AppColors.text1Of(context)),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(Icons.search_rounded, size: AppIconSize.lg, color: AppColors.text3Of(context)),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, v, __) => v.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, size: AppIconSize.md),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                    onClear?.call();
                  },
                ),
        ),
      ),
    );
  }
}

/// Selectable filter chip with optional count. 48dp-tall hit area.
class FilterChipPill extends StatelessWidget {
  final String label;
  final int? count;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  const FilterChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.electricBlue;
    final fg = selected ? Colors.white : AppColors.text2Of(context);
    final bg = selected ? accent : AppColors.cardOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      child: TvFocusable(
        onActivate: onTap,
        ringRadius: AppRadius.pill,
        focusScale: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTapTarget),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: selected ? accent : AppColors.borderOf(context)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    style: TextStyle(fontSize: AppType.secondary, fontWeight: FontWeight.w600, color: fg)),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text('$count',
                      style: TextStyle(
                          fontSize: AppType.secondary,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppColors.readable(context, accent))),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Cards
// ─────────────────────────────────────────────────────────────────────────

/// Compact KPI card (count + label). Tappable when [onTap] is given.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool selected;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      button: onTap != null,
      excludeSemantics: true,
      child: GlassCard(
        onTap: onTap,
        glowColor: selected ? color : null,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Icon(icon, size: AppIconSize.lg, color: AppColors.readable(context, color)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: AppText.numberLg(context)),
              ),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.secondary(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One telemetry reading. Pass null for [value] when the device did not
/// report it — an em dash is shown, never a fabricated zero.
class SensorTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final Color color;
  final String? caption;

  const SensorTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color = AppColors.electricBlue,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final has = value != null && value!.isNotEmpty;
    return Semantics(
      label: '$label: ${has ? value : 'no data'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardOf(context),
          border: Border.all(color: AppColors.borderOf(context)),
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Icon(icon, size: AppIconSize.md, color: AppColors.readable(context, color)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption(context)),
              const SizedBox(height: 2),
              Text(has ? value! : kNoValue,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.w700,
                    color: has ? AppColors.text1Of(context) : AppColors.text4Of(context),
                  )),
              if (caption != null) Text(caption!, style: AppText.caption(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Alert row card — icon/colour/label come from [eventMeta] and the real
/// event; no hard-coded status.
class AlertCard extends StatelessWidget {
  final AppEvent event;
  final String deviceName;
  final VoidCallback onTap;

  const AlertCard({super.key, required this.event, required this.deviceName, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final meta = eventMeta(event.type);
    final color = Color(meta['color'] as int);
    final label = meta['label'] as String;
    final when = event.eventTime ?? event.serverTime;
    return Semantics(
      button: true,
      label: '$label, $deviceName, ${event.read ? 'read' : 'unread'}, ${fmtDateTime(when)}',
      excludeSemantics: true,
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Icon(meta['icon'] as IconData, size: AppIconSize.lg, color: AppColors.readable(context, color)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subheading(context).copyWith(
                          fontWeight: event.read ? FontWeight.w500 : FontWeight.w700)),
                ),
                if (!event.read)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: const BoxDecoration(color: AppColors.electricBlue, shape: BoxShape.circle),
                  ),
              ]),
              const SizedBox(height: 2),
              Text(deviceName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(context)),
              const SizedBox(height: 2),
              Text(fmtDateTime(when), style: AppText.caption(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Loading / empty / error
// ─────────────────────────────────────────────────────────────────────────

/// Themed skeleton block.
class SkeletonBox extends StatelessWidget {
  final double height;
  final double? width;
  final double radius;
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = AppRadius.chip});

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: AppColors.isDark(context) ? AppColors.elevatedDark : const Color(0xFFE6ECF5),
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}

/// A list-row skeleton card, [count] times. Static (no animation) so it
/// costs nothing on low-end devices.
class SkeletonList extends StatelessWidget {
  final int count;
  final double itemHeight;
  final EdgeInsetsGeometry padding;
  const SkeletonList({
    super.key,
    this.count = 6,
    this.itemHeight = 88,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 16),
  });

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          itemCount: count,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, __) => GlassCard(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              height: itemHeight - 28,
              child: Row(children: [
                const SkeletonBox(height: 40, width: 40, radius: AppRadius.small),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SkeletonBox(height: 14, width: 160),
                      SizedBox(height: 10),
                      SkeletonBox(height: 12),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────
// Dialogs & sheets
// ─────────────────────────────────────────────────────────────────────────

/// Confirmation dialog. Resolves true only if the user confirms.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
  IconData? icon,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon == null
          ? null
          : Icon(icon,
              size: AppIconSize.xl,
              color: destructive ? AppColors.criticalRed : AppColors.electricBlue),
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? const Color(0xFFC62828) : AppColors.electricBlue,
            minimumSize: const Size(88, kMinTapTarget),
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return res ?? false;
}

/// Bottom sheet with drag handle and bounded height (safe for large fonts).
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
      child: builder(ctx),
    ),
  );
}

/// Section title with optional trailing widget.
class AppSectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const AppSectionTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title.toUpperCase(), style: AppText.label(context)))),
          if (trailing != null) trailing!,
        ]),
      );
}
