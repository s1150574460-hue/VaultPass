import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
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
    final session = ref.watch(vaultSessionProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        leading: onOpenDrawer != null
            ? IconButton(
                tooltip: '打开分类菜单',
                icon: const Icon(Icons.menu_rounded),
                onPressed: onOpenDrawer,
              )
            : null,
        title: Text(
          session.filter.kind == BrowseFilterKind.all
              ? (session.primaryVaultSummary?.name ?? '全部项目')
              : session.filter.label,
        ),
        actions: [
          IconButton(
            tooltip: '立即锁定',
            icon: const Icon(Icons.lock_outline_rounded),
            onPressed: notifier.lockAll,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.brandBlue,
        foregroundColor: Colors.white,
        onPressed: () => showNewItemCategoryPicker(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('新项目'),
      ),
      body: ItemListPane(
        highlightSelection: false,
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
