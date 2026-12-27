import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';

/// Unified 36px search input used across item list, pickers, and floating assistant.
class VpSearchField extends StatelessWidget {
  const VpSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
    this.height = 36,
    this.onClear,
    this.trailing,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final bool autofocus;
  final double height;
  final VoidCallback? onClear;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      height: height,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final hasText = value.text.isNotEmpty;
          return TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            onChanged: onChanged,
            textAlignVertical: TextAlignVertical.center,
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: 13,
                color: cs.onSurfaceVariant.withValues(alpha: 0.72),
              ),
              isDense: true,
              filled: true,
              fillColor: tokens.inputBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 0,
              ),
              prefixIcon: Icon(
                LucideIcons.search,
                size: 15,
                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 34,
                minHeight: 34,
              ),
              suffixIcon: hasText
                  ? IconButton(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      icon: Icon(
                        LucideIcons.x,
                        size: 14,
                        color: cs.onSurfaceVariant,
                      ),
                      onPressed: () {
                        controller.clear();
                        if (onClear != null) {
                          onClear!();
                        } else {
                          onChanged('');
                        }
                      },
                    )
                  : trailing,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
                borderSide: BorderSide(color: tokens.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
                borderSide: BorderSide(color: tokens.borderSubtle),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
                borderSide: BorderSide(color: cs.primary, width: 1.5),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Unified 52px desktop right-pane header to eliminate vertical jumps between
/// detail view and embedded editor.
class VpPaneHeader extends StatelessWidget {
  const VpPaneHeader({
    super.key,
    this.leading,
    required this.title,
    this.badge,
    this.actions = const [],
  });

  final Widget? leading;
  final String title;
  final Widget? badge;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    return Container(
      height: VaultThemeTokens.paneHeaderHeight,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: tokens.listBg,
        border: Border(
          bottom: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 8),
                  badge!,
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 10),
            ...actions,
          ],
        ],
      ),
    );
  }
}

/// Consistent hairline-bordered card with optional hover border accent and tap ripple.
class VpSurfaceCard extends StatefulWidget {
  const VpSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.onLongPress,
    this.borderRadius = VaultThemeTokens.radiusLg,
    this.color,
    this.borderColor,
    this.highlightOnHover = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double borderRadius;
  final Color? color;
  final Color? borderColor;
  final bool highlightOnHover;

  @override
  State<VpSurfaceCard> createState() => _VpSurfaceCardState();
}

class _VpSurfaceCardState extends State<VpSurfaceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final isInteractive = widget.onTap != null || widget.onLongPress != null;
    final radius = BorderRadius.circular(widget.borderRadius);

    if (!isInteractive && !widget.highlightOnHover) {
      final card = Material(
        color: widget.color ?? tokens.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: widget.borderColor ?? tokens.borderSubtle,
            width: 1,
          ),
        ),
        clipBehavior: Clip.none,
        child: widget.padding != null
            ? Padding(padding: widget.padding!, child: widget.child)
            : widget.child,
      );
      if (widget.margin != null) {
        return Padding(padding: widget.margin!, child: card);
      }
      return card;
    }

    final showHoverBorder = _hovered;
    final effectiveBorder = showHoverBorder
        ? cs.primary.withValues(alpha: tokens.isDark ? 0.55 : 0.40)
        : (widget.borderColor ?? tokens.borderSubtle);

    Widget content = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    if (isInteractive) {
      content = InkWell(
        borderRadius: radius,
        hoverColor: tokens.hoverBg,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: content,
      );
    }

    final box = MouseRegion(
      cursor: isInteractive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: Material(
        color: widget.color ?? tokens.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: effectiveBorder, width: 1),
        ),
        clipBehavior: Clip.none,
        child: content,
      ),
    );

    if (widget.margin != null) {
      return Padding(padding: widget.margin!, child: box);
    }
    return box;
  }
}

/// Consistent section heading for sidebars, forms, and settings groups.
class VpSectionHeader extends StatelessWidget {
  const VpSectionHeader(
    this.title, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(12, 14, 12, 6),
    this.trailing,
  });

  final String title;
  final EdgeInsetsGeometry padding;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.25,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Padding(
      padding: padding,
      child: trailing == null
          ? Text(title, style: style)
          : Row(
              children: [
                Expanded(child: Text(title, style: style)),
                trailing!,
              ],
            ),
    );
  }
}

/// Compact badge/pill for categories, counts, and status labels.
class VpBadge extends StatelessWidget {
  const VpBadge({
    super.key,
    required this.label,
    this.color,
    this.backgroundColor,
    this.borderColor,
    this.icon,
    this.pill = false,
    this.fontSize = 11.5,
  });

  final String label;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;
  final IconData? icon;
  final bool pill;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final fg = color ?? cs.onSurfaceVariant;
    final bg = backgroundColor ?? tokens.subtleSurfaceBg;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(pill ? 999 : 6),
        border: Border.all(
          color: borderColor ?? fg.withValues(alpha: tokens.isDark ? 0.22 : 0.14),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 0.5, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Desktop keyboard shortcut keycap widget (`Ctrl+U`, `Enter`, `Esc`).
class VpKbd extends StatelessWidget {
  const VpKbd(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tokens.borderStrong, width: 1),
        boxShadow: [
          BoxShadow(
            color: tokens.isDark
                ? const Color(0x55000000)
                : const Color(0x180F172A),
            offset: const Offset(0, 1),
            blurRadius: 0,
          ),
        ],
      ),
      child: Text(
        label,
        style: AppTheme.monoStyle(
          context,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: cs.onSurfaceVariant,
          height: 1.2,
        ),
      ),
    );
  }
}

enum VpBannerTone { info, success, warning, danger, accent }

/// Unified semantic status banner with icon, message, and optional trailing action.
class VpBanner extends StatelessWidget {
  const VpBanner({
    super.key,
    required this.tone,
    required this.message,
    this.icon,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = 10.0,
    this.fontWeight = FontWeight.w500,
  });

  final VpBannerTone tone;
  final String message;
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final (Color fg, Color bg, IconData defaultIcon) = switch (tone) {
      VpBannerTone.info => (tokens.info, tokens.infoBg, LucideIcons.info),
      VpBannerTone.success => (
          tokens.success,
          tokens.successBg,
          LucideIcons.circleCheck,
        ),
      VpBannerTone.warning => (
          tokens.warning,
          tokens.warningBg,
          LucideIcons.triangleAlert,
        ),
      VpBannerTone.danger => (
          tokens.danger,
          tokens.dangerBg,
          LucideIcons.shieldAlert,
        ),
      VpBannerTone.accent => (
          tokens.accent,
          tokens.selectedBg,
          LucideIcons.sparkles,
        ),
    };

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: fg.withValues(alpha: tokens.isDark ? 0.35 : 0.22),
        ),
      ),
      child: Row(
        children: [
          Icon(icon ?? defaultIcon, size: 17, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: fontWeight,
                color: tokens.isDark ? fg.withValues(alpha: 0.96) : fg,
                height: 1.35,
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Centered empty state with soft circular icon container, message, and optional action.
class VpEmptyState extends StatelessWidget {
  const VpEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: tokens.subtleSurfaceBg,
                shape: BoxShape.circle,
                border: Border.all(color: tokens.borderSubtle),
              ),
              child: Icon(icon, size: 24, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: cs.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 1Password-style syntax-colored monospace password text distinguishing letters,
/// digits, and symbols for fast visual verification.
class VpStyledPasswordText extends StatelessWidget {
  const VpStyledPasswordText(
    this.password, {
    super.key,
    this.fontSize = 15.5,
    this.fontWeight = FontWeight.w600,
    this.letterSpacing = 0.4,
    this.selectable = false,
  });

  final String password;
  final double fontSize;
  final FontWeight fontWeight;
  final double letterSpacing;
  final bool selectable;

  /// Builds color-coded [TextSpan] runs for [password].
  static List<TextSpan> buildSpans(
    String password, {
    required TextStyle baseStyle,
    required Color alphaColor,
    required Color digitColor,
    required Color symbolColor,
  }) {
    if (password.isEmpty) return const [];
    final spans = <TextSpan>[];
    final buf = StringBuffer();
    Color? currentColor;

    Color classify(int rune) {
      if (rune >= 0x30 && rune <= 0x39) return digitColor;
      final isUpper = rune >= 0x41 && rune <= 0x5A;
      final isLower = rune >= 0x61 && rune <= 0x7A;
      if (isUpper || isLower) return alphaColor;
      return symbolColor;
    }

    for (final rune in password.runes) {
      final color = classify(rune);
      if (currentColor != null && color != currentColor) {
        spans.add(
          TextSpan(
            text: buf.toString(),
            style: baseStyle.copyWith(color: currentColor),
          ),
        );
        buf.clear();
      }
      currentColor = color;
      buf.writeCharCode(rune);
    }
    if (buf.isNotEmpty) {
      spans.add(
        TextSpan(
          text: buf.toString(),
          style: baseStyle.copyWith(color: currentColor),
        ),
      );
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final baseStyle = AppTheme.monoStyle(
      context,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: tokens.pwdAlphaColor,
      height: 1.4,
    );
    final span = TextSpan(
      style: baseStyle,
      children: buildSpans(
        password,
        baseStyle: baseStyle,
        alphaColor: tokens.pwdAlphaColor,
        digitColor: tokens.pwdDigitColor,
        symbolColor: tokens.pwdSymbolColor,
      ),
    );
    if (selectable) {
      return SelectableText.rich(span);
    }
    return Text.rich(span);
  }
}

/// Clean bordered dropdown wrapper matching `VpSearchField` and input themes.
/// Always opens its popup menu directly underneath the trigger control.
class VpDropdownBox<T> extends StatelessWidget {
  const VpDropdownBox({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final selectedItem =
        items.where((item) => item.value == value).firstOrNull ??
            items.firstOrNull;
    final selectedChild = selectedItem?.child ?? const SizedBox.shrink();

    return Material(
      color: tokens.inputBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
        side: BorderSide(color: tokens.borderStrong),
      ),
      clipBehavior: Clip.hardEdge,
      child: PopupMenuButton<T>(
        position: PopupMenuPosition.under,
        offset: const Offset(0, 6),
        tooltip: '',
        enabled: onChanged != null,
        initialValue: value,
        color: tokens.elevatedBg,
        onSelected: (v) => onChanged?.call(v),
        itemBuilder: (_) => items
            .map(
              (item) => PopupMenuItem<T>(
                value: item.value,
                enabled: item.enabled,
                height: 38,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: item.child),
                    if (item.value == value) ...[
                      const SizedBox(width: 12),
                      Icon(
                        LucideIcons.check,
                        size: 15,
                        color: cs.primary,
                      ),
                    ],
                  ],
                ),
              ),
            )
            .toList(growable: false),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: cs.onSurface,
                ),
                child: selectedChild,
              ),
              const SizedBox(width: 6),
              Icon(
                LucideIcons.chevronDown,
                size: 14,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Form-field dropdown that matches `InputDecoration` styling and always opens
/// its menu underneath the trigger control.
class VpDropdownFormField<T> extends StatelessWidget {
  const VpDropdownFormField({
    super.key,
    required this.value,
    required this.decoration,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final InputDecoration decoration;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final selectedItem =
        items.where((item) => item.value == value).firstOrNull ??
            items.firstOrNull;
    final selectedChild = selectedItem?.child ?? const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) => PopupMenuButton<T>(
        position: PopupMenuPosition.under,
        offset: const Offset(0, 6),
        tooltip: '',
        enabled: onChanged != null,
        initialValue: value,
        color: tokens.elevatedBg,
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        onSelected: (v) => onChanged?.call(v),
        itemBuilder: (_) => items
            .map(
              (item) => PopupMenuItem<T>(
                value: item.value,
                enabled: item.enabled,
                height: 40,
                child: Row(
                  children: [
                    Expanded(child: item.child),
                    if (item.value == value) ...[
                      const SizedBox(width: 10),
                      Icon(
                        LucideIcons.check,
                        size: 15,
                        color: cs.primary,
                      ),
                    ],
                  ],
                ),
              ),
            )
            .toList(growable: false),
        child: InputDecorator(
          decoration: decoration,
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 14,
                    color: cs.onSurface,
                  ),
                  child: selectedChild,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevronDown,
                size: 16,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
