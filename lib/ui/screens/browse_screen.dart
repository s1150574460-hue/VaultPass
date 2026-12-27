import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../widgets/item_list_pane.dart';
import '../widgets/new_item_picker.dart';
import 'item_detail_screen.dart';

/// Mobile browse screen wrapping [ItemListPane] with vault/filter header & drawer trigger.
class BrowseScreen extends ConsumerWidget {
  const BrowseScreen({
    super.key,
    this.onOpenDrawer,
  });

  final VoidCallback? onOpenDrawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    ref.watch(
      vaultSessionProvider.select(
        (s) => (s.filter, s.primaryVaultSummary?.name),
      ),
    );
    final session = ref.read(vaultSessionProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        leading: onOpenDrawer != null
            ? IconButton(
                tooltip: l10n.browseOpenMenuTooltip,
                icon: const Icon(LucideIcons.menu, size: 20),
                onPressed: onOpenDrawer,
              )
            : null,
        title: Text(
          session.filter.kind == BrowseFilterKind.all
              ? (session.primaryVaultSummary?.name ?? l10n.browseAllItems)
              : session.filter.localizedLabel(l10n),
        ),
        actions: [
          IconButton(
            tooltip: l10n.homeToolbarLockTooltip,
            icon: const Icon(LucideIcons.lock, size: 19),
            onPressed: notifier.lockAll,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        onPressed: () => showNewItemCategoryPicker(context),
        icon: const Icon(LucideIcons.plus, size: 18),
        label: Text(l10n.actionNewItem),
      ),
      body: ItemListPane(
        highlightSelection: false,
        keyboardNavigationEnabled: false,
        bottomPadding: 88,
        onItemTap: (item) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ItemDetailScreen(itemId: item.id),
            ),
          );
        },
      ),
    );
  }
}
