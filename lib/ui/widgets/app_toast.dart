import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

const Key appToastBannerKey = ValueKey<String>('app_toast_banner');

OverlayEntry? _activeEntry;
int _toastSeq = 0;

void hideAppToast() {
  final entry = _activeEntry;
  _activeEntry = null;
  if (entry != null && entry.mounted) {
    entry.remove();
  }
}

void showAppToast(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: duration,
        ),
      );
    return;
  }

  hideAppToast();

  final toastId = ++_toastSeq;
  late final OverlayEntry entry;

  void removeEntry() {
    if (identical(_activeEntry, entry)) {
      _activeEntry = null;
    }
    if (entry.mounted) {
      entry.remove();
    }
  }

  entry = OverlayEntry(
    builder: (overlayContext) => _AppToastOverlayWidget(
      entry: entry,
      toastId: toastId,
      message: message,
      duration: duration,
      onRemove: removeEntry,
    ),
  );

  _activeEntry = entry;
  overlay.insert(entry);
}

class _AppToastOverlayWidget extends StatefulWidget {
  const _AppToastOverlayWidget({
    required this.entry,
    required this.toastId,
    required this.message,
    required this.duration,
    required this.onRemove,
  });

  final OverlayEntry entry;
  final int toastId;
  final String message;
  final Duration duration;
  final VoidCallback onRemove;

  @override
  State<_AppToastOverlayWidget> createState() => _AppToastOverlayWidgetState();
}

class _AppToastOverlayWidgetState extends State<_AppToastOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;
  Timer? _dismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 140),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _fadeAnimation = curved;
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(curved);

    _controller.forward();
    _dismissTimer = Timer(widget.duration, _startDismiss);
  }

  void _startDismiss() {
    if (!mounted || _dismissing) return;
    _dismissing = true;
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _controller.reverse().whenComplete(() {
      if (mounted) {
        widget.onRemove();
      }
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _controller.dispose();
    if (identical(_activeEntry, widget.entry)) {
      _activeEntry = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final snackTheme = theme.snackBarTheme;
    final isDark = theme.brightness == Brightness.dark;
    final bottomInset = math.max(media.viewInsets.bottom, media.viewPadding.bottom);

    final backgroundColor = snackTheme.backgroundColor ??
        (isDark ? const Color(0xFF263349) : const Color(0xFF0F172A));
    final textStyle = (snackTheme.contentTextStyle ??
            theme.textTheme.bodyMedium?.copyWith(color: Colors.white)) ??
        const TextStyle(fontSize: 13, color: Colors.white);
    final shape = snackTheme.shape ??
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomInset + 24,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Dismissible(
              key: ValueKey<int>(widget.toastId),
              direction: DismissDirection.down,
              onDismissed: (_) => widget.onRemove(),
              child: Semantics(
                liveRegion: true,
                container: true,
                child: Material(
                  key: appToastBannerKey,
                  color: backgroundColor,
                  elevation: 8,
                  surfaceTintColor: Colors.transparent,
                  shape: shape,
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Text(
                        widget.message,
                        style: textStyle,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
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
