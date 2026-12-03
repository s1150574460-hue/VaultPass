import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/password_generator.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../widgets/category_icon.dart';

class PasswordGeneratorScreen extends ConsumerStatefulWidget {
  const PasswordGeneratorScreen({
    super.key,
    this.pickMode = false,
  });

  final bool pickMode;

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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pwdGenTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectableText(
                    _generated,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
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
                          icon: const Icon(Icons.refresh_rounded),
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
                            widget.pickMode
                                ? Icons.check_rounded
                                : Icons.copy_rounded,
                          ),
                          label: Text(
                            widget.pickMode
                                ? l10n.pwdGenUseThis
                                : l10n.pwdGenCopy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.password_rounded),
                label: Text(l10n.pwdGenModeRandom),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.short_text_rounded),
                label: Text(l10n.pwdGenModePassphrase),
              ),
            ],
            selected: {_passphraseMode},
            onSelectionChanged: (set) {
              _passphraseMode = set.first;
              _regenerate();
            },
          ),
          const SizedBox(height: 16),
          if (!_passphraseMode)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.pwdGenLengthLabel),
                        Text(
                          l10n.pwdGenLengthValue(_randomOpts.length),
                          style: const TextStyle(fontWeight: FontWeight.bold),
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
                      value: _randomOpts.includeUppercase,
                      title: Text(l10n.pwdGenUppercase),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeUppercase: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.includeLowercase,
                      title: Text(l10n.pwdGenLowercase),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeLowercase: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.includeDigits,
                      title: Text(l10n.pwdGenDigits),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeDigits: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.includeSymbols,
                      title: Text(l10n.pwdGenSymbols),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeSymbols: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.excludeAmbiguous,
                      title: Text(l10n.pwdGenExcludeAmbiguous),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(excludeAmbiguous: v);
                        _regenerate();
                      },
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.pwdGenWordCountLabel),
                        Text(
                          l10n.pwdGenWordCountValue(_phraseOpts.wordCount),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Slider(
                      value: _phraseOpts.wordCount.toDouble(),
                      min: 3,
                      max: 10,
                      divisions: 7,
                      onChanged: (v) {
                        _phraseOpts =
                            _phraseOpts.copyWith(wordCount: v.round());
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
                    SwitchListTile(
                      value: _phraseOpts.capitalize,
                      title: Text(l10n.pwdGenCapitalize),
                      onChanged: (v) {
                        _phraseOpts = _phraseOpts.copyWith(capitalize: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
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
            ),
        ],
      ),
    );
  }
}
