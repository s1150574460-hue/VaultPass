import 'dart:math';

import '../crypto/native_crypto.dart';
import '../crypto/vault_crypto.dart';
import 'eff_wordlist.dart';

enum PasswordStrengthLevel {
  veryWeak(0, '极弱'),
  weak(1, '弱'),
  fair(2, '一般'),
  strong(3, '强'),
  veryStrong(4, '极强');

  const PasswordStrengthLevel(this.score, this.label);
  final int score;
  final String label;

  static PasswordStrengthLevel fromScore(int score) {
    return switch (score.clamp(0, 4)) {
      0 => PasswordStrengthLevel.veryWeak,
      1 => PasswordStrengthLevel.weak,
      2 => PasswordStrengthLevel.fair,
      3 => PasswordStrengthLevel.strong,
      _ => PasswordStrengthLevel.veryStrong,
    };
  }
}

class PasswordStrengthReport {
  const PasswordStrengthReport({
    required this.level,
    required this.entropyBits,
    this.warning,
    this.warningCode,
    this.suggestions = const [],
    this.guessesLog10,
    this.usedZxcvbn = false,
  });

  final PasswordStrengthLevel level;
  final double entropyBits;
  final String? warning;
  final int? warningCode;
  final List<String> suggestions;
  final double? guessesLog10;
  final bool usedZxcvbn;
}

class PasswordGeneratorOptions {
  const PasswordGeneratorOptions({
    this.length = 16,
    this.includeUppercase = true,
    this.includeLowercase = true,
    this.includeDigits = true,
    this.includeSymbols = true,
    this.excludeAmbiguous = false,
  });

  final int length;
  final bool includeUppercase;
  final bool includeLowercase;
  final bool includeDigits;
  final bool includeSymbols;
  final bool excludeAmbiguous;

  PasswordGeneratorOptions copyWith({
    int? length,
    bool? includeUppercase,
    bool? includeLowercase,
    bool? includeDigits,
    bool? includeSymbols,
    bool? excludeAmbiguous,
  }) {
    return PasswordGeneratorOptions(
      length: length ?? this.length,
      includeUppercase: includeUppercase ?? this.includeUppercase,
      includeLowercase: includeLowercase ?? this.includeLowercase,
      includeDigits: includeDigits ?? this.includeDigits,
      includeSymbols: includeSymbols ?? this.includeSymbols,
      excludeAmbiguous: excludeAmbiguous ?? this.excludeAmbiguous,
    );
  }
}

class PassphraseOptions {
  const PassphraseOptions({
    this.wordCount = 5,
    this.separator = '-',
    this.capitalize = true,
    this.includeNumber = true,
  });

  final int wordCount;
  final String separator;
  final bool capitalize;
  final bool includeNumber;

  PassphraseOptions copyWith({
    int? wordCount,
    String? separator,
    bool? capitalize,
    bool? includeNumber,
  }) {
    return PassphraseOptions(
      wordCount: wordCount ?? this.wordCount,
      separator: separator ?? this.separator,
      capitalize: capitalize ?? this.capitalize,
      includeNumber: includeNumber ?? this.includeNumber,
    );
  }
}

class PasswordGenerator {
  static final _random = Random.secure();

  static const _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _lower = 'abcdefghijklmnopqrstuvwxyz';
  static const _digits = '0123456789';
  static const _upperNoAmbiguous = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const _lowerNoAmbiguous = 'abcdefghijkmnopqrstuvwxyz';
  static const _digitsNoAmbiguous = '23456789';
  static const _symbols = '!@#\$%^&*()-_=+[]{};:,.<>?';

  /// Generates a cryptographically random password guaranteeing at least one character
  /// from each enabled character class.
  static String generateRandom(PasswordGeneratorOptions options) {
    final sets = <String>[];
    if (options.includeUppercase) {
      sets.add(options.excludeAmbiguous ? _upperNoAmbiguous : _upper);
    }
    if (options.includeLowercase) {
      sets.add(options.excludeAmbiguous ? _lowerNoAmbiguous : _lower);
    }
    if (options.includeDigits) {
      sets.add(options.excludeAmbiguous ? _digitsNoAmbiguous : _digits);
    }
    if (options.includeSymbols) {
      sets.add(_symbols);
    }

    if (sets.isEmpty) {
      sets.add(_lower);
    }

    final length = options.length.clamp(4, 128);
    final allChars = sets.join();
    final chars = <String>[];

    for (final s in sets) {
      if (chars.length < length) {
        chars.add(s[_random.nextInt(s.length)]);
      }
    }
    while (chars.length < length) {
      chars.add(allChars[_random.nextInt(allChars.length)]);
    }

    // Fisher-Yates shuffle with Random.secure()
    for (var i = chars.length - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final tmp = chars[i];
      chars[i] = chars[j];
      chars[j] = tmp;
    }

    return chars.join();
  }

  /// Number of words in the embedded Diceware passphrase dictionary (EFF Large Wordlist).
  static int get passphraseWordlistSize => EffWordlist.words.length;

  /// Generates an easy-to-remember passphrase from the EFF 7,776-word Diceware wordlist.
  static String generatePassphrase(PassphraseOptions options) {
    final count = options.wordCount.clamp(3, 12);
    final dict = EffWordlist.words;
    final words = <String>[];
    for (var i = 0; i < count; i++) {
      var word = dict[_random.nextInt(dict.length)];
      if (options.capitalize && word.isNotEmpty) {
        word = word[0].toUpperCase() + word.substring(1);
      }
      words.add(word);
    }
    if (options.includeNumber && words.isNotEmpty) {
      final idx = _random.nextInt(words.length);
      words[idx] = '${words[idx]}${_random.nextInt(90) + 10}';
    }
    return words.join(options.separator);
  }

  static final RegExp _lowerRegex = RegExp(r'[a-z]');
  static final RegExp _upperRegex = RegExp(r'[A-Z]');
  static final RegExp _digitRegex = RegExp(r'[0-9]');
  static final RegExp _symbolRegex = RegExp(r'[^a-zA-Z0-9]');
  static final RegExp _yearRegex = RegExp(r'(?:19\d{2}|20[0-3]\d)');
  static final Set<String> _keyboardNgrams4 = {
    for (final row in _keyboardRows) ...[
      for (var i = 0; i <= row.length - 4; i++) row.substring(i, i + 4),
      for (var i = 0; i <= row.length - 4; i++)
        String.fromCharCodes(row.substring(i, i + 4).codeUnits.reversed),
    ],
  };

  static double estimateEntropyBits(String password) {
    if (password.isEmpty) return 0;
    var pool = 0;
    if (_lowerRegex.hasMatch(password)) pool += 26;
    if (_upperRegex.hasMatch(password)) pool += 26;
    if (_digitRegex.hasMatch(password)) pool += 10;
    if (_symbolRegex.hasMatch(password)) pool += 32;
    if (pool == 0) pool = 26;

    // Penalize repeated characters / trivial sequences
    final uniqueRunes = <int>{};
    for (final r in password.runes) {
      uniqueRunes.add(r);
    }
    final uniqueRatio = uniqueRunes.length / password.length;
    final rawBits = password.length * (log(pool) / ln2);
    var bits = rawBits * (0.45 + 0.55 * uniqueRatio);

    final patternPenalty = _detectWeakPatternPenalty(password);
    if (patternPenalty > 0) {
      bits = max(12.0, bits * (1.0 - patternPenalty));
    }
    return bits;
  }

  static double _detectWeakPatternPenalty(String password) {
    final lower = password.toLowerCase();
    var penalty = 0.0;

    // 1. Common weak base word (e.g. Qwerty2026!, Admin@2025, Password123!)
    for (final weak in _commonWeakPasswords) {
      if (weak.length >= 4 && lower.contains(weak)) {
        penalty = max(penalty, 0.62);
        break;
      }
    }

    // 2. Keyboard spatial runs (len >= 4)
    if (lower.length >= 4) {
      for (var i = 0; i <= lower.length - 4; i++) {
        if (_keyboardNgrams4.contains(lower.substring(i, i + 4))) {
          penalty = max(penalty, 0.58);
          break;
        }
      }
    }

    // 3. Ascending / descending alphanumeric runs (len >= 4, e.g. abcd, 1234, 9876)
    final units = lower.codeUnits;
    var ascRun = 1;
    var descRun = 1;
    var maxSeqRun = 1;
    var repeatRun = 1;
    var maxRepeatRun = 1;
    for (var i = 1; i < units.length; i++) {
      final diff = units[i] - units[i - 1];
      ascRun = (diff == 1) ? ascRun + 1 : 1;
      descRun = (diff == -1) ? descRun + 1 : 1;
      repeatRun = (diff == 0) ? repeatRun + 1 : 1;
      maxSeqRun = max(maxSeqRun, max(ascRun, descRun));
      maxRepeatRun = max(maxRepeatRun, repeatRun);
    }
    if (maxSeqRun >= 4) {
      penalty = max(penalty, 0.45);
    }
    if (maxRepeatRun >= 3) {
      penalty = max(penalty, 0.40);
    }

    // 4. Year / date suffix patterns (1990..2039 or MMDD/YYMMDD) combined with low structural variety
    if (_yearRegex.hasMatch(lower)) {
      penalty += 0.22;
    }

    return penalty.clamp(0.0, 0.78);
  }

  static PasswordStrengthReport evaluateStrength(
    String password, {
    List<String> userInputs = const [],
  }) {
    if (password.isEmpty) {
      return const PasswordStrengthReport(
        level: PasswordStrengthLevel.veryWeak,
        entropyBits: 0,
      );
    }

    if (VaultCrypto.isNativeCryptoActive) {
      final zxcvbnRes = NativeCrypto.evaluatePasswordZxcvbn(
        password,
        userInputs: userInputs,
      );
      if (zxcvbnRes != null) {
        final bits = (zxcvbnRes.guessesLog10 * 3.321928094887362)
            .clamp(0.0, 256.0)
            .toDouble();
        var level = PasswordStrengthLevel.fromScore(zxcvbnRes.score);
        // Penalize exact/contained known weak bases or combined keyboard+year patterns.
        final lower = password.toLowerCase();
        var warning = _warningFromCode(zxcvbnRes.warningCode);
        int? warningCode =
            warning != null ? zxcvbnRes.warningCode : null;
        if (level.score >= 2 && _commonWeakPasswords.contains(lower)) {
          level = PasswordStrengthLevel.veryWeak;
          if (warning == null) {
            warning = '属于常见弱密码，极易被字典攻击破解';
            warningCode = 15;
          }
        } else if (level.score >= 2 &&
            zxcvbnRes.guessesLog10 < 10 &&
            _detectWeakPatternPenalty(password) >= 0.58) {
          level = PasswordStrengthLevel.weak;
          if (warning == null) {
            warning = '包含常见弱密码词根、键盘路径或年份组合，容易被猜解';
            warningCode = 16;
          }
        }
        return PasswordStrengthReport(
          level: level,
          entropyBits: bits,
          warning: warning,
          warningCode: warningCode,
          suggestions: _suggestionsFromMask(zxcvbnRes.suggestionMask),
          guessesLog10: zxcvbnRes.guessesLog10,
          usedZxcvbn: true,
        );
      }
    }

    final lower = password.toLowerCase();
    final isCommon = _commonWeakPasswords.contains(lower);
    final bits = estimateEntropyBits(password);

    if (isCommon || password.length < 6 || bits < 28) {
      return PasswordStrengthReport(
        level: PasswordStrengthLevel.veryWeak,
        entropyBits: isCommon ? 12 : bits,
      );
    }
    if (password.length < 9 || bits < 45) {
      return PasswordStrengthReport(
        level: PasswordStrengthLevel.weak,
        entropyBits: bits,
      );
    }
    if (bits < 62) {
      return PasswordStrengthReport(
        level: PasswordStrengthLevel.fair,
        entropyBits: bits,
      );
    }
    if (bits < 84) {
      return PasswordStrengthReport(
        level: PasswordStrengthLevel.strong,
        entropyBits: bits,
      );
    }
    return PasswordStrengthReport(
      level: PasswordStrengthLevel.veryStrong,
      entropyBits: bits,
    );
  }

  static String? _warningFromCode(int code) {
    return switch (code) {
      1 => '连续键盘按键路径极易被猜测',
      2 => '短键盘规律组合容易被猜测',
      3 => '单字符重复（如 aaa）极易被破解',
      4 => '重复片段组合仅略强于简单重复',
      5 => '属于全球 Top-10 高危常见密码',
      6 => '属于全球 Top-100 常见弱密码',
      7 => '属于非常常见的弱密码',
      8 => '与常见弱密码高度相似',
      9 => '连续字母或数字序列（如 abc / 1234）易被猜测',
      10 => '包含近期年份容易被猜中',
      11 => '单个常见英文单词易被字典攻击',
      12 => '包含常见日期模式容易被猜中',
      13 => '纯姓名或常见姓氏组合易被猜中',
      14 => '包含常见人名或姓氏',
      _ => null,
    };
  }

  static List<String> _suggestionsFromMask(int mask) {
    if (mask == 0) return const [];
    const mapping = <int, String>{
      0: '建议使用多个不常见的随机词组合，避免常用短语',
      1: '可减少无规律符号堆砌，优先增加总长度与词数',
      2: '建议再增加一两个不常见词汇',
      3: '仅首字母大写对提升安全性帮助有限',
      4: '全大写密码几乎与全小写一样容易被破解',
      5: '将单词倒序拼写并不能有效抵御字典攻击',
      6: '常见字符替换（如用 @ 代替 a）容易被规则破解',
      7: '避免直线键盘排列，增加更多转折与长度',
      8: '避免使用重复的字符或词组',
      9: '避免连续递增或递减的字符序列',
      10: '避免使用近期年份',
      11: '避免使用与个人或站点相关的年份',
      12: '避免使用生日等与个人相关的日期和年份',
    };
    final out = <String>[];
    for (final entry in mapping.entries) {
      if ((mask & (1 << entry.key)) != 0) {
        out.add(entry.value);
      }
    }
    return out;
  }

  static const _keyboardRows = [
    '1234567890',
    'qwertyuiop',
    'asdfghjkl',
    'zxcvbnm',
    '1qaz2wsx3edc4rfv5tgb6yhn7ujm',
    'qazwsxedcrfvtgbyhnujmikolp',
  ];

  static const _commonWeakPasswords = {
    '123456',
    '1234567',
    '12345678',
    '123456789',
    '1234567890',
    'password',
    'passw0rd',
    'qwerty',
    'qwerty123',
    'qazwsx',
    '1qaz2wsx',
    'abc123',
    'admin',
    'admin123',
    'administrator',
    'root',
    'welcome',
    '111111',
    '000000',
    '666666',
    '888888',
    'letmein',
    'iloveyou',
    'monkey',
    'dragon',
    'master',
    'sunshine',
    'princess',
    'football',
    'baseball',
    'test',
    'test123',
    'guest',
    'default',
    'changeme',
    'p@ssword',
    'p@ssw0rd',
    'mima',
    'a123456',
  };
}
