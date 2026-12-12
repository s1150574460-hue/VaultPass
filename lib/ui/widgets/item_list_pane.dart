import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/vault_models.dart';
import '../../core/utils/chinese_sort.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';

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
          s.selectedItemId,
          s.searchQuery,
          s.ftsMatchedItemIds,
          s.filter,
          s.sortOrder,
          s.pendingAutofill,
          s.breachCountsByItemId,
        ),
      ),
    );
    final l10n = context.l10n;
    final session = ref.read(vaultSessionProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);
    final items = session.filteredItems;
    final rows = _getRows(items, session.sortOrder);

    return Container(
      color: AppTheme.listBg(context),
      child: Column(
        children: [
          if (session.pendingAutofill != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_fix_high_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.listAutofillBanner(
                        session.pendingAutofill!.displayTarget,
                      ),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: SizedBox(
              height: 36,
              child: TextField(
                controller: _searchCtrl,
                focusNode: _searchFocus,
                onChanged: notifier.setSearchQuery,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: l10n.actionSearch,
                  hintStyle: const TextStyle(fontSize: 13.5),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: session.searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            notifier.setSearchQuery('');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppTheme.borderColor(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppTheme.borderColor(context)),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 10, 6),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PopupMenuButton<ItemSortOrder>(
                      tooltip: l10n.listSortTooltip,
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.listSortPrefix,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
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
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (session.filter.kind != BrowseFilterKind.all) ...[
                  const SizedBox(width: 8),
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
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.selectedTileBg(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                session.filter.localizedLabel(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.close_rounded, size: 13),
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
          Divider(height: 1, color: AppTheme.borderColor(context)),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.inbox_outlined,
                            size: 46,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            switch (session.filter.kind) {
                              BrowseFilterKind.trash =>
                                l10n.listEmptyTrashState,
                              BrowseFilterKind.archived =>
                                l10n.listEmptyArchivedState,
                              BrowseFilterKind.attachments =>
                                l10n.listEmptyAttachmentsState,
                              BrowseFilterKind.passkey =>
                                l10n.listEmptyPasskeyState,
                              BrowseFilterKind.totp => l10n.listEmptyTotpState,
                              _ => l10n.listEmptyGenericState,
                            },
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.only(bottom: widget.bottomPadding),
                    itemCount: rows.length,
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
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ),
                        );
                      }
                      final item = (entry as _ItemRow).item;
                      final selected = widget.highlightSelection &&
                          session.selectedItemId == item.id;
                      final pwd = item.primaryPassword;
                      final isBreached =
                          session.breachCountsByItemId.containsKey(item.id);

                      return Material(
                        color: selected
                            ? AppTheme.selectedTileBg(context)
                            : Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            _searchFocus.unfocus();
                            widget.onItemTap(item);
                          },
                          child: SizedBox(
                            height: _kItemRowHeight,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(
                                children: [
                                  ItemAvatar(item: item, size: 38),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          if (isBreached)
                                            const Padding(
                                              padding: EdgeInsets.only(left: 4),
                                              child: Icon(
                                                Icons.warning_amber_rounded,
                                                size: 14,
                                                color: Color(0xFFDC2626),
                                              ),
                                            ),
                                          if (item.isFavorite)
                                            const Padding(
                                              padding: EdgeInsets.only(left: 4),
                                              child: Icon(
                                                Icons.star_rounded,
                                                size: 14,
                                                color: Colors.amber,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        session.filter.kind ==
                                                BrowseFilterKind.attachments
                                            ? l10n.itemAttachmentCount(
                                                item.attachments.length,
                                              )
                                            : item.localizedDerivedSubtitle(
                                                l10n,
                                              ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontSize: 12,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (session.pendingAutofill != null &&
                                    !item.isDeleted &&
                                    !item.isArchived)
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      minimumSize: const Size(0, 30),
                                    ),
                                    onPressed: () =>
                                        notifier.fulfillAutofill(item),
                                    child: Text(l10n.actionFill),
                                  )
                                else if (pwd != null && pwd.isNotEmpty)
                                  IconButton(
                                    tooltip: l10n.listCopyPasswordTooltip,
                                    iconSize: 16,
                                    visualDensity: VisualDensity.compact,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    icon: const Icon(Icons.copy_rounded),
                                    onPressed: () async {
                                      await notifier.copySensitive(pwd);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l10n.listCopiedPasswordToast,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
