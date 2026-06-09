// lib/services/icon_matcher_service.dart
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import '../models/boss.dart';

/// Native Dart/Flutter template matcher for OwO boss card icons.
///
/// It compares cropped screenshot icon slots against your local assets:
///   assets/weapons/<shortcut>.webp
///   assets/passives/<shortcut>.webp
///
/// The returned value is always the command shortcut.
class IconMatcherService {
  static const int _size = 48;

  static List<_IconTemplate>? _weaponTemplates;
  static List<_IconTemplate>? _passiveTemplates;

  // Calibrated from a 600x300 image containing 3 cards of 200x300 each.
  // Debug overlay colors:
  //   GREEN  = weapon slot
  //   RED    = passive 1 slot
  //   BLUE   = passive 2 slot
  //   YELLOW = passive 3 slot (orb edge case)
  //   PURPLE = card boundaries
  // Tuned from your debug overlays. These are intentionally tighter now:
  // - weapon: crops the inner weapon icon area, not the full shiny/ribbon square
  // - passives: crops the tiny icon squares under the weapon, not the left stat icons
  static const _weaponSlot = _IconSlot('weapon', 0.650, 0.702, 0.250, 0.150);

  // Normal two-passive layout used by most weapons.
  static const _passiveSlot1 = _IconSlot('passive1', 0.648, 0.865, 0.086, 0.060);
  static const _passiveSlot2 = _IconSlot('passive2', 0.768, 0.865, 0.086, 0.060);

  // Rune of the Forgotten has ONE passive. In the card art it appears
  // restored to the previous working position from the debug overlay.
  static const _runePassiveSlot = _IconSlot('runePassive1', 0.705, 0.865, 0.086, 0.060);

  // Orb of Potency has THREE passives. They are packed tighter under the orb,
  // so the third slot is inside the card rather than outside the right border.
  // Final tune: red stays fixed, blue is nudged left, yellow restored right.
  static const _orbPassiveSlot1 = _IconSlot('orbPassive1', 0.608, 0.865, 0.086, 0.060);
  static const _orbPassiveSlot2 = _IconSlot('orbPassive2', 0.695, 0.865, 0.086, 0.060);
  static const _orbPassiveSlot3 = _IconSlot('orbPassive3', 0.810, 0.865, 0.086, 0.060);

  static Future<String?> matchWeapon(img.Image card) async {
    await _ensureLoaded();
    final match = _bestForSlot(card, _weaponTemplates!, _weaponSlot, isPassive: false);
    _debugMatch('weapon', match);
    return _acceptedWeapon(match) ? match.shortcut : null;
  }

  static Future<List<String>> matchPassives(img.Image card, {String? weapon}) async {
    await _ensureLoaded();

    final slots = passiveSlots(weapon);
    if (slots <= 0) return const [];

    final slotDefs = _passiveSlotsForWeapon(weapon).take(slots).toList();
    final found = <String>[];

    for (final slot in slotDefs) {
      final match = _bestForSlot(
        card,
        _passiveTemplates!,
        slot,
        isPassive: true,
      );
      _debugMatch(slot.label, match);
      if (_acceptedPassive(match) && match.shortcut != null) {
        found.add(match.shortcut!);
      }
    }

    return found;
  }

  static List<_IconSlot> _passiveSlotsForWeapon(String? weapon) {
    final token = weapon?.trim().toLowerCase();

    if (token == 'rune') {
      return const [_runePassiveSlot];
    }

    if (token == 'orb') {
      return const [_orbPassiveSlot1, _orbPassiveSlot2, _orbPassiveSlot3];
    }

    // crune/lrune and every normal weapon still use the regular two-passive layout.
    return const [_passiveSlot1, _passiveSlot2];
  }

  /// Builds a visual debug overlay showing exactly where the matcher is looking.
  /// This is intentionally dependency-free: DetectionService saves the returned
  /// image as PNG and ImageScreen shows it in the app.
  static img.Image drawDebugOverlay(img.Image source, {List<String?>? weapons}) {
    final out = img.copyCrop(source, x: 0, y: 0, width: source.width, height: source.height);
    final cardW = source.width ~/ 3;

    for (var i = 0; i < 3; i++) {
      final cardX = i * cardW;
      final effectiveW = i == 2 ? source.width - cardX : cardW;

      // Purple card boundary.
      _drawRect(out, cardX, 0, cardX + effectiveW - 1, source.height - 1, 170, 90, 255, thickness: 2);

      final weapon = weapons != null && i < weapons.length ? weapons[i] : null;
      final slots = <_IconSlot>[_weaponSlot, ..._passiveSlotsForWeapon(weapon)];

      for (final slot in slots) {
        final rect = _slotToRect(cardX, 0, effectiveW, source.height, slot, scale: 1.0);
        final search = _slotToRect(cardX, 0, effectiveW, source.height, slot, scale: slot.label == 'weapon' ? 1.16 : 1.22);

        final label = slot.label.toLowerCase();
        final color = label == 'weapon'
            ? (r: 0, g: 255, b: 80)
            : label.contains('3')
                ? (r: 255, g: 220, b: 0)
                : label.contains('2')
                    ? (r: 45, g: 135, b: 255)
                    : (r: 255, g: 45, b: 45);

        // Thin outer search envelope, then thicker base slot.
        _drawRect(out, search.x1, search.y1, search.x2, search.y2, color.r ~/ 2, color.g ~/ 2, color.b ~/ 2, thickness: 1);
        _drawRect(out, rect.x1, rect.y1, rect.x2, rect.y2, color.r, color.g, color.b, thickness: 2);
      }
    }

    return out;
  }

  static _Rect _slotToRect(
    int cardX,
    int cardY,
    int cardW,
    int cardH,
    _IconSlot slot, {
    required double scale,
  }) {
    final w = slot.w * cardW * scale;
    final h = slot.h * cardH * scale;
    final centerX = cardX + (slot.x + slot.w / 2) * cardW;
    final centerY = cardY + (slot.y + slot.h / 2) * cardH;

    final x1 = (centerX - w / 2).round();
    final y1 = (centerY - h / 2).round();
    final x2 = (centerX + w / 2).round();
    final y2 = (centerY + h / 2).round();
    return _Rect(x1, y1, x2, y2);
  }

  static void _drawRect(
    img.Image im,
    int x1,
    int y1,
    int x2,
    int y2,
    int r,
    int g,
    int b, {
    int thickness = 1,
  }) {
    final minX = min(x1, x2).clamp(0, im.width - 1).toInt();
    final maxX = max(x1, x2).clamp(0, im.width - 1).toInt();
    final minY = min(y1, y2).clamp(0, im.height - 1).toInt();
    final maxY = max(y1, y2).clamp(0, im.height - 1).toInt();

    for (var t = 0; t < thickness; t++) {
      for (var x = minX; x <= maxX; x++) {
        _safeSet(im, x, minY + t, r, g, b);
        _safeSet(im, x, maxY - t, r, g, b);
      }
      for (var y = minY; y <= maxY; y++) {
        _safeSet(im, minX + t, y, r, g, b);
        _safeSet(im, maxX - t, y, r, g, b);
      }
    }
  }

  static void _safeSet(img.Image im, int x, int y, int r, int g, int b) {
    if (x < 0 || y < 0 || x >= im.width || y >= im.height) return;
    im.setPixelRgba(x, y, r, g, b, 255);
  }

  static Future<void> _ensureLoaded() async {
    if (_weaponTemplates != null && _passiveTemplates != null) return;

    _weaponTemplates = await _loadTemplates(
      folder: 'weapons',
      shortcuts: kWeaponShortcuts,
      aliases: kWeaponFileAlias,
    );

    _passiveTemplates = await _loadTemplates(
      folder: 'passives',
      shortcuts: kPassiveShortcuts,
      aliases: kPassiveFileAlias,
    );

    if (kDebugMode) {
      debugPrint(
        '[IconMatcher] Loaded ${_weaponTemplates!.length} weapon templates and '
        '${_passiveTemplates!.length} passive templates.',
      );
    }
  }

  static Future<List<_IconTemplate>> _loadTemplates({
    required String folder,
    required List<String> shortcuts,
    required Map<String, String> aliases,
  }) async {
    final templates = <_IconTemplate>[];

    for (final shortcut in shortcuts) {
      final stem = aliases[shortcut] ?? shortcut;
      final candidates = <String>[
        'assets/$folder/$stem.webp',
        'assets/$folder/$stem.png',
        'assets/$folder/${stem.toLowerCase()}.webp',
        'assets/$folder/${stem.toLowerCase()}.png',
        'assets/$folder/${stem.toUpperCase()}.webp',
        'assets/$folder/${stem.toUpperCase()}.png',
      ];

      img.Image? decoded;
      String? usedPath;

      for (final path in candidates) {
        try {
          final data = await rootBundle.load(path);
          decoded = img.decodeImage(data.buffer.asUint8List());
          usedPath = path;
          if (decoded != null) break;
        } catch (_) {
          // Try the next extension/case fallback.
        }
      }

      if (decoded == null) {
        if (kDebugMode) {
          debugPrint('[IconMatcher] Missing asset for $folder/$shortcut. Tried stem "$stem".');
        }
        continue;
      }

      templates.add(_IconTemplate(shortcut, usedPath!, _normalize(decoded)));
    }

    return templates;
  }

  static _Match _bestForSlot(
    img.Image card,
    List<_IconTemplate> templates,
    _IconSlot slot, {
    required bool isPassive,
  }) {
    var best = const _Match(null, double.infinity, double.infinity);
    var second = const _Match(null, double.infinity, double.infinity);
    final top = <_Match>[];

    final offsets = isPassive
        // Tight offsets now that the passive boxes are calibrated. Large offsets
        // were making the matcher slide into the frame/empty background.
        ? const [-0.010, 0.0, 0.010]
        : const [-0.020, -0.010, 0.0, 0.010, 0.020];
    final scales = isPassive
        ? const [0.92, 1.00, 1.10, 1.20]
        : const [0.78, 0.90, 1.00, 1.12, 1.24];

    for (final scale in scales) {
      for (final dx in offsets) {
        for (final dy in offsets) {
          final crop = _cropRelative(card, slot, dx: dx, dy: dy, scale: scale);
          if (crop == null) continue;
          final normalizedCrop = _normalize(crop);

          for (final template in templates) {
            final score = _score(normalizedCrop, template.image);
            _recordTop(top, _Match(template.shortcut, score, double.infinity));
            if (score < best.score) {
              second = best;
              best = _Match(template.shortcut, score, second.score);
            } else if (score < second.score && template.shortcut != best.shortcut) {
              second = _Match(template.shortcut, score, second.score);
            }
          }
        }
      }
    }

    final result = _Match(best.shortcut, best.score, second.score, top: List.unmodifiable(top));
    return result;
  }

  static void _recordTop(List<_Match> top, _Match candidate) {
    final existing = top.indexWhere((m) => m.shortcut == candidate.shortcut);
    if (existing >= 0) {
      if (candidate.score >= top[existing].score) return;
      top.removeAt(existing);
    }

    var inserted = false;
    for (var i = 0; i < top.length; i++) {
      if (candidate.score < top[i].score) {
        top.insert(i, candidate);
        inserted = true;
        break;
      }
    }
    if (!inserted) top.add(candidate);
    if (top.length > 8) top.removeRange(8, top.length);
  }

  static img.Image? _cropRelative(
    img.Image source,
    _IconSlot slot, {
    required double dx,
    required double dy,
    required double scale,
  }) {
    final sw = source.width.toDouble();
    final sh = source.height.toDouble();

    final w = slot.w * sw * scale;
    final h = slot.h * sh * scale;
    final centerX = (slot.x + slot.w / 2 + dx) * sw;
    final centerY = (slot.y + slot.h / 2 + dy) * sh;

    final x = (centerX - w / 2).round().clamp(0, source.width - 1).toInt();
    final y = (centerY - h / 2).round().clamp(0, source.height - 1).toInt();
    final cw = min(w.round(), source.width - x);
    final ch = min(h.round(), source.height - y);

    if (cw < 8 || ch < 8) return null;
    return img.copyCrop(source, x: x, y: y, width: cw, height: ch);
  }

  static img.Image _normalize(img.Image source) {
    final trimmed = _trimIcon(source);
    return img.copyResize(
      trimmed,
      width: _size,
      height: _size,
      interpolation: img.Interpolation.average,
    );
  }

  static img.Image _trimIcon(img.Image source) {
    var minX = source.width;
    var minY = source.height;
    var maxX = -1;
    var maxY = -1;

    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        if (_isIconForeground(source.getPixel(x, y))) {
          if (x < minX) minX = x;
          if (y < minY) minY = y;
          if (x > maxX) maxX = x;
          if (y > maxY) maxY = y;
        }
      }
    }

    if (maxX < minX || maxY < minY) return source;

    final w = maxX - minX + 1;
    final h = maxY - minY + 1;
    final side = max(w, h) + 4;
    final cx = (minX + maxX) / 2.0;
    final cy = (minY + maxY) / 2.0;

    var x = (cx - side / 2).round();
    var y = (cy - side / 2).round();
    x = x.clamp(0, source.width - 1).toInt();
    y = y.clamp(0, source.height - 1).toInt();

    final cw = min(side, source.width - x).toInt();
    final ch = min(side, source.height - y).toInt();
    if (cw < 4 || ch < 4) return source;

    return img.copyCrop(source, x: x, y: y, width: cw, height: ch);
  }

  static double _score(img.Image crop, img.Image template) {
    var total = 0.0;
    var weightTotal = 0.0;

    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        final c = crop.getPixel(x, y);
        final t = template.getPixel(x, y);

        final tw = _templateWeight(t);
        final cw = _cropForegroundWeight(c);
        if (tw < 0.03 && cw < 0.03) continue;

        final colorDiff =
            ((c.r.toDouble() - t.r.toDouble()).abs() +
             (c.g.toDouble() - t.g.toDouble()).abs() +
             (c.b.toDouble() - t.b.toDouble()).abs()) / (255.0 * 3.0);

        final cl = img.getLuminance(c).toDouble() / 255.0;
        final tl = img.getLuminance(t).toDouble() / 255.0;
        final lumDiff = (cl - tl).abs();
        final shapePenalty = (tw - cw).abs();
        final weight = max(tw, cw * 0.75) + 0.08;

        total += ((colorDiff * 0.62) + (lumDiff * 0.18) + (shapePenalty * 0.20)) * weight;
        weightTotal += weight;
      }
    }

    return weightTotal == 0 ? double.infinity : total / weightTotal;
  }

  static bool _isIconForeground(img.Pixel p) {
    final a = _alpha01(p);
    if (a <= 0.08) return false;

    final r = p.r.toDouble() / 255.0;
    final g = p.g.toDouble() / 255.0;
    final b = p.b.toDouble() / 255.0;
    final maxC = max(r, max(g, b));
    final minC = min(r, min(g, b));
    final sat = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
    final lum = img.getLuminance(p).toDouble() / 255.0;

    if (lum > 0.92 && sat < 0.10) return false;
    return sat > 0.10 || lum < 0.86;
  }

  static double _templateWeight(img.Pixel p) => _alpha01(p);

  static double _cropForegroundWeight(img.Pixel p) {
    final a = _alpha01(p);
    if (a <= 0.03) return 0.0;

    final r = p.r.toDouble() / 255.0;
    final g = p.g.toDouble() / 255.0;
    final b = p.b.toDouble() / 255.0;
    final maxC = max(r, max(g, b));
    final minC = min(r, min(g, b));
    final sat = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
    final lum = img.getLuminance(p).toDouble() / 255.0;

    if (lum > 0.94 && sat < 0.12) return 0.02 * a;
    final darkBoost = lum < 0.55 ? 0.45 : 0.0;
    return (sat * 0.75 + darkBoost + 0.15).clamp(0.0, 1.0) * a;
  }

  static double _alpha01(img.Pixel p) {
    try {
      return (p.a.toDouble() / 255.0).clamp(0.0, 1.0);
    } catch (_) {
      return 1.0;
    }
  }

  static bool _acceptedWeapon(_Match match) {
    if (match.shortcut == null || !match.score.isFinite) return false;
    final gap = match.secondScore.isFinite ? match.secondScore - match.score : 1.0;
    return match.score <= 0.46 && (gap >= 0.010 || match.score <= 0.32);
  }

  static bool _acceptedPassive(_Match match) {
    if (match.shortcut == null || !match.score.isFinite) return false;
    final gap = match.secondScore.isFinite ? match.secondScore - match.score : 1.0;
    // Tight passive threshold: after calibration, real passive matches are
    // usually strong (~0.05–0.18). Weak 0.35+ matches were border/background,
    // especially for rune/orb edge slots.
    return match.score <= 0.30 && (gap >= 0.018 || match.score <= 0.18);
  }

  static void _debugMatch(String label, _Match match) {
    if (!kDebugMode) return;
    final name = match.shortcut ?? 'none';
    final gap = match.secondScore.isFinite
        ? (match.secondScore - match.score).toStringAsFixed(3)
        : 'n/a';
    final accepted = label.toLowerCase().contains('passive') ? _acceptedPassive(match) : _acceptedWeapon(match);
    final topText = match.top.isEmpty
        ? ''
        : " top=${match.top.take(5).map((m) => '${m.shortcut}:${m.score.toStringAsFixed(3)}').join(' | ')}";
    debugPrint(
      '[IconMatcher] $label => $name '
      'score=${match.score.toStringAsFixed(3)} gap=$gap accepted=$accepted$topText',
    );
  }
}

class _IconSlot {
  final String label;
  final double x;
  final double y;
  final double w;
  final double h;

  const _IconSlot(this.label, this.x, this.y, this.w, this.h);
}

class _IconTemplate {
  final String shortcut;
  final String assetPath;
  final img.Image image;

  const _IconTemplate(this.shortcut, this.assetPath, this.image);
}

class _Match {
  final String? shortcut;
  final double score;
  final double secondScore;
  final List<_Match> top;

  const _Match(this.shortcut, this.score, this.secondScore, {this.top = const []});
}

class _Rect {
  final int x1;
  final int y1;
  final int x2;
  final int y2;

  const _Rect(this.x1, this.y1, this.x2, this.y2);
}
