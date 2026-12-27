import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Base class for items and dividers displayed inside [DesktopMenuButton].
sealed class DesktopMenuEntry<T> {
  const DesktopMenuEntry();
}

/// A selectable menu item inside a [DesktopMenuButton] dropdown.
class DesktopMenuItem<T> extends DesktopMenuEntry<T> {
  const DesktopMenuItem({
    required this.value,
    required this.child,
    this.enabled = true,
    this.height = 38,
  });

  final T value;
  final Widget child;
  final bool enabled;
  final double height;
}

/// A horizontal divider inside a [DesktopMenuButton] dropdown.
class DesktopMenuDivider<T> extends DesktopMenuEntry<T> {
  const DesktopMenuDivider({this.height = 12});

  final double height;
}

/// Interactive row widget rendered for a [DesktopMenuItem].
class DesktopMenuItemWidget<T> extends StatelessWidget {
  const DesktopMenuItemWidget({
    super.key,
    required this.enabled,
    required this.height,
    required this.onTap,
    required this.child,
  });

  final bool enabled;
  final double height;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.vpTokens;
    final textColor = enabled
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onSurface.withValues(alpha: 0.38);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(VaultThemeTokens.radiusSm),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusSm),
          onTap: enabled ? onTap : null,
          mouseCursor:
              enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          hoverColor: tokens.hoverBg,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height - 4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 13.5,
                    color: textColor,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A desktop menu bar trigger that shows active/selected highlighting while
/// open and switches menus on hover when another menu in the same
/// [RawMenuAnchorGroup] is already open.
class DesktopMenuButton<T> extends StatefulWidget {
  const DesktopMenuButton({
    super.key,
    required this.label,
    required this.groupController,
    required this.controller,
    required this.itemBuilder,
    required this.onSelected,
    this.constraints,
    this.textStyle,
    this.onOpen,
    this.onClose,
  });

  final String label;
  final MenuController groupController;
  final MenuController controller;
  final List<DesktopMenuEntry<T>> Function(BuildContext) itemBuilder;
  final ValueChanged<T> onSelected;
  final BoxConstraints? constraints;
  final TextStyle? textStyle;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  State<DesktopMenuButton<T>> createState() => _DesktopMenuButtonState<T>();
}

class _DesktopMenuButtonState<T> extends State<DesktopMenuButton<T>> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return RawMenuAnchor(
      controller: widget.controller,
      consumeOutsideTaps: true,
      onOpen: widget.onOpen,
      onClose: widget.onClose,
      overlayBuilder: _buildOverlay,
      builder: (context, controller, child) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final isOpen = controller.isOpen;

        final Color bgColor;
        final Color borderColor;
        final Color fgColor;
        if (isOpen) {
          bgColor = theme.colorScheme.primary.withValues(
            alpha: isDark ? 0.24 : 0.14,
          );
          borderColor = theme.colorScheme.primary.withValues(
            alpha: isDark ? 0.45 : 0.28,
          );
          fgColor = theme.colorScheme.primary;
        } else if (_isHovered) {
          bgColor = theme.colorScheme.onSurface.withValues(
            alpha: isDark ? 0.08 : 0.06,
          );
          borderColor = Colors.transparent;
          fgColor = theme.colorScheme.onSurface;
        } else {
          bgColor = Colors.transparent;
          borderColor = Colors.transparent;
          fgColor = theme.colorScheme.onSurface;
        }

        // Keep Text(widget.label) directly under AnimatedContainer (no extra
        // Row) so callers/tests locating the top bar Row see the label directly.
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) {
            if (!_isHovered) {
              setState(() => _isHovered = true);
            }
            if (widget.groupController.isOpen && !controller.isOpen) {
              controller.open();
            }
          },
          onExit: (_) {
            if (_isHovered) {
              setState(() => _isHovered = false);
            }
          },
          child: Semantics(
            button: true,
            selected: isOpen,
            expanded: isOpen,
            label: widget.label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  controller.open();
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: Text(
                  widget.label,
                  style: (widget.textStyle ?? const TextStyle()).copyWith(
                    color: fgColor,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverlay(BuildContext overlayContext, RawMenuOverlayInfo info) {
    final tokens = overlayContext.vpTokens;
    final entries = widget.itemBuilder(overlayContext);

    return CustomSingleChildLayout(
      delegate: _DesktopMenuLayoutDelegate(
        anchorRect: info.anchorRect,
        overlaySize: info.overlaySize,
      ),
      child: TapRegion(
        groupId: info.tapRegionGroupId,
        child: RepaintBoundary(
          child: Material(
            elevation: 8,
            color: tokens.elevatedBg,
            shadowColor: Colors.black.withValues(alpha: tokens.isDark ? 0.55 : 0.20),
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: tokens.borderSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints:
                  widget.constraints ?? const BoxConstraints(minWidth: 168),
              child: IntrinsicWidth(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: entries.map((entry) {
                      return switch (entry) {
                        DesktopMenuDivider<T>() => Divider(
                            height: entry.height,
                            thickness: 1,
                            color: tokens.borderSubtle,
                          ),
                        DesktopMenuItem<T>() => DesktopMenuItemWidget<T>(
                            enabled: entry.enabled,
                            height: entry.height,
                            onTap: () {
                              widget.controller.close();
                              widget.onSelected(entry.value);
                            },
                            child: entry.child,
                          ),
                      };
                    }).toList(growable: false),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopMenuLayoutDelegate extends SingleChildLayoutDelegate {
  _DesktopMenuLayoutDelegate({
    required this.anchorRect,
    required this.overlaySize,
  });

  final Rect anchorRect;
  final Size overlaySize;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints(
      maxWidth: math.max(0.0, overlaySize.width - 16.0),
      maxHeight: math.max(0.0, overlaySize.height - anchorRect.bottom - 12.0),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final dx = anchorRect.left
        .clamp(8.0, math.max(8.0, size.width - childSize.width - 8.0))
        .toDouble();
    final dy = (anchorRect.bottom + 4.0)
        .clamp(8.0, math.max(8.0, size.height - childSize.height - 8.0))
        .toDouble();
    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(covariant _DesktopMenuLayoutDelegate oldDelegate) {
    return anchorRect != oldDelegate.anchorRect ||
        overlaySize != oldDelegate.overlaySize;
  }
}
