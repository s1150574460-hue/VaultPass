import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/vault_models.dart';
import '../../core/utils/chinese_sort.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';
import 'vp_components.dart';

sealed class _ListRowEntry {}

class _HeaderRow extends _ListRowEntry {
  _HeaderRow(this.letter);
  final String letter;
}

class _ItemRow extends _ListRowEntry {
  _ItemRow(this.item);
  final VaultItem item;
}

/// Enpass-style middle search + sorted/alphabetically-grouped item list pane.
class ItemListPane extends ConsumerStatefulWidget {
  const ItemListPane({
    super.key,
    required this.onItemTap,
    this.onClearFilter,
    this.highlightSelection = true,
    this.keyboardNavigationEnabled = true,
    this.bottomPadding = 16,
  });

  final ValueChanged<VaultItem> onItemTap;
  final VoidCallback? onClearFilter;
  final bool highlightSelection;
  final bool keyboardNavigationEnabled;
  final double bottomPadding;

  /// Maps an alphanumeric [LogicalKeyboardKey] to uppercase `'A'..'Z'` or `'0'..'9'`
  /// for direct list jump, or `null` for non-jump keys (including Shift+digit symbols).
  static String? jumpCharForKey(
    LogicalKeyboardKey key, {
    required bool shiftPressed,
  }) {
    final id = key.keyId;
    if (id >= LogicalKeyboardKey.keyA.keyId &&
        id <= LogicalKeyboardKey.keyZ.keyId) {
      return String.fromCharCode(0x41 + (id - LogicalKeyboardKey.keyA.keyId));
    }
    if (!shiftPressed &&
        id >= LogicalKeyboardKey.digit0.keyId &&
        id <= LogicalKeyboardKey.digit9.keyId) {
      return String.fromCharCode(0x30 + (id - LogicalKeyboardKey.digit0.keyId));
    }
    if (!shiftPressed &&
        id >= LogicalKeyboardKey.numpad0.keyId &&
        id <= LogicalKeyboardKey.numpad9.keyId) {
      return String.fromCharCode(
        0x30 + (id - LogicalKeyboardKey.numpad0.keyId),
      );
    }
    return null;
  }

  @override
  ConsumerState<ItemListPane> createState() => _ItemListPaneState();
}

class _ItemListPaneState extends ConsumerState<ItemListPane> {
  static const double _kHeaderRowHeight = 30.0;
  static const double _kItemRowHeight = 58.0;

  late final TextEditingController _searchCtrl;
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();
  List<VaultItem>? _cachedItems;
  ItemSortOrder? _cachedSortOrder;
  List<_ListRowEntry> _cachedRows = const [];

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: ref.read(vaultSessionProvider).searchQuery,
    );
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _scrollCtrl.dispose();
    _searchFocus.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _onHardwareKey(KeyEvent event) {
    if (!widget.keyboardNavigationEnabled) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;

    final session = ref.read(vaultSessionProvider);
    if (session.phase != VaultScreenPhase.unlocked || session.assistantMode) {
      return false;
    }

    final key = event.logicalKey;
    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed;
    final alt = kb.isAltPressed;
    final meta = kb.isMetaPressed;
    final shift = kb.isShiftPressed;

    if (event is KeyDownEvent &&
        key == LogicalKeyboardKey.escape &&
        _searchFocus.hasFocus) {
      _searchFocus.unfocus();
      return true;
    }

    final primaryCtx = FocusManager.instance.primaryFocus?.context;
    final primaryIsEditable = primaryCtx != null &&
        (primaryCtx.widget is EditableText ||
            primaryCtx.findAncestorStateOfType<EditableTextState>() != null);

    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (ctrl || alt || meta || shift) return false;
      // Do not hijack arrow keys if the user is typing in another input (e.g., detail/editor).
      if (!_searchFocus.hasFocus && primaryIsEditable) {
        return false;
      }

      final items = session.filteredItems;
      if (items.isEmpty) return false;

      final delta = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      final curIdx = items.indexWhere((i) => i.id == session.selectedItemId);
      final int nextIdx;
      if (curIdx < 0) {
        nextIdx = delta > 0 ? 0 : items.length - 1;
      } else {
        nextIdx = (curIdx + delta).clamp(0, items.length - 1);
      }
      final nextItem = items[nextIdx];
      widget.onItemTap(nextItem);
      _ensureItemVisible(items, session.sortOrder, nextItem.id);
      return true;
    }

    if (event is! KeyDownEvent) return false;
    if (ctrl || alt || meta) return false;
    if (_searchFocus.hasFocus || primaryIsEditable) return false;

    final targetChar = ItemListPane.jumpCharForKey(key, shiftPressed: shift);
    if (targetChar == null) return false;

    final items = session.filteredItems;
    if (items.isEmpty) return false;

    final matchingIndices = <int>[];
    for (var i = 0; i < items.length; i++) {
      final headerChar = ChineseSort.groupHeaderForTitle(
        items[i].title,
        byChineseFirstChar: false,
      );
      if (headerChar == targetChar) {
        matchingIndices.add(i);
      }
    }
    if (matchingIndices.isEmpty) return false;

    final curIdx = items.indexWhere((i) => i.id == session.selectedItemId);
    final matchPos = matchingIndices.indexOf(curIdx);
    final targetIdx = matchPos < 0
        ? matchingIndices.first
        : matchingIndices[(matchPos + 1) % matchingIndices.length];
    final targetItem = items[targetIdx];
    widget.onItemTap(targetItem);
    _scrollToJumpTarget(
      items,
      session.sortOrder,
      targetItem.id,
      alignSectionHeaderTop: matchPos < 0 || targetIdx == matchingIndices.first,
    );
    return true;
  }

  void _scrollToJumpTarget(
    List<VaultItem> items,
    ItemSortOrder sortOrder,
    String itemId, {
    required bool alignSectionHeaderTop,
  }) {
    if (!_scrollCtrl.hasClients) return;
    final rows = _getRows(items, sortOrder);
    var offset = 0.0;
    double? currentHeaderOffset;
    for (final entry in rows) {
      if (entry is _HeaderRow) {
        currentHeaderOffset = offset;
        offset += _kHeaderRowHeight;
      } else if (entry is _ItemRow) {
        if (entry.item.id == itemId) {
          final pos = _scrollCtrl.position;
          if (alignSectionHeaderTop) {
            final topTarget = currentHeaderOffset ?? offset;
            _scrollCtrl.jumpTo(topTarget.clamp(0.0, pos.maxScrollExtent));
          } else {
            final viewport = pos.viewportDimension;
            final cur = _scrollCtrl.offset;
            double? target;
            if (offset < cur) {
              target = offset;
            } else if (offset + _kItemRowHeight > cur + viewport) {
              target = offset + _kItemRowHeight - viewport;
            }
            if (target != null) {
              _scrollCtrl.jumpTo(target.clamp(0.0, pos.maxScrollExtent));
            }
          }
          return;
        }
        offset += _kItemRowHeight;
      }
    }
  }

  void _ensureItemVisible(
    List<VaultItem> items,
    ItemSortOrder sortOrder,
    String itemId,
  ) {
    if (!_scrollCtrl.hasClients) return;
    final rows = _getRows(items, sortOrder);
    var offset = 0.0;
    for (final entry in rows) {
      if (entry is _HeaderRow) {
        offset += _kHeaderRowHeight;
      } else if (entry is _ItemRow) {
        if (entry.item.id == itemId) {
          final pos = _scrollCtrl.position;
          final viewport = pos.viewportDimension;
          final cur = _scrollCtrl.offset;
          double? target;
          if (offset < cur) {
            target = offset;
          } else if (offset + _kItemRowHeight > cur + viewport) {
            target = offset + _kItemRowHeight - viewport;
          }
          if (target != null) {
            _scrollCtrl.jumpTo(target.clamp(0.0, pos.maxScrollExtent));
          }
          return;
        }
        offset += _kItemRowHeight;
      }
    }
  }

  Future<void> _confirmEmptyTrash(VaultSessionNotifier notifier) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          title: Text(l10n.listEmptyTrashTitle),
          content: Text(l10n.listEmptyTrashBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.listEmptyTrashConfirm),
            ),
          ],
        );
      },
    );
    if (ok == true) {
      await notifier.emptyTrash();
    }
  }

  List<_ListRowEntry> _getRows(
    List<VaultItem> items,
    ItemSortOrder sortOrder,
  ) {
    if (identical(_cachedItems, items) && _cachedSortOrder == sortOrder) {
      return _cachedRows;
    }
    final built = _buildRows(items, sortOrder);
    _cachedItems = items;
    _cachedSortOrder = sortOrder;
    _cachedRows = built;
    return built;
  }

  String _groupLetterFor(VaultItem item, ItemSortOrder sortOrder) {
    return ChineseSort.groupHeaderForTitle(
      item.title,
      byChineseFirstChar: sortOrder == ItemSortOrder.chineseFirstChar,
    );
  }

  List<_ListRowEntry> _buildRows(
    List<VaultItem> items,
    ItemSortOrder sortOrder,
  ) {
    if (sortOrder != ItemSortOrder.title &&
        sortOrder != ItemSortOrder.chineseFirstChar) {
      return items.map(_ItemRow.new).toList();
    }
    final rows = <_ListRowEntry>[];
    String? lastLetter;
    for (final item in items) {
      final letter = _groupLetterFor(item, sortOrder);
      if (letter != lastLetter) {
        rows.add(_HeaderRow(letter));
        lastLetter = letter;
      }
      rows.add(_ItemRow(item));
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      vaultSessionProvider.select((s) => s.searchQuery),
      (prev, next) {
        if (_searchCtrl.text != next) {
          _searchCtrl.text = next;
          _searchCtrl.selection =
              TextSelection.collapsed(offset: next.length);
        }
      },
    );

    ref.watch(
      vaultSessionProvider.select(
        (s) => (
          s.unlockedVaults,
          s.selectedVaultId,
          s.searchQuery,
          s.ftsMatchedItemIds,
          s.filter,
          s.sortOrder,
          s.pendingAutofill,
        ),
      ),
    );
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final session = ref.read(vaultSessionProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);
    final items = session.filteredItems;
    final rows = _getRows(items, session.sortOrder);

    return Container(
      color: tokens.listBg,
      child: Column(
        children: [
          if (session.pendingAutofill != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 2),
              child: VpBanner(
                tone: VpBannerTone.accent,
                icon: LucideIcons.wandSparkles,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                message: l10n.listAutofillBanner(
                  session.pendingAutofill!.displayTarget,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: VpSearchField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              hintText: l10n.actionSearch,
              onChanged: notifier.setSearchQuery,
              onClear: () => notifier.setSearchQuery(''),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PopupMenuButton<ItemSortOrder>(
                      tooltip: l10n.listSortTooltip,
                      position: PopupMenuPosition.under,
                      offset: const Offset(0, 6),
                      initialValue: session.sortOrder,
                      onSelected: notifier.setSortOrder,
                      itemBuilder: (_) => ItemSortOrder.values
                          .map(
                            (order) => PopupMenuItem(
                              value: order,
                              child: Text(order.localizedLabel(l10n)),
                            ),
                          )
                          .toList(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.arrowUpDown,
                              size: 12.5,
                              color: cs.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              l10n.listSortPrefix,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                            ),
                            Flexible(
                              child: Text(
                                session.sortOrder.localizedLabel(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurface,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              LucideIcons.chevronDown,
                              size: 13,
                              color: cs.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (session.filter.kind != BrowseFilterKind.all) ...[
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 132),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        notifier.setFilter(
                          const BrowseFilter(kind: BrowseFilterKind.all),
                        );
                        widget.onClearFilter?.call();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.selectedBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: tokens.selectedBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                session.filter.localizedLabel(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.x, size: 12, color: cs.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                if (session.filter.kind == BrowseFilterKind.trash &&
                    items.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 26),
                    ),
                    onPressed: () => _confirmEmptyTrash(notifier),
                    child: Text(
                      l10n.actionClear,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: tokens.borderSubtle),
          Expanded(
            child: items.isEmpty
                ? VpEmptyState(
                    icon: switch (session.filter.kind) {
                      BrowseFilterKind.trash => LucideIcons.trash2,
                      BrowseFilterKind.archived => LucideIcons.archive,
                      BrowseFilterKind.attachments => LucideIcons.paperclip,
                      BrowseFilterKind.passkey => LucideIcons.userCog,
                      BrowseFilterKind.totp => LucideIcons.timer,
                      _ => LucideIcons.inbox,
                    },
                    title: switch (session.filter.kind) {
                      BrowseFilterKind.trash => l10n.listEmptyTrashState,
                      BrowseFilterKind.archived => l10n.listEmptyArchivedState,
                      BrowseFilterKind.attachments =>
                        l10n.listEmptyAttachmentsState,
                      BrowseFilterKind.passkey => l10n.listEmptyPasskeyState,
                      BrowseFilterKind.totp => l10n.listEmptyTotpState,
                      _ => l10n.listEmptyGenericState,
                    },
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.only(bottom: widget.bottomPadding),
                    itemCount: rows.length,
                    itemExtentBuilder: (index, _) => rows[index] is _HeaderRow
                        ? _kHeaderRowHeight
                        : _kItemRowHeight,
                    itemBuilder: (context, index) {
                      final entry = rows[index];
                      if (entry is _HeaderRow) {
                        return SizedBox(
                          height: _kHeaderRowHeight,
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                              child: Text(
                                entry.letter,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: cs.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ),
                        );
                      }
                      final item = (entry as _ItemRow).item;
                      return _ItemListTile(
                        item: item,
                        highlightSelection: widget.highlightSelection,
                        isAttachmentsFilter:
                            session.filter.kind == BrowseFilterKind.attachments,
                        hasPendingAutofill: session.pendingAutofill != null,
                        onTap: () {
                          _searchFocus.unfocus();
                          widget.onItemTap(item);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ItemListTile extends ConsumerWidget {
  const _ItemListTile({
    required this.item,
    required this.highlightSelection,
    required this.isAttachmentsFilter,
    required this.hasPendingAutofill,
    required this.onTap,
  });

  final VaultItem item;
  final bool highlightSelection;
  final bool isAttachmentsFilter;
  final bool hasPendingAutofill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final notifier = ref.read(vaultSessionProvider.notifier);
    final selected = highlightSelection &&
        ref.watch(
          vaultSessionProvider.select((s) => s.selectedItemId == item.id),
        );
    final isBreached = ref.watch(
      vaultSessionProvider.select(
        (s) => s.breachCountsByItemId.containsKey(item.id),
      ),
    );
    final pwd = item.primaryPassword;

    return SizedBox(
      height: _ItemListPaneState._kItemRowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Material(
          color: selected ? tokens.selectedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
          child: InkWell(
            borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
            hoverColor: tokens.hoverBg,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 3,
                    height: selected ? 26 : 0,
                    margin: const EdgeInsets.only(right: 7),
                    decoration: BoxDecoration(
                      color: selected ? cs.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  ItemAvatar(item: item, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: cs.onSurface,
                                ),
                              ),
                            ),
                            if (isBreached)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Icon(
                                  LucideIcons.triangleAlert,
                                  size: 13.5,
                                  color: tokens.danger,
                                ),
                              ),
                            if (item.isFavorite)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Icon(
                                  LucideIcons.star,
                                  size: 13,
                                  color: tokens.warning,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAttachmentsFilter
                              ? l10n.itemAttachmentCount(item.attachments.length)
                              : item.localizedDerivedSubtitle(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (hasPendingAutofill && !item.isDeleted && !item.isArchived)
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () => notifier.fulfillAutofill(item),
                      child: Text(l10n.actionFill),
                    )
                  else if (pwd != null && pwd.isNotEmpty)
                    IconButton(
                      tooltip: l10n.listCopyPasswordTooltip,
                      iconSize: 14.5,
                      visualDensity: VisualDensity.compact,
                      color: cs.onSurfaceVariant.withValues(
                        alpha: selected ? 0.95 : 0.65,
                      ),
                      icon: const Icon(LucideIcons.copy),
                      onPressed: () async {
                        await notifier.copySensitive(pwd);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.listCopiedPasswordToast),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
