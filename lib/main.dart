import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/diagnostics/app_diagnostics.dart';
import 'core/ipc/browser_ipc_protocol.dart';
import 'core/platform/platform_bridge.dart';
import 'l10n/l10n.dart';
import 'state/app_providers.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/unlock_screen.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/floating_assistant_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    AppDiagnostics.record(
      'flutter.error',
      details.exceptionAsString(),
      error: details.exception,
      level: AppDiagnosticLevel.error,
    );
    previousOnError?.call(details);
  };
  final previousPlatformError = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppDiagnostics.record(
      'dart.error',
      'Uncaught platform dispatcher error',
      error: error,
      level: AppDiagnosticLevel.error,
    );
    return previousPlatformError?.call(error, stack) ?? false;
  };
  runApp(const ProviderScope(child: VaultPassApp()));
}

class VaultPassApp extends ConsumerStatefulWidget {
  const VaultPassApp({super.key});

  @override
  ConsumerState<VaultPassApp> createState() => _VaultPassAppState();
}

class _VaultPassAppState extends ConsumerState<VaultPassApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final Stopwatch _pausedStopwatch = Stopwatch();
  DateTime? _pausedAtWall;
  DateTime _lastKeyboardPing = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastPointerSignalPing = DateTime.fromMillisecondsSinceEpoch(0);
  bool _pairingDialogOpen = false;
  DialogRoute<void>? _pairingDialogRoute;
  Locale? _lastSyncedTrayLocale;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    PlatformBridge.setWindowsVisibilityListener((visible) {
      if (mounted) {
        ref.read(appWindowVisibleProvider.notifier).setVisible(visible);
      }
    });
  }

  @override
  void dispose() {
    PlatformBridge.setWindowsVisibilityListener(null);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _onHardwareKey(KeyEvent event) {
    if (event is KeyDownEvent) {
      final now = DateTime.now();
      if (now.difference(_lastKeyboardPing).inMilliseconds >= 1000) {
        _lastKeyboardPing = now;
        ref.read(vaultSessionProvider.notifier).recordUserActivity();
      }
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    ref.read(appWindowVisibleProvider.notifier).setVisible(visible);

    final autoLockMin = ref.read(settingsProvider).autoLockMinutes;
    final session = ref.read(vaultSessionProvider);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (session.phase == VaultScreenPhase.unlocked &&
          !_pausedStopwatch.isRunning) {
        _pausedStopwatch
          ..reset()
          ..start();
        _pausedAtWall = DateTime.now();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_pausedStopwatch.isRunning) {
        final monoElapsed = _pausedStopwatch.elapsed;
        final wallElapsed = _pausedAtWall != null
            ? DateTime.now().difference(_pausedAtWall!)
            : Duration.zero;
        _pausedStopwatch
          ..stop()
          ..reset();
        _pausedAtWall = null;
        final threshold = Duration(minutes: autoLockMin);
        final lastActivity =
            ref.read(vaultSessionProvider.notifier).lastActivityAt;
        final activityElapsed = DateTime.now().difference(lastActivity);
        if (session.phase == VaultScreenPhase.unlocked &&
            autoLockMin > 0 &&
            (activityElapsed >= threshold ||
                monoElapsed >= threshold ||
                wallElapsed >= threshold)) {
          unawaited(
            ref.read(vaultSessionProvider.notifier).lockAll().catchError((Object e) {
              AppDiagnostics.record(
                'lifecycle.lock',
                'Failed to lock vaults after background timeout',
                error: e,
                level: AppDiagnosticLevel.error,
              );
            }),
          );
        } else if (session.phase == VaultScreenPhase.unlocked) {
          ref
              .read(vaultSessionProvider.notifier)
              .rescheduleAutoLockAfterResume();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<VaultScreenPhase>(
      vaultSessionProvider.select((s) => s.phase),
      (prev, next) {
        if (next == VaultScreenPhase.locked ||
            next == VaultScreenPhase.onboarding ||
            next == VaultScreenPhase.unlocked) {
          _pausedStopwatch
            ..stop()
            ..reset();
          _pausedAtWall = null;
        }
        if (next == VaultScreenPhase.locked ||
            next == VaultScreenPhase.onboarding) {
          _navigatorKey.currentState?.popUntil((route) => route.isFirst);
        }
      },
    );

    ref.listen<PendingBrowserPairing?>(
      vaultSessionProvider.select((s) => s.pendingBrowserPairing),
      (prev, next) {
        if (next != null && !_pairingDialogOpen) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showBrowserPairingDialog();
          });
        } else if (next == null && _pairingDialogOpen) {
          _pairingDialogOpen = false;
          final route = _pairingDialogRoute;
          _pairingDialogRoute = null;
          final nav = _navigatorKey.currentState;
          if (route != null && route.isActive && nav != null) {
            nav.removeRoute(route);
          }
        }
      },
    );

    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final accentPreset =
        ref.watch(settingsProvider.select((s) => s.accentPreset));
    final appLanguage = ref.watch(settingsProvider.select((s) => s.language));
    final phase = ref.watch(vaultSessionProvider.select((s) => s.phase));
    final assistantMode =
        ref.watch(vaultSessionProvider.select((s) => s.assistantMode));

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) =>
          ref.read(vaultSessionProvider.notifier).recordUserActivity(),
      onPointerSignal: (_) {
        final now = DateTime.now();
        if (now.difference(_lastPointerSignalPing).inMilliseconds >= 1000) {
          _lastPointerSignalPing = now;
          ref.read(vaultSessionProvider.notifier).recordUserActivity();
        }
      },
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'VaultPass',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(accent: accentPreset),
        darkTheme: AppTheme.dark(accent: accentPreset),
        themeMode: themeMode,
        locale: appLanguage.locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: AppLanguage.resolveSupportedLocale,
        builder: (ctx, child) {
          if (PlatformBridge.isWindows) {
            final currentLocale = Localizations.localeOf(ctx);
            if (_lastSyncedTrayLocale != currentLocale) {
              _lastSyncedTrayLocale = currentLocale;
              final l10n = ctx.l10n;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                PlatformBridge.setWindowsTrayMenuLabels(
                  showMain: l10n.trayShowMainWindow,
                  assistant: l10n.trayFloatingAssistant,
                  lock: l10n.trayLockNow,
                  exit: l10n.trayExitApp,
                );
              });
            }
          }
          return child ?? const SizedBox.shrink();
        },
        home: switch (phase) {
          VaultScreenPhase.loading => const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          VaultScreenPhase.onboarding => const OnboardingScreen(),
          VaultScreenPhase.locked => const UnlockScreen(),
          VaultScreenPhase.unlocked =>
            (PlatformBridge.isWindows && assistantMode)
                ? const FloatingAssistantView()
                : const HomeShell(),
        },
      ),
    );
  }

  Future<void> _showBrowserPairingDialog() async {
    if (!mounted ||
        _pairingDialogOpen ||
        ref.read(vaultSessionProvider).pendingBrowserPairing == null) {
      return;
    }
    final nav = _navigatorKey.currentState;
    final ctx = _navigatorKey.currentContext;
    if (nav == null || ctx == null) return;
    _pairingDialogOpen = true;
    final route = DialogRoute<void>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogCtx) => Consumer(
          builder: (dialogCtx, widgetRef, _) {
            final pairing = widgetRef.watch(
              vaultSessionProvider.select((s) => s.pendingBrowserPairing),
            );
            if (pairing == null) {
              return const SizedBox.shrink();
            }
            final l10n = dialogCtx.l10n;
            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.extension_rounded),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l10n.browserPairingTitle)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.browserPairingClient(pairing.clientName)),
                  if (pairing.origin.isNotEmpty)
                    Text(
                      l10n.browserPairingOrigin(pairing.origin),
                      style: Theme.of(dialogCtx).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 14),
                  Text(l10n.browserPairingInstruction),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(dialogCtx).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SelectableText(
                      pairing.formattedCode,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                        color: Theme.of(dialogCtx)
                            .colorScheme
                            .onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.browserPairingAttempts(pairing.remainingAttempts),
                    style: Theme.of(dialogCtx).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _pairingDialogOpen = false;
                    widgetRef
                        .read(vaultSessionProvider.notifier)
                        .rejectPendingBrowserPairing(pairing.connectionId);
                    final activeRoute = _pairingDialogRoute;
                    _pairingDialogRoute = null;
                    if (activeRoute != null && activeRoute.isActive) {
                      Navigator.of(dialogCtx).removeRoute(activeRoute);
                    }
                  },
                  child: Text(l10n.browserPairingReject),
                ),
              ],
            );
          },
        ),
    );
    _pairingDialogRoute = route;
    try {
      await nav.push<void>(route);
    } finally {
      if (identical(_pairingDialogRoute, route)) {
        _pairingDialogRoute = null;
      }
      _pairingDialogOpen = false;
    }
  }
}
