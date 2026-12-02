import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/platform/platform_bridge.dart';

/// Temporarily switches Windows IME to English alphanumeric mode while [child]
/// has focus (or while mounted when [activeOnMount] is true), and restores the
/// previous IME state on unfocus / dispose.
class EnglishImeGuard extends StatefulWidget {
  const EnglishImeGuard({
    super.key,
    required this.child,
    this.activeOnMount = false,
  });

  final Widget child;
  final bool activeOnMount;

  @override
  State<EnglishImeGuard> createState() => _EnglishImeGuardState();
}

class _EnglishImeGuardState extends State<EnglishImeGuard> {
  bool _pushed = false;

  @override
  void initState() {
    super.initState();
    if (widget.activeOnMount) {
      _push();
    }
  }

  @override
  void dispose() {
    _pop();
    super.dispose();
  }

  void _push() {
    if (_pushed) return;
    _pushed = true;
    unawaited(PlatformBridge.pushWindowsEnglishIme());
  }

  void _pop() {
    if (!_pushed) return;
    _pushed = false;
    unawaited(PlatformBridge.popWindowsIme());
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      skipTraversal: true,
      canRequestFocus: false,
      onFocusChange: (hasFocus) {
        if (hasFocus) {
          _push();
        } else if (!widget.activeOnMount) {
          _pop();
        }
      },
      child: widget.child,
    );
  }
}
