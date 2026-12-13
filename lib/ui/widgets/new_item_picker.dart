import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/item_preset_templates.dart';
import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../screens/item_editor_screen.dart';
import '../screens/login_template_picker_screen.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';

class NewItemSelection {
  const NewItemSelection({
    required this.category,
    this.loginTemplate,
    this.presetTemplate,
    this.initialTitle,
    this.initialUrl,
    this.initialTotp,
    this.initialNote,
  });

  final ItemCategory category;
  final LoginTemplate? loginTemplate;
  final ItemPresetTemplate? presetTemplate;
  final String? initialTitle;
  final String? initialUrl;
  final String? initialTotp;
  final String? initialNote;
}

Future<void> showNewItemCategoryPicker(
  BuildContext context, {
  ValueChanged<NewItemSelection>? onSelected,
}) async {
  final isWide = MediaQuery.sizeOf(context).width >= 700;

  NewItemSelection? selection;
  if (isWide) {
    selection = await showDialog<NewItemSelection>(
      context: context,
      builder: (_) => const _AddItemDialog(),
    );
  } else {
    selection = await showModalBottomSheet<NewItemSelection>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: GridView.count(
          shrinkWrap: true,
          crossAxisCount: 4,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: ItemCategory.values.map((cat) {
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                if (cat == ItemCategory.login) {
                  if (onSelected == null) {
                    Navigator.pop(ctx);
                    if (!context.mounted) return;
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LoginTemplatePickerScreen(),
                      ),
                    );
                    return;
                  }
                  final tpl = await Navigator.push<LoginTemplate>(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) =>
                          const LoginTemplatePickerScreen(pickOnly: true),
                    ),
                  );
                  if (!ctx.mounted) return;
                  if (tpl != null) {
                    Navigator.pop(
                      ctx,
                      NewItemSelection(
                        category: ItemCategory.login,
                        loginTemplate: tpl,
                      ),
                    );
                  }
                } else {
                  final presets = ItemPresetTemplates.forCategory(cat);
                  if (presets.isEmpty) {
                    Navigator.pop(ctx, NewItemSelection(category: cat));
                  } else {
                    final pickedPreset =
                        await showModalBottomSheet<ItemPresetTemplate>(
                      context: ctx,
                      showDragHandle: true,
                      builder: (presetCtx) {
                        final pL10n = presetCtx.l10n;
                        return SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 8),
                                child: Row(
                                  children: [
                                    CategoryAvatar(category: cat, size: 28),
                                    const SizedBox(width: 10),
                                    Text(
                                      cat.localizedLabel(pL10n),
                                      style: Theme.of(presetCtx)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Flexible(
                                child: GridView.count(
                                  shrinkWrap: true,
                                  crossAxisCount: 3,
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 4, 12, 20),
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  children: presets
                                      .map(
                                        (preset) => InkWell(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          onTap: () =>
                                              Navigator.pop(presetCtx, preset),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              PresetTemplateAvatar(
                                                template: preset,
                                                size: 44,
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                preset.localizedName(
                                                  pL10n.localeName,
                                                ),
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                    if (!ctx.mounted) return;
                    if (pickedPreset != null) {
                      Navigator.pop(
                        ctx,
                        NewItemSelection(
                          category: pickedPreset.category,
                          presetTemplate: pickedPreset,
                          initialTitle: pickedPreset.localizedName(
                            ctx.l10n.localeName,
                          ),
                        ),
                      );
                    }
                  }
                }
              },
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CategoryAvatar(category: cat, size: 44),
                  const SizedBox(height: 6),
                  Text(
                    cat.localizedLabel(ctx.l10n),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  if (selection == null || !context.mounted) return;
  if (onSelected != null) {
    onSelected(selection);
    return;
  }

  final picked = selection;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ItemEditorScreen(
        initialCategory: picked.category,
        loginTemplate: picked.loginTemplate,
        presetTemplate: picked.presetTemplate,
        initialTitle: picked.initialTitle,
        initialUrl: picked.initialUrl,
        initialTotp: picked.initialTotp,
        initialNote: picked.initialNote,
      ),
    ),
  );
}

class _AddItemDialog extends StatefulWidget {
  const _AddItemDialog();

  @override
  State<_AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<_AddItemDialog> {
  static final List<LoginTemplate> _orderedLoginTemplates = [
    ...LoginTemplates.all.where((t) => t.isPopular),
    ...LoginTemplates.all.where((t) => !t.isPopular),
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  ItemCategory _selectedCategory = ItemCategory.login;
  String _query = '';
  String? _cachedLocale;
  String? _cachedQuery;
  ItemCategory? _cachedCategory;
  List<_GridEntry> _cachedEntries = const [];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addFromClipboard() async {
    final l10n = context.l10n;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.addItemClipboardEmpty)),
      );
      return;
    }

    if (text.toLowerCase().startsWith('otpauth://')) {
      final parsed = TotpConfig.parse(text);
      Navigator.pop(
        context,
        NewItemSelection(
          category: ItemCategory.login,
          initialTitle: parsed != null && parsed.issuer.isNotEmpty
              ? parsed.issuer
              : null,
          initialTotp: text,
        ),
      );
      return;
    }

    final lower = text.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      final uri = PlatformBridge.normalizeHttpUri(text);
      if (uri != null) {
        final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
        Navigator.pop(
          context,
          NewItemSelection(
            category: ItemCategory.login,
            initialTitle: host.isNotEmpty ? host : null,
            initialUrl: uri.toString(),
          ),
        );
        return;
      }
    }

    Navigator.pop(
      context,
      NewItemSelection(
        category: ItemCategory.secureNote,
        initialTitle: l10n.addItemClipboardNoteTitle,
        initialNote: text,
      ),
    );
  }

  List<_GridEntry> _buildEntries(
    AppLocalizations l10n,
    String trimmedQuery,
  ) {
    final effectiveCategory = trimmedQuery.isNotEmpty ? null : _selectedCategory;
    if (_cachedLocale == l10n.localeName &&
        _cachedQuery == trimmedQuery &&
        _cachedCategory == effectiveCategory) {
      return _cachedEntries;
    }

    final entries = <_GridEntry>[];
    if (trimmedQuery.isNotEmpty) {
      final qLower = trimmedQuery.toLowerCase();
      final matchedTemplates = LoginTemplates.search(query: trimmedQuery);
      final matchedPresets = ItemPresetTemplates.search(trimmedQuery);
      for (final cat in ItemCategory.values) {
        final locLabel = cat.localizedLabel(l10n);
        if (locLabel.toLowerCase().contains(qLower) ||
            cat.label.toLowerCase().contains(qLower) ||
            cat.id.toLowerCase().contains(qLower)) {
          entries.add(_GridEntry.category(cat, label: locLabel));
        }
      }
      for (final preset in matchedPresets) {
        entries.add(_GridEntry.preset(preset));
      }
      for (final tpl in matchedTemplates) {
        entries.add(_GridEntry.template(tpl));
      }
    } else if (_selectedCategory == ItemCategory.login) {
      entries.add(
        const _GridEntry.defaultLogin(),
      );
      for (final tpl in _orderedLoginTemplates) {
        entries.add(_GridEntry.template(tpl));
      }
    } else {
      final categoryPresets = ItemPresetTemplates.forCategory(_selectedCategory);
      if (categoryPresets.isNotEmpty) {
        for (final preset in categoryPresets) {
          entries.add(_GridEntry.preset(preset));
        }
      } else {
        entries.add(
          _GridEntry.category(
            _selectedCategory,
            label: l10n.addItemDefault,
            highlighted: true,
          ),
        );
      }
    }

    final frozen = List<_GridEntry>.unmodifiable(entries);
    _cachedLocale = l10n.localeName;
    _cachedQuery = trimmedQuery;
    _cachedCategory = effectiveCategory;
    _cachedEntries = frozen;
    return frozen;
  }

  Widget _buildTile(BuildContext context, _GridEntry entry) {
    final l10n = context.l10n;
    if (entry.isDefaultLogin) {
      return _TemplateGridTile(
        highlighted: true,
        avatar: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF0097A7),
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.language_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        label: l10n.addItemDefault,
        onTap: () => Navigator.pop(
          context,
          const NewItemSelection(category: ItemCategory.login),
        ),
      );
    }
    if (entry.preset != null) {
      final preset = entry.preset!;
      final presetLabel = preset.localizedName(l10n.localeName);
      return _TemplateGridTile(
        avatar: PresetTemplateAvatar(template: preset, size: 42),
        label: presetLabel,
        onTap: () => Navigator.pop(
          context,
          NewItemSelection(
            category: preset.category,
            presetTemplate: preset,
            initialTitle: presetLabel,
          ),
        ),
      );
    }
    if (entry.template != null) {
      final tpl = entry.template!;
      return _TemplateGridTile(
        avatar: LoginTemplateAvatar(template: tpl, size: 42),
        label: tpl.name,
        onTap: () => Navigator.pop(
          context,
          NewItemSelection(
            category: ItemCategory.login,
            loginTemplate: tpl,
          ),
        ),
      );
    }
    final cat = entry.category!;
    return _TemplateGridTile(
      highlighted: entry.highlighted,
      avatar: CategoryAvatar(category: cat, size: 42),
      label: entry.label ?? cat.localizedLabel(l10n),
      onTap: () => Navigator.pop(
        context,
        NewItemSelection(category: cat),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDark = AppTheme.isDark(context);
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = AppTheme.borderColor(context);
    final sidebarBg = AppTheme.sidebarBg(context);
    final panelBg = isDark ? colorScheme.surface : Colors.white;
    final trimmedQuery = _query.trim();
    final isSearching = trimmedQuery.isNotEmpty;
    final entries = _buildEntries(l10n, trimmedQuery);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 510),
        child: Material(
          color: panelBg,
          elevation: 12,
          shadowColor: Colors.black38,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              // Left Category Sidebar
              Container(
                width: 196,
                color: sidebarBg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.addItemTitle,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.more_horiz_rounded,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                        itemCount: ItemCategory.values.length,
                        itemExtent: 39.0,
                        itemBuilder: (ctx, idx) {
                          final cat = ItemCategory.values[idx];
                          final selected =
                              !isSearching && cat == _selectedCategory;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1.5),
                            child: Material(
                              color: selected
                                  ? AppTheme.selectedTileBg(context)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = cat;
                                    if (_query.isNotEmpty) {
                                      _searchCtrl.clear();
                                      _query = '';
                                    }
                                  });
                                },
                                child: SizedBox(
                                  height: 36,
                                  child: Row(
                                    children: [
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        width: 3,
                                        height: selected ? 18 : 0,
                                        margin: const EdgeInsets.only(right: 9),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? AppTheme.brandBlue
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                      ),
                                      Icon(
                                        iconForCategory(cat),
                                        size: 17,
                                        color: colorForCategory(cat),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          cat.localizedLabel(l10n),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: selected
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: selected
                                                ? colorScheme.onSurface
                                                : colorScheme.onSurfaceVariant,
                                          ),
                                        ),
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
              ),
              VerticalDivider(width: 1, thickness: 1, color: borderColor),
              // Right Search + Grid + Footer
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: SizedBox(
                        height: 38,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v),
                          style: const TextStyle(fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: l10n.addItemSearchHint,
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                            ),
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 0),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.clear_rounded,
                                      size: 16,
                                    ),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _query = '');
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: borderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: borderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppTheme.brandBlue,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: entries.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 40,
                                    color: colorScheme.outline,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    l10n.addItemNoMatch,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.tonal(
                                    onPressed: () => Navigator.pop(
                                      context,
                                      NewItemSelection(
                                        category: ItemCategory.login,
                                        initialTitle: trimmedQuery,
                                      ),
                                    ),
                                    child: Text(l10n.addItemCreateDefaultLogin),
                                  ),
                                ],
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 0.92,
                              ),
                              itemCount: entries.length,
                              itemBuilder: (ctx, idx) =>
                                  _buildTile(ctx, entries[idx]),
                            ),
                    ),
                    Divider(height: 1, thickness: 1, color: borderColor),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              side: BorderSide(color: borderColor),
                            ),
                            onPressed: _addFromClipboard,
                            icon: const Icon(
                              Icons.content_paste_rounded,
                              size: 16,
                            ),
                            label: Text(l10n.addItemFromClipboard),
                          ),
                          const Spacer(),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              side: BorderSide(color: borderColor),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: Text(l10n.actionCancel),
                          ),
                        ],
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

class _GridEntry {
  const _GridEntry.defaultLogin()
      : isDefaultLogin = true,
        category = null,
        template = null,
        preset = null,
        label = null,
        highlighted = true;

  const _GridEntry.category(
    ItemCategory this.category, {
    this.label,
    this.highlighted = false,
  })  : isDefaultLogin = false,
        template = null,
        preset = null;

  const _GridEntry.template(LoginTemplate this.template)
      : isDefaultLogin = false,
        category = null,
        preset = null,
        label = null,
        highlighted = false;

  const _GridEntry.preset(ItemPresetTemplate this.preset)
      : isDefaultLogin = false,
        category = null,
        template = null,
        label = null,
        highlighted = false;

  final bool isDefaultLogin;
  final ItemCategory? category;
  final LoginTemplate? template;
  final ItemPresetTemplate? preset;
  final String? label;
  final bool highlighted;
}

class _TemplateGridTile extends StatelessWidget {
  const _TemplateGridTile({
    required this.avatar,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final Widget avatar;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final hoverBg = AppTheme.isDark(context)
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFF3F4F6);

    return Material(
      color: highlighted ? hoverBg : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        hoverColor: hoverBg,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              avatar,
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
