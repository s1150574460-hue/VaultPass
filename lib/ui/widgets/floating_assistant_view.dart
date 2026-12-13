import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/vault_models.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import 'category_icon.dart';

/// Compact keyboard-first floating assistant window (`420x560`) toggled by `Ctrl+Alt+V` or tray menu.
class FloatingAssistantView extends ConsumerStatefulWidget {
  const FloatingAssistantView({super.key});

  @override
  ConsumerState<FloatingAssistantView> createState() =>
      _FloatingAssistantViewState();
}

class _FloatingAssistantViewState extends ConsumerState<FloatingAssistantView> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final FocusNode _searchFocus = FocusNode(
    onKeyEvent: _handleSearchKeyEvent,
  );
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<int> _selectedIndexNotifier = ValueNotifier<int>(0);
  final ValueNotifier<({String? itemId, String? code})> _liveTotpNotifier =
      ValueNotifier<({String? itemId, String? code})>(
    const (itemId: null, code: null),
  );
  Timer? _totpTimer;
  String? _cachedTotpRaw;
  TotpConfig? _cachedTotpConfig;
  int _cachedTotpCounter = -1;
  int _totpGeneration = 0;
  List<VaultItem>? _cachedFilteredSource;
  List<VaultItem> _cachedVisibleItems = const [];

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(vaultSessionProvider).searchQuery;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocus.requestFocus();
        _refreshSelectedTotp();
      }
    });
  }

  @override
  void dispose() {
    _totpGeneration++;
    _totpTimer?.cancel();
    _selectedIndexNotifier.dispose();
    _liveTotpNotifier.dispose();
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _syncTotpTimer(bool shouldRun) {
    if (!shouldRun) {
      _totpTimer?.cancel();
      _totpTimer = null;
      return;
    }
    if (_totpTimer == null || !_totpTimer!.isActive) {
      _totpTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _refreshSelectedTotp(),
      );
    }
  }

  List<VaultItem> _visibleItems(List<VaultItem> filteredItems) {
    if (identical(_cachedFilteredSource, filteredItems)) {
      return _cachedVisibleItems;
    }
    _cachedFilteredSource = filteredItems;
    _cachedVisibleItems =
        filteredItems.where((i) => !i.isDeleted).toList(growable: false);
    return _cachedVisibleItems;
  }

  Future<void> _refreshSelectedTotp() async {
    final visible = ref.read(appWindowVisibleProvider) &&
        (!mounted || TickerMode.of(context));
    final filtered = ref.read(
      vaultSessionProvider.select((s) => s.filteredItems),
    );
    final items = _visibleItems(filtered);
    if (items.isEmpty) {
      _totpGeneration++;
      _cachedTotpRaw = null;
      _cachedTotpConfig = null;
      _cachedTotpCounter = -1;
      _syncTotpTimer(false);
      if (_liveTotpNotifier.value.code != null ||
          _liveTotpNotifier.value.itemId != null) {
        _liveTotpNotifier.value = const (itemId: null, code: null);
      }
      return;
    }
    final clampedIdx = _selectedIndexNotifier.value.clamp(0, items.length - 1);
    final selected = items[clampedIdx];
    final raw = selected.primaryTotp;
    final TotpConfig? cfg;
    if (raw == null || raw.trim().isEmpty) {
      cfg = null;
    } else if (_cachedTotpRaw == raw && _cachedTotpConfig != null) {
      cfg = _cachedTotpConfig;
    } else {
      cfg = TotpConfig.parse(raw);
    }
    if (cfg == null) {
      _totpGeneration++;
      _cachedTotpRaw = null;
      _cachedTotpConfig = null;
      _cachedTotpCounter = -1;
      _syncTotpTimer(false);
      if (_liveTotpNotifier.value.code != null) {
        _liveTotpNotifier.value = (itemId: selected.id, code: null);
      }
      return;
    }

    _syncTotpTimer(visible);
    if (!visible) return;

    final nowUtc = DateTime.now().toUtc();
    final counter = (nowUtc.millisecondsSinceEpoch ~/ 1000) ~/ cfg.period;
    final prev = _liveTotpNotifier.value;
    if (prev.itemId == selected.id &&
        _cachedTotpRaw == raw &&
        _cachedTotpCounter == counter &&
        prev.code != null) {
      return;
    }
    final gen = ++_totpGeneration;
    final code = await TotpService.generateCode(cfg, now: nowUtc);
    if (!mounted || gen != _totpGeneration) return;
    _cachedTotpRaw = raw;
    _cachedTotpConfig = cfg;
    _cachedTotpCounter = counter;
    if (_liveTotpNotifier.value.code != code ||
        _liveTotpNotifier.value.itemId != selected.id) {
      _liveTotpNotifier.value = (itemId: selected.id, code: code);
    }
  }

  Future<void> _copyField(String label, String value) async {
    await ref.read(vaultSessionProvider.notifier).copySensitive(value);
    if (!mounted) return;
    final l10n = context.l10n;
    final sec = ref.read(settingsProvider).clipboardClearSeconds;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            sec > 0
                ? l10n.assistantCopiedToast(label, sec)
                : l10n.assistantCopiedToastPlain(label),
          ),
        ),
      );
  }

  Future<void> _copyItemTotp(VaultItem item) async {
    final raw = item.primaryTotp;
    final cfg = raw == null ? null : TotpConfig.parse(raw);
    if (cfg == null) return;
    final code = await TotpService.generateCode(cfg);
    if (!mounted) return;
    await _copyField(context.l10n.assistantCopiedLabelTotp, code);
  }

  KeyEventResult _handleSearchKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final filtered = ref.read(
      vaultSessionProvider.select((s) => s.filteredItems),
    );
    final items = _visibleItems(filtered);
    final notifier = ref.read(vaultSessionProvider.notifier);
    final key = event.logicalKey;
    final l10n = context.l10n;

    if (key == LogicalKeyboardKey.arrowDown) {
      _moveSelection(1, items.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveSelection(-1, items.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      notifier.dismissAssistant();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (items.isNotEmpty) {
        final it = items[_selectedIndexNotifier.value.clamp(0, items.length - 1)];
        final pwd = it.primaryPassword;
        if (pwd != null && pwd.isNotEmpty) {
          _copyField(l10n.assistantCopiedLabelPassword, pwd);
        } else {
          final user = it.preferredAutofillAccount;
          if (user != null && user.isNotEmpty) {
            _copyField(l10n.assistantCopiedLabelAccount, user);
          }
        }
      }
      return KeyEventResult.handled;
    }
    if (HardwareKeyboard.instance.isControlPressed &&
        key == LogicalKeyboardKey.keyU) {
      if (items.isNotEmpty) {
        final it = items[_selectedIndexNotifier.value.clamp(0, items.length - 1)];
        final user = it.preferredAutofillAccount;
        if (user != null && user.isNotEmpty) {
          _copyField(l10n.assistantCopiedLabelAccount, user);
        }
      }
      return KeyEventResult.handled;
    }
    if (HardwareKeyboard.instance.isControlPressed &&
        key == LogicalKeyboardKey.keyT) {
      if (items.isNotEmpty) {
        _copyItemTotp(
          items[_selectedIndexNotifier.value.clamp(0, items.length - 1)],
        );
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _moveSelection(int delta, int count) {
    if (count <= 0) return;
    final nextIdx = (_selectedIndexNotifier.value + delta).clamp(0, count - 1);
    _selectedIndexNotifier.value = nextIdx;
    if (_scrollCtrl.hasClients) {
      const cardHeight = 66.0;
      final top = nextIdx * cardHeight;
      final bottom = top + cardHeight;
      final pos = _scrollCtrl.position;
      if (top < _scrollCtrl.offset) {
        _scrollCtrl.jumpTo(top.clamp(0.0, pos.maxScrollExtent));
      } else if (bottom > _scrollCtrl.offset + pos.viewportDimension) {
        _scrollCtrl.jumpTo(
          (bottom - pos.viewportDimension).clamp(0.0, pos.maxScrollExtent),
        );
      }
    }
    _refreshSelectedTotp();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(appWindowVisibleProvider, (_, visible) {
      if (visible) {
        _refreshSelectedTotp();
      } else {
        _syncTotpTimer(false);
      }
    });

    final filteredItems = ref.watch(
      vaultSessionProvider.select((s) => s.filteredItems),
    );
    final totpItemIds = ref.watch(
      vaultSessionProvider.select((s) => s.totpItemIds),
    );
    final searchQuery = ref.watch(
      vaultSessionProvider.select((s) => s.searchQuery),
    );
    final l10n = context.l10n;
    final notifier = ref.read(vaultSessionProvider.notifier);
    final items = _visibleItems(filteredItems);
    final cs = Theme.of(context).colorScheme;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            notifier.dismissAssistant(),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _moveSelection(1, items.length),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _moveSelection(-1, items.length),
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (items.isEmpty) return;
          final it =
              items[_selectedIndexNotifier.value.clamp(0, items.length - 1)];
          final pwd = it.primaryPassword;
          if (pwd != null && pwd.isNotEmpty) {
            _copyField(l10n.assistantCopiedLabelPassword, pwd);
          } else {
            final user = it.preferredAutofillAccount;
            if (user != null && user.isNotEmpty) {
              _copyField(l10n.assistantCopiedLabelAccount, user);
            }
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyU, control: true): () {
          if (items.isEmpty) return;
          final user =
              items[_selectedIndexNotifier.value.clamp(0, items.length - 1)]
                  .preferredAutofillAccount;
          if (user != null && user.isNotEmpty) {
            _copyField(l10n.assistantCopiedLabelAccount, user);
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyT, control: true): () {
          if (items.isEmpty) return;
          _copyItemTotp(
            items[_selectedIndexNotifier.value.clamp(0, items.length - 1)],
          );
        },
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  border: Border(
                    bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield_rounded, color: cs.primary, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        l10n.assistantTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Consumer(
                      builder: (_, widgetRef, _) {
                        final countdown = widgetRef.watch(
                          vaultSessionProvider.select(
                            (s) => s.clipboardCountdown,
                          ),
                        );
                        if (countdown <= 0) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Chip(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            label: Text(
                              '${countdown}s',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: l10n.assistantLockTooltip,
                      icon: const Icon(Icons.lock_outline_rounded, size: 19),
                      onPressed: () => notifier.lockAll(),
                    ),
                    IconButton(
                      tooltip: l10n.assistantExpandMainTooltip,
                      icon: const Icon(Icons.open_in_full_rounded, size: 19),
                      onPressed: () => notifier.expandFromAssistant(),
                    ),
                    IconButton(
                      tooltip: l10n.assistantHideToTrayTooltip,
                      icon: const Icon(Icons.close_rounded, size: 19),
                      onPressed: () => notifier.dismissAssistant(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: TextField(
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  autofocus: true,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    hintText: l10n.assistantSearchHint,
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              _selectedIndexNotifier.value = 0;
                              notifier.setSearchQuery('');
                              _refreshSelectedTotp();
                            },
                          ),
                  ),
                  onChanged: (v) {
                    _selectedIndexNotifier.value = 0;
                    notifier.setSearchQuery(v);
                    _refreshSelectedTotp();
                  },
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          searchQuery.trim().isEmpty
                              ? l10n.assistantEmptyVault
                              : l10n.assistantNoMatches,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        itemCount: items.length,
                        itemExtent: 66.0,
                        itemBuilder: (ctx, idx) {
                          final item = items[idx];
                          final username = item.preferredAutofillAccount;
                          final password = item.primaryPassword;
                          final hasTotp = totpItemIds.contains(item.id);

                          return ValueListenableBuilder<int>(
                            valueListenable: _selectedIndexNotifier,
                            builder: (ctx, rawSelectedIdx, _) {
                              final safeIdx =
                                  rawSelectedIdx.clamp(0, items.length - 1);
                              final isSelected = idx == safeIdx;
                              return Card(
                                elevation: 0,
                                margin: const EdgeInsets.only(bottom: 6),
                                color: isSelected
                                    ? cs.primaryContainer
                                        .withValues(alpha: 0.42)
                                    : cs.surfaceContainerLowest,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: isSelected
                                        ? cs.primary.withValues(alpha: 0.7)
                                        : cs.outlineVariant
                                            .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () {
                                    _selectedIndexNotifier.value = idx;
                                    _refreshSelectedTotp();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        ItemAvatar(item: item, size: 34),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                item.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              ValueListenableBuilder<
                                                  ({
                                                    String? itemId,
                                                    String? code
                                                  })>(
                                                valueListenable:
                                                    _liveTotpNotifier,
                                                builder: (ctx, live, _) {
                                                  final liveCode =
                                                      (live.itemId == item.id &&
                                                              live.code != null)
                                                          ? TotpService
                                                              .formatCode(
                                                                live.code!,
                                                              )
                                                          : null;
                                                  return Text(
                                                    liveCode != null
                                                        ? '${item.localizedDerivedSubtitle(l10n)} · $liveCode'
                                                        : item
                                                            .localizedDerivedSubtitle(
                                                            l10n,
                                                          ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(ctx)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          fontSize: 11.5,
                                                        ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (username != null &&
                                            username.isNotEmpty)
                                          IconButton(
                                            tooltip: l10n
                                                .assistantCopyAccountTooltip,
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.person_outline_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () => _copyField(
                                              l10n.assistantCopiedLabelAccount,
                                              username,
                                            ),
                                          ),
                                        if (password != null &&
                                            password.isNotEmpty)
                                          IconButton(
                                            tooltip: l10n
                                                .assistantCopyPasswordTooltip,
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.key_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () => _copyField(
                                              l10n.assistantCopiedLabelPassword,
                                              password,
                                            ),
                                          ),
                                        if (hasTotp)
                                          IconButton(
                                            tooltip:
                                                l10n.assistantCopyTotpTooltip,
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.timer_outlined,
                                              size: 18,
                                            ),
                                            onPressed: () =>
                                                _copyItemTotp(item),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                color: cs.surfaceContainerLow,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.assistantFooterHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
