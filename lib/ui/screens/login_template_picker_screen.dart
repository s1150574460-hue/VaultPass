import 'package:flutter/material.dart';

import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../l10n/l10n.dart';
import '../widgets/category_icon.dart';
import '../widgets/vp_components.dart';
import 'item_editor_screen.dart';

extension _LoginTemplateGroupL10n on LoginTemplateGroup {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        LoginTemplateGroup.techAndCloud => l10n.templateGroupTechAndCloud,
        LoginTemplateGroup.social => l10n.templateGroupSocial,
        LoginTemplateGroup.shoppingAndPay => l10n.templateGroupShoppingAndPay,
        LoginTemplateGroup.gaming => l10n.templateGroupGaming,
        LoginTemplateGroup.media => l10n.templateGroupMedia,
        LoginTemplateGroup.devAndWork => l10n.templateGroupDevAndWork,
      };
}

/// List-based picker for popular website login templates (Google, Steam, Taobao, etc.).
class LoginTemplatePickerScreen extends StatefulWidget {
  const LoginTemplatePickerScreen({
    super.key,
    this.pickOnly = false,
  });

  /// When true, pops with the selected [LoginTemplate] instead of pushing [ItemEditorScreen].
  final bool pickOnly;

  @override
  State<LoginTemplatePickerScreen> createState() =>
      _LoginTemplatePickerScreenState();
}

class _LoginTemplatePickerScreenState extends State<LoginTemplatePickerScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _popularOnly = false;
  LoginTemplateGroup? _selectedGroup;
  String? _cachedQuery;
  bool? _cachedPopularOnly;
  LoginTemplateGroup? _cachedGroup;
  List<LoginTemplate> _cachedResults = const [];

  List<LoginTemplate> _searchResults() {
    if (_cachedQuery == _query &&
        _cachedPopularOnly == _popularOnly &&
        _cachedGroup == _selectedGroup) {
      return _cachedResults;
    }
    _cachedQuery = _query;
    _cachedPopularOnly = _popularOnly;
    _cachedGroup = _selectedGroup;
    _cachedResults = LoginTemplates.search(
      query: _query,
      group: _selectedGroup,
      popularOnly: _popularOnly,
    );
    return _cachedResults;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openBlankEditor({String? initialTitle}) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ItemEditorScreen(
          initialCategory: ItemCategory.login,
          initialTitle: initialTitle,
        ),
      ),
    );
  }

  void _selectTemplate(LoginTemplate template) {
    if (widget.pickOnly) {
      Navigator.pop(context, template);
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ItemEditorScreen(
          initialCategory: ItemCategory.login,
          loginTemplate: template,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final results = _searchResults();
    final showBlankRow = !widget.pickOnly;
    final totalCount = results.length + (showBlankRow ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.templatePickerTitle),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: VpSearchField(
              controller: _searchCtrl,
              height: 38,
              hintText: l10n.templatePickerSearchHint,
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l10n.actionAll),
                    selected: !_popularOnly && _selectedGroup == null,
                    onSelected: (_) => setState(() {
                      _popularOnly = false;
                      _selectedGroup = null;
                    }),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l10n.actionPopular),
                    selected: _popularOnly && _selectedGroup == null,
                    onSelected: (_) => setState(() {
                      _popularOnly = true;
                      _selectedGroup = null;
                    }),
                  ),
                ),
                ...LoginTemplateGroup.values.map(
                  (g) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(g.localizedLabel(l10n)),
                      selected: _selectedGroup == g,
                      onSelected: (_) => setState(() {
                        _popularOnly = false;
                        _selectedGroup = g;
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: results.isEmpty && !showBlankRow
                ? Center(child: Text(l10n.templatePickerEmpty))
                : results.isEmpty && _query.trim().isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l10n.templatePickerNotFound),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () => _openBlankEditor(
                                  initialTitle: _query.trim(),
                                ),
                                icon: const Icon(Icons.add_rounded),
                                label: Text(
                                  l10n.templatePickerCreateNamed(_query.trim()),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: totalCount,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          if (showBlankRow && index == 0) {
                            return Card(
                              margin: EdgeInsets.zero,
                              child: ListTile(
                                leading: const CategoryAvatar(
                                  category: ItemCategory.login,
                                ),
                                title: Text(
                                  l10n.templatePickerCustomTitle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  l10n.templatePickerCustomSubtitle,
                                ),
                                trailing:
                                    const Icon(Icons.chevron_right_rounded),
                                onTap: () => _openBlankEditor(),
                              ),
                            );
                          }

                          final tpl = results[showBlankRow ? index - 1 : index];
                          return Card(
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              leading: LoginTemplateAvatar(template: tpl),
                              title: Text(
                                tpl.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                tpl.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      tpl.group.localizedLabel(l10n),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.chevron_right_rounded),
                                ],
                              ),
                              onTap: () => _selectTemplate(tpl),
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
