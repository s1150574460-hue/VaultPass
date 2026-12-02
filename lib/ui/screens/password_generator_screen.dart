import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/password_generator.dart';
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
    final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          clearSec > 0
              ? '已复制密码到剪贴板（$clearSec 秒后自动清除）'
              : '已复制密码到剪贴板',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('强密码生成器'),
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
                          label: const Text('重新生成'),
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
                          label: Text(widget.pickMode ? '使用此密码' : '复制密码'),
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
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.password_rounded),
                label: Text('随机强密码'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.short_text_rounded),
                label: Text('易记短语'),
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
                        const Text('密码长度'),
                        Text(
                          '${_randomOpts.length} 位',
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
                      title: const Text('包含大写字母 (A-Z)'),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeUppercase: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.includeLowercase,
                      title: const Text('包含小写字母 (a-z)'),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeLowercase: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.includeDigits,
                      title: const Text('包含数字 (0-9)'),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeDigits: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.includeSymbols,
                      title: const Text('包含特殊符号 (!@#\$...)'),
                      onChanged: (v) {
                        _randomOpts = _randomOpts.copyWith(includeSymbols: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _randomOpts.excludeAmbiguous,
                      title: const Text('排除易混淆字符 (0/O, 1/l/I)'),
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
                        const Text('单词数量'),
                        Text(
                          '${_phraseOpts.wordCount} 个',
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
                    const Text('分隔符'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: ['-', '_', '.', ' '].map((sep) {
                        final label = sep == ' ' ? '空格' : sep;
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
                      title: const Text('首字母大写'),
                      onChanged: (v) {
                        _phraseOpts = _phraseOpts.copyWith(capitalize: v);
                        _regenerate();
                      },
                    ),
                    SwitchListTile(
                      value: _phraseOpts.includeNumber,
                      title: const Text('附加随机数字'),
                      onChanged: (v) {
                        _phraseOpts = _phraseOpts.copyWith(includeNumber: v);
                        _regenerate();
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '词表：EFF 7,776 词标准词库（约 12.9 bits/词）',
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
