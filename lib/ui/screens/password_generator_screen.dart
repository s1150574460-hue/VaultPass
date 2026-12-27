import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/security/password_generator.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/category_icon.dart';
import '../widgets/vp_components.dart';

Future<String?> showPasswordGeneratorDialog(
  BuildContext context, {
  bool pickMode = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 640),
        child: PasswordGeneratorScreen(
          pickMode: pickMode,
          isDialog: true,
        ),
      ),
    ),
  );
}

class PasswordGeneratorScreen extends ConsumerStatefulWidget {
  const PasswordGeneratorScreen({
    super.key,
    this.pickMode = false,
    this.isDialog = false,
  });

  final bool pickMode;
  final bool isDialog;

  @override
  ConsumerState<PasswordGeneratorScreen> createState() =>
      _PasswordGeneratorScreenState();
}

class _PasswordGeneratorScreenState
    extends ConsumerState<PasswordGeneratorScreen> {
  bool _passphraseMode = false;
  PasswordGeneratorOptions _randomOpts = const PasswordGeneratorOptions();
  PassphraseOptions _phraseOpts = const PassphraseOptions();
  late String _generated;

  @override
  void initState() {
    super.initState();
    _generated = PasswordGenerator.generateRandom(_randomOpts);
  }

  void _regenerate() {
    setState(() {
      _generated = _passphraseMode
          ? PasswordGenerator.generatePassphrase(_phraseOpts)
          : PasswordGenerator.generateRandom(_randomOpts);
    });
  }

  Future<void> _copy() async {
    await ref.read(vaultSessionProvider.notifier).copySensitive(_generated);
    if (!mounted) return;
    final l10n = context.l10n;
    final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          clearSec > 0
              ? l10n.pwdGenCopiedAutoClear(clearSec)
              : l10n.pwdGenCopied,
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VpSurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: tokens.subtleSurfaceBg,
                  borderRadius: BorderRadius.circular(
                    VaultThemeTokens.radiusMd,
                  ),
                  border: Border.all(color: tokens.borderSubtle),
                ),
                child: VpStyledPasswordText(
                  _generated,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  selectable: true,
                ),
              ),
              const SizedBox(height: 12),
              PasswordStrengthMeter(password: _generated),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _regenerate,
                      icon: const Icon(
                        LucideIcons.refreshCw,
                        size: 15.5,
                      ),
                      label: Text(l10n.pwdGenRegenerate),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: widget.pickMode
                          ? () => Navigator.pop(context, _generated)
                          : _copy,
                      icon: Icon(
                        widget.pickMode ? LucideIcons.check : LucideIcons.copy,
                        size: 15.5,
                      ),
                      label: Text(
                        widget.pickMode ? l10n.pwdGenUseThis : l10n.pwdGenCopy,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              icon: const Icon(LucideIcons.keyRound, size: 15.5),
              label: Text(l10n.pwdGenModeRandom),
            ),
            ButtonSegment(
              value: true,
              icon: const Icon(LucideIcons.fileText, size: 15.5),
              label: Text(l10n.pwdGenModePassphrase),
            ),
          ],
          selected: {_passphraseMode},
          onSelectionChanged: (set) {
            _passphraseMode = set.first;
            _regenerate();
          },
        ),
        const SizedBox(height: 14),
        if (!_passphraseMode)
          VpSurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.pwdGenLengthLabel),
                    VpBadge(
                      label: l10n.pwdGenLengthValue(
                        _randomOpts.length,
                      ),
                      color: Theme.of(context).colorScheme.primary,
                      backgroundColor: tokens.selectedBg,
                    ),
                  ],
                ),
                Slider(
                  value: _randomOpts.length.toDouble(),
                  min: 8,
                  max: 64,
                  divisions: 56,
                  onChanged: (v) {
                    _randomOpts = _randomOpts.copyWith(length: v.round());
                    _regenerate();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _randomOpts.includeUppercase,
                  title: Text(l10n.pwdGenUppercase),
                  onChanged: (v) {
                    _randomOpts = _randomOpts.copyWith(includeUppercase: v);
                    _regenerate();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _randomOpts.includeLowercase,
                  title: Text(l10n.pwdGenLowercase),
                  onChanged: (v) {
                    _randomOpts = _randomOpts.copyWith(includeLowercase: v);
                    _regenerate();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _randomOpts.includeDigits,
                  title: Text(l10n.pwdGenDigits),
                  onChanged: (v) {
                    _randomOpts = _randomOpts.copyWith(includeDigits: v);
                    _regenerate();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _randomOpts.includeSymbols,
                  title: Text(l10n.pwdGenSymbols),
                  onChanged: (v) {
                    _randomOpts = _randomOpts.copyWith(includeSymbols: v);
                    _regenerate();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _randomOpts.excludeAmbiguous,
                  title: Text(l10n.pwdGenExcludeAmbiguous),
                  onChanged: (v) {
                    _randomOpts = _randomOpts.copyWith(excludeAmbiguous: v);
                    _regenerate();
                  },
                ),
              ],
            ),
          )
        else
          VpSurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.pwdGenWordCountLabel),
                    VpBadge(
                      label: l10n.pwdGenWordCountValue(
                        _phraseOpts.wordCount,
                      ),
                      color: Theme.of(context).colorScheme.primary,
                      backgroundColor: tokens.selectedBg,
                    ),
                  ],
                ),
                Slider(
                  value: _phraseOpts.wordCount.toDouble(),
                  min: 3,
                  max: 10,
                  divisions: 7,
                  onChanged: (v) {
                    _phraseOpts = _phraseOpts.copyWith(wordCount: v.round());
                    _regenerate();
                  },
                ),
                const SizedBox(height: 8),
                Text(l10n.pwdGenSeparatorLabel),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['-', '_', '.', ' '].map((sep) {
                    final label = sep == ' ' ? l10n.pwdGenSpace : sep;
                    return ChoiceChip(
                      label: Text(label),
                      selected: _phraseOpts.separator == sep,
                      onSelected: (_) {
                        _phraseOpts = _phraseOpts.copyWith(separator: sep);
                        _regenerate();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _phraseOpts.capitalize,
                  title: Text(l10n.pwdGenCapitalize),
                  onChanged: (v) {
                    _phraseOpts = _phraseOpts.copyWith(capitalize: v);
                    _regenerate();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: _phraseOpts.includeNumber,
                  title: Text(l10n.pwdGenIncludeNumber),
                  onChanged: (v) {
                    _phraseOpts = _phraseOpts.copyWith(includeNumber: v);
                    _regenerate();
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.pwdGenWordlistHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    if (widget.isDialog) {
      return Material(
        color: tokens.canvasBg,
        elevation: 14,
        shadowColor: Colors.black.withValues(alpha: tokens.isDark ? 0.55 : 0.24),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: tokens.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: RepaintBoundary(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: tokens.accentGradient,
                        ),
                      ),
                      child: const Icon(
                        LucideIcons.keyRound,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.pwdGenTitle,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Material(
                      color: tokens.cardBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: tokens.borderSubtle),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        hoverColor: tokens.hoverBg,
                        onTap: () => Navigator.of(context).pop(),
                        child: Tooltip(
                          message:
                              MaterialLocalizations.of(context).closeButtonTooltip,
                          child: const SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(LucideIcons.x, size: 16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: _buildContent(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pwdGenTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: _buildContent(context),
            ),
          ),
        ],
      ),
    );
  }
}
