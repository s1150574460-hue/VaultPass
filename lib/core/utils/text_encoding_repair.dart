import 'dart:convert';
import 'dart:typed_data';

const Map<int, int> _cp1252UnicodeToByte = {
  0x20AC: 0x80, // €
  0x201A: 0x82, // ‚
  0x0192: 0x83, // ƒ
  0x201E: 0x84, // „
  0x2026: 0x85, // …
  0x2020: 0x86, // †
  0x2021: 0x87, // ‡
  0x02C6: 0x88, // ˆ
  0x2030: 0x89, // ‰
  0x0160: 0x8A, // Š
  0x2039: 0x8B, // ‹
  0x0152: 0x8C, // Œ
  0x017D: 0x8E, // Ž
  0x2018: 0x91, // ‘
  0x2019: 0x92, // ’
  0x201C: 0x93, // “
  0x201D: 0x94, // ”
  0x2022: 0x95, // •
  0x2013: 0x96, // –
  0x2014: 0x97, // —
  0x02DC: 0x98, // ˜
  0x2122: 0x99, // ™
  0x0161: 0x9A, // š
  0x203A: 0x9B, // ›
  0x0153: 0x9C, // œ
  0x017E: 0x9E, // ž
  0x0178: 0x9F, // Ÿ
};

int? _toSingleByte(int rune) {
  if (rune >= 0 && rune <= 0xFF) return rune;
  return _cp1252UnicodeToByte[rune];
}

bool _hasC1Control(Iterable<int> runes) =>
    runes.any((r) => r >= 0x80 && r <= 0x9F);

bool _hasNonLatin1Rune(String text) => text.runes.any((r) => r > 0xFF);

/// Detects false-positive 2-byte UTF-8 pairs formed when a valid uppercase
/// accented Latin letter (`U+00C4..U+00DF`, e.g. `Ä`, `É`, `Ö`, `Ü`, `ß`) is
/// immediately followed by CP1252 smart punctuation (`’`, `–`, `—`, `…`, `€`, `™`)
/// or a Latin-1 symbol (`U+00A0..U+00BF`, e.g. `»`, `°`), such as `"É’s Vault"`
/// or `"Ö–Privat"`.
bool _isLikelyAccentedLatinPlusPunctuation(
  List<int> runBytes,
  List<int> runRunes,
) {
  var nonAsciiByteCount = 0;
  var i = 0;
  while (i < runBytes.length) {
    final b = runBytes[i];
    if (b < 0x80) {
      i++;
      continue;
    }
    // 3-byte / 4-byte sequences (e.g. CJK mojibake `0xE0..0xF4`) are never
    // single accented Latin letters followed by punctuation.
    if (b >= 0xE0) {
      return false;
    }
    if (b >= 0xC4 && b <= 0xDF && i + 1 < runBytes.length) {
      final trailRune = runRunes[i + 1];
      final isSmartPunct = trailRune > 0xFF;
      final isLatin1Symbol = trailRune >= 0xA0 && trailRune <= 0xBF;
      if (isSmartPunct || isLatin1Symbol) {
        nonAsciiByteCount += 2;
        i += 2;
        continue;
      }
    }
    return false;
  }
  // Reject isolated single 2-byte accented-letter + punctuation pairs.
  return nonAsciiByteCount == 2;
}

/// Attempts one strict UTF-8 re-decode of a contiguous single-byte [runBytes]
/// slice and checks if it converges toward valid non-Latin-1 Unicode text.
String? _tryDecodeSingleByteRun(
  List<int> runBytes, {
  List<int>? runRunes,
  int lookaheadDepth = 2,
}) {
  if (runBytes.isEmpty) return null;
  var hasHighByte = false;
  for (final b in runBytes) {
    if (b >= 0x80) {
      hasHighByte = true;
      break;
    }
  }
  if (!hasHighByte) return null;
  if (runRunes != null &&
      runRunes.length == runBytes.length &&
      _isLikelyAccentedLatinPlusPunctuation(runBytes, runRunes)) {
    return null;
  }

  final String decoded;
  try {
    decoded = utf8.decode(Uint8List.fromList(runBytes), allowMalformed: false);
  } on FormatException {
    return null;
  }

  final original = String.fromCharCodes(runBytes);
  if (decoded == original) return null;

  if (_hasNonLatin1Rune(decoded)) {
    return decoded;
  }
  if (_hasC1Control(runBytes) && !_hasC1Control(decoded.runes)) {
    return decoded;
  }

  // Handle multi-encoded mojibake (2x / 3x) where an intermediate round still
  // maps to Latin-1 code points (e.g. "Ã¤Â¸Â»" -> "ä¸»" -> "主").
  if (lookaheadDepth > 0) {
    final nextBytes = <int>[];
    final nextRunes = <int>[];
    var allSingleByte = true;
    for (final rune in decoded.runes) {
      final b = _toSingleByte(rune);
      if (b == null) {
        allSingleByte = false;
        break;
      }
      nextBytes.add(b);
      nextRunes.add(rune);
    }
    if (allSingleByte &&
        _tryDecodeSingleByteRun(
              nextBytes,
              runRunes: nextRunes,
              lookaheadDepth: lookaheadDepth - 1,
            ) !=
            null) {
      return decoded;
    }
  }

  return null;
}

/// Repairs UTF-8 strings that were mis-decoded as ISO-8859-1 or Windows-1252
/// (including up to 3x multi-encoded mojibake and mixed strings) while leaving
/// valid UTF-8, ASCII, Western European words, and punctuation untouched.
String repairMojibakeText(String raw) {
  if (raw.isEmpty) return raw;
  var current = raw;
  for (var round = 0; round < 3; round++) {
    final out = StringBuffer();
    final runBytes = <int>[];
    final runRunes = <int>[];
    var changed = false;

    void flushRun() {
      if (runBytes.isEmpty) return;
      final repairedRun = _tryDecodeSingleByteRun(
        runBytes,
        runRunes: runRunes,
        lookaheadDepth: 2 - round,
      );
      if (repairedRun != null) {
        out.write(repairedRun);
        changed = true;
      } else {
        out.write(String.fromCharCodes(runRunes));
      }
      runBytes.clear();
      runRunes.clear();
    }

    for (final rune in current.runes) {
      final b = _toSingleByte(rune);
      if (b != null) {
        runBytes.add(b);
        runRunes.add(rune);
      } else {
        flushRun();
        out.writeCharCode(rune);
      }
    }
    flushRun();

    if (!changed) break;
    current = out.toString();
  }
  return current;
}
