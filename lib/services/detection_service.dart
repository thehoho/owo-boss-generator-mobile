// lib/services/detection_service.dart
import 'dart:io';
import 'dart:math';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import '../models/boss.dart';
import 'icon_matcher_service.dart';

class DetectionService {
  static final _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  /// Main entry point. Returns 3 Boss objects from a boss screenshot.
  static Future<List<Boss>> processImage(File imageFile) async {

    final bytes = await imageFile.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw Exception('Could not decode image');

    RecognizedText recognized;
    try {
      final inputImage = InputImage.fromFile(imageFile);
      recognized = await _textRecognizer.processImage(inputImage);
    } catch (e) {
      if (e.toString().contains('MissingPlugin') ||
          e.toString().contains('No implementation')) {
        throw Exception(
          'OCR requires Android or iOS.\n'
          'Run on your phone: flutter run -d <android-device>\n'
          'Or connect a device: flutter devices',
        );
      }
      rethrow;
    }

    final cardW = decoded.width ~/ 3;
    final results = <Boss>[];

    for (int i = 0; i < 3; i++) {
      final cardX = i * cardW;
      final cardWidth = i == 2 ? decoded.width - cardX : cardW;
      final card = img.copyCrop(
        decoded,
        x: cardX,
        y: 0,
        width: cardWidth,
        height: decoded.height,
      );

      final cardText = _textForCard(recognized, cardX, cardX + cardWidth);
      results.add(await _parseCard(card, cardText));
    }

    return results;
  }

  // ── OCR text extraction ────────────────────────────────────────

  static String _textForCard(RecognizedText recognized, int x1, int x2) {
    final lines = <String>[];

    // Line-level splitting is more reliable than block-level splitting for
    // Discord screenshots, because ML Kit sometimes groups text across cards.
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final box = line.boundingBox;
        final centerX = box.left + (box.width / 2);
        final overlaps = box.right >= x1 && box.left <= x2;
        final centerInside = centerX >= x1 && centerX < x2;
        if (centerInside || overlaps) lines.add(line.text);
      }
    }

    return lines.join('\n');
  }

  // ── Card parsing ───────────────────────────────────────────────

  static Future<Boss> _parseCard(img.Image card, String ocrText) async {
    final level = _extractLevel(ocrText, card);
    final rarity = _extractRarity(ocrText);
    final animal = _extractAnimal(ocrText);
    final hpData = _extractHP(ocrText, level: level);

    // Frame/quality detection was unreliable, so image mode now defaults to 55.
    // The user can still tap the QE chip and adjust it manually.
    const qe = 55;

    final weapon = await IconMatcherService.matchWeapon(card);
    final passives = await IconMatcherService.matchPassives(card, weapon: weapon);

    return Boss(
      level: level,
      rarity: rarity,
      animal: animal,
      weapon: weapon,
      passives: passives,
      hp: hpData.$1,
      qe: qe,
      isDead: hpData.$1 == 0,
    );
  }

  // ── Level extraction with 1/7 disambiguation ──────────────────

  static int? _extractLevel(String text, img.Image card) {
    final normalized = text
        .replaceAll('Ｌ', 'L')
        .replaceAll('ｌ', 'l')
        .replaceAll('丨', 'l')
        .replaceAll('|', 'l')
        .replaceAll('I', 'l');

    final patterns = [
      RegExp(r'\b[Ll][Vv][Ll]?\s*[:#-]?\s*(\d{1,3})\b'),
      RegExp(r'\b[Ll]evel\s*[:#-]?\s*(\d{1,3})\b', caseSensitive: false),
      RegExp(r'\b(?:Common|Uncommon|Rare|Epic|Mythical|Legendary|Fabled|Hidden|Distorted|Patreon|Gem|Bot)\s+(\d{1,3})\b', caseSensitive: false),
    ];

    for (final p in patterns) {
      final m = p.firstMatch(normalized);
      if (m != null) {
        final numStr = m.group(1)!;
        final raw = int.tryParse(numStr);
        if (raw == null) return null;
        return _correctLevelDigits(numStr, card) ?? raw;
      }
    }

    // Fallback: take the first sane number before the animal/rarity line.
    final nums = RegExp(r'\b\d{1,3}\b').allMatches(normalized).map((m) => m.group(0)!).toList();
    for (final n in nums) {
      final v = int.tryParse(n);
      if (v != null && v >= 1 && v <= 200) return _correctLevelDigits(n, card) ?? v;
    }
    return null;
  }

  static int? _correctLevelDigits(String numStr, img.Image card) {
    if (!numStr.contains('1') && !numStr.contains('7')) return int.tryParse(numStr);

    final x1 = (card.width * 0.18).toInt();
    final x2 = (card.width * 0.82).toInt();
    final y1 = (card.height * 0.02).toInt();
    final y2 = (card.height * 0.20).toInt();

    final colActivity = <int>[];
    for (int x = x1; x < x2; x++) {
      int bright = 0;
      for (int y = y1; y < y2; y++) {
        final px = card.getPixel(x, y);
        final lum = img.getLuminance(px).toDouble();
        if (lum > 160) bright++;
      }
      colActivity.add(bright);
    }

    final active = <int>[];
    for (int i = 0; i < colActivity.length; i++) {
      if (colActivity[i] > 0) active.add(i);
    }
    if (active.isEmpty) return int.tryParse(numStr);

    final groups = <List<int>>[];
    var grp = [active.first];
    for (int i = 1; i < active.length; i++) {
      if (active[i] - active[i - 1] > 3) {
        groups.add(grp);
        grp = [active[i]];
      } else {
        grp.add(active[i]);
      }
    }
    groups.add(grp);

    if (groups.length < numStr.length) return int.tryParse(numStr);

    final corrected = numStr.split('');
    final digitGroups = groups.take(numStr.length).toList();
    for (int i = 0; i < numStr.length; i++) {
      if (numStr[i] != '1') continue;
      final g = digitGroups[i];
      final gx1 = x1 + g.first;
      final gx2 = x1 + g.last + 1;
      int topCols = 0;
      for (int x = gx1; x < gx2; x++) {
        for (int row = 0; row < min(3, y2 - y1); row++) {
          final px = card.getPixel(x, y1 + row);
          if (img.getLuminance(px).toDouble() > 160) {
            topCols++;
            break;
          }
        }
      }
      final spread = topCols / max(1, gx2 - gx1);
      if (spread >= 0.6 && (gx2 - gx1) >= 5) corrected[i] = '7';
    }

    return int.tryParse(corrected.join());
  }

  // ── Rarity extraction ─────────────────────────────────────────

  static String? _extractRarity(String text) {
    const rarities = [
      'Distorted', 'Hidden', 'Fabled', 'Legendary', 'Mythical', 'Epic', 'Rare',
      'Uncommon', 'Common', 'Patreon', 'Gem', 'Bot', 'Special',
    ];
    final lower = text.toLowerCase();
    for (final r in rarities) {
      if (lower.contains(r.toLowerCase())) return r;
    }
    return null;
  }

  // ── Animal extraction ─────────────────────────────────────────

  static const _kRarityWords = {
    'common', 'uncommon', 'rare', 'epic', 'mythical', 'legendary',
    'fabled', 'hidden', 'special', 'patreon', 'gem', 'bot', 'distorted',
    'lvl', 'level',
  };

  static String? _extractAnimal(String text) {
    final normalized = text
        .replaceAll('Ｌ', 'L')
        .replaceAll('ｌ', 'l')
        .replaceAll('|', 'l');
    final lower = normalized.toLowerCase();

    // Best case: OCR gives us a title line like "Lvl 33 Rare Rabbit".
    // The animal is whatever appears after the rarity word, even if it is a
    // temporary/special animal that is not in kAnimals yet.
    final titlePatterns = [
      RegExp(
        r'\blvl\s*\d{1,3}\s+(common|uncommon|rare|epic|mythical|legendary|fabled|hidden|distorted|patreon|gem|bot|special)\s+([a-z0-9_\- ]{2,})',
        caseSensitive: false,
      ),
      RegExp(
        r'\b(common|uncommon|rare|epic|mythical|legendary|fabled|hidden|distorted|patreon|gem|bot|special)\s+([a-z0-9_\- ]{2,})',
        caseSensitive: false,
      ),
    ];

    for (final pattern in titlePatterns) {
      for (final m in pattern.allMatches(lower)) {
        final raw = m.group(2) ?? '';
        final candidate = _cleanAnimalToken(_cutAnimalNoise(raw));
        if (candidate.length >= 2 && !_kRarityWords.contains(candidate)) {
          return candidate;
        }
      }
    }

    // Known-animal fallback for messy OCR lines.
    final words = lower
        .replaceAll(RegExp(r'[^a-z0-9_\- ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2 && !_kRarityWords.contains(w))
        .map(_cleanAnimalToken)
        .where((w) => w.isNotEmpty)
        .toList();

    for (final w in words) {
      if (kAnimals.contains(w)) return w;
    }

    String? best;
    var bestDist = 999;
    for (final w in words) {
      for (final a in kAnimals) {
        final d = _levenshtein(w, a);
        if (d < bestDist && d <= 2) {
          bestDist = d;
          best = a;
        }
      }
    }

    // Final fallback: preserve the first reasonable unknown token instead of
    // returning null. This lets new/event animals still generate commands.
    return best ?? (words.isNotEmpty ? words.first : null);
  }

  static String _cutAnimalNoise(String raw) {
    var cleaned = raw
        .replaceAll(RegExp(r'\b(?:hp|wp|str|att|pa|pr|mag|ma|mr)\b.*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\d[\d,]*\s*/\s*\d[\d,]*.*'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final words = cleaned.split(' ').where((w) => w.trim().isNotEmpty).toList();
    while (words.isNotEmpty && _kRarityWords.contains(_cleanAnimalToken(words.first))) {
      words.removeAt(0);
    }
    return words.join(' ');
  }

  static String _cleanAnimalToken(String token) => token
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_\-]'), '')
      .replaceAll('-', '')
      .trim();

  // ── HP extraction ─────────────────────────────────────────────

  static (int, int) _extractHP(String text, {int? level}) {
    final slash = RegExp(r'(\d[\d,]*)\s*/\s*(\d[\d,]*)').firstMatch(text);
    if (slash != null) {
      final cur = int.tryParse(slash.group(1)!.replaceAll(',', '')) ?? 0;
      final mx = int.tryParse(slash.group(2)!.replaceAll(',', '')) ?? 0;
      return (cur, mx);
    }

    // Discord boss stat row order is HP, WP, PA, PR, MA, MR.
    // OCR often sees only the numbers, so after removing the level,
    // the first large-ish remaining number is usually the current HP.
    final numbers = RegExp(r'\b\d[\d,]*\b')
        .allMatches(text)
        .map((m) => int.tryParse(m.group(0)!.replaceAll(',', '')))
        .whereType<int>()
        .toList();

    final filtered = <int>[];
    var skippedLevel = false;
    for (final n in numbers) {
      if (!skippedLevel && level != null && n == level) {
        skippedLevel = true;
        continue;
      }
      // Ignore tiny single stat percentages/noise before HP fallback.
      if (n >= 20 || n == 0) filtered.add(n);
    }

    if (filtered.isNotEmpty) return (filtered.first, 0);
    return (0, 0);
  }

  // ── Helpers ───────────────────────────────────────────────────

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = min(min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }
}
