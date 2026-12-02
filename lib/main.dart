import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/ipc/browser_ipc_protocol.dart';
import 'core/platform/platform_bridge.dart';
import 'state/app_providers.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/unlock_screen.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/floating_assistant_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
  DateTime? _pausedAt;
  DateTime _lastKeyboardPing = DateTime.fromMillisecondsSinceEpoch(0);
  bool _pairingDialogOpen = false;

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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (_pausedAt != null && autoLockMin > 0) {
        final diff = DateTime.now().difference(_pausedAt!);
        if (diff >= Duration(minutes: autoLockMin)) {
          ref.read(vaultSessionProvider.notifier).lockAll();
        }
      }
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<VaultScreenPhase>(
      vaultSessionProvider.select((s) => s.phase),
      (prev, next) {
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
          final nav = _navigatorKey.currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
          }
        }
      },
    );

    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final phase = ref.watch(vaultSessionProvider.select((s) => s.phase));
    final assistantMode =
        ref.watch(vaultSessionProvider.select((s) => s.assistantMode));

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) =>
          ref.read(vaultSessionProvider.notifier).recordUserActivity(),
      onPointerSignal: (_) =>
          ref.read(vaultSessionProvider.notifier).recordUserActivity(),
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'VaultPass',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('zh', 'CN'),
          Locale('en', 'US'),
        ],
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
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || _pairingDialogOpen) return;
    _pairingDialogOpen = true;
    try {
      await showDialog<void>(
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
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.extension_rounded),
                  SizedBox(width: 10),
                  Expanded(child: Text('浏览器扩展安全配对请求')),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('客户端：${pairing.clientName}'),
                  if (pairing.origin.isNotEmpty)
                    Text(
                      '来源：${pairing.origin}',
                      style: Theme.of(dialogCtx).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 14),
                  const Text('请在浏览器扩展弹窗中输入以下 6 位动态配对码，完成 X25519 密钥交换：'),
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
                    '剩余可尝试次数：${pairing.remainingAttempts}（2 分钟内有效）',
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
                    Navigator.of(dialogCtx).pop();
                  },
                  child: const Text('拒绝 / 取消配对'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      _pairingDialogOpen = false;
    }
  }
}
