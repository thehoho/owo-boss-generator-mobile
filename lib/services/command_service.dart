// lib/services/command_service.dart
import '../models/boss.dart';

class CommandService {
  static String build(List<Boss> bosses, {int? qeOverride}) {
    final parts = bosses.map((b) => b.toCommandPart()).join(', ');
    final hps = bosses.map((b) => b.hp.toString()).join(' ');
    final qe = qeOverride ?? _avgQe(bosses);
    return 'neon b myself vs $parts -hp $hps -m -qe$qe';
  }

  static int _avgQe(List<Boss> bosses) {
    if (bosses.isEmpty) return 55;
    return (bosses.map((b) => b.qe).reduce((a, b) => a + b) / bosses.length).round();
  }

  // ── Text mode exact blueprint parser ─────────────────────────
  // Adapted from Ben Silvester blueprint logic, with:
  // - app command aliases (xbow, bgaz, aedge, ascept, sythe, kno, gslay, res)
  // - support for +**41%**, -**31.2%**, and **+41%** style Discord values
  // - duplicate passives preserved
  // - Living Hive one-value fallback

  static (String, List<String>) parseTextMode(
    String boss1,
    String boss2,
    String boss3,
    String hp1,
    String hp2,
    String hp3,
  ) {
    final hps = [hp1, hp2, hp3].map(_normalizeHp).toList();
    final warnings = <String>[];

    final allBlocks = <String>[];
    for (final text in [boss1, boss2, boss3]) {
      allBlocks.addAll(_splitBlocks(text));
    }

    if (allBlocks.length != 3) {
      throw Exception(
        'Expected 3 bosses, found ${allBlocks.length}.\n'
        'Paste one boss message per box, or paste all 3 copied messages into the boxes.',
      );
    }

    try {
      final blueprints = <String>[];
      for (final block in allBlocks) {
        blueprints.add(_parseExactBlueprint(block));
      }
      return ('neon b myself vs ${blueprints.join(', ')} -hp ${hps.join(' ')} -m', warnings);
    } catch (e) {
      warnings.add('Exact parser failed, so I used the fallback -qe parser: ${_cleanError(e)}');
      return _parseTextModeFallback(allBlocks, hps, warnings);
    }
  }

  static String _parseExactBlueprint(String rawText) {
    final text = _normalizeDiscordText(rawText);

    final wearMatch = RegExp(r'\*\*Wear:\*\*\s*`?(\w+)`?', caseSensitive: false).firstMatch(text);
    if (wearMatch == null) {
      throw Exception('Could not find wear. Expected **Wear:** `DECENT`.');
    }

    final wear = wearMatch.group(1)!.toUpperCase();
    final wearMult = _wears[wear];
    if (wearMult == null) throw Exception('Unknown wear: $wear');

    final animalMatch = RegExp(r'##\s*Lvl\s+(\d+)\s+([^<\n]+)', caseSensitive: false).firstMatch(text);
    if (animalMatch == null) {
      throw Exception('Could not find boss level/name. Expected ## Lvl 41 Epic Sheep.');
    }

    final animalLevel = animalMatch.group(1)!;
    final animalName = _animalTokenFromTitle(animalMatch.group(2)!);
    final animal = '$animalLevel $animalName'.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

    final weaponHeaderMatch = RegExp(
      r'###\s*(.*?)(?=\*\*Quality:\*\*|\*\*Wear:\*\*|\*\*Type:\*\*|\*\*Weapon Cost:\*\*|\n|$)',
      caseSensitive: false,
    ).firstMatch(text);
    if (weaponHeaderMatch == null) throw Exception('Could not find weapon header.');

    final weaponType = _stripLeadingModifiers(weaponHeaderMatch.group(1)!).join(' ').trim();
    final weaponKey = _nameKey(weaponType);
    final weaponDef = _weapons[weaponKey];
    if (weaponDef == null) throw Exception('Unknown weapon parsed as "$weaponType".');

    final passiveBlocks = RegExp(r'\*\*__(.*?)__\*\*').allMatches(text).toList();
    RegExpMatch? firstRealPassive;
    for (final block in passiveBlocks) {
      if (_passives.containsKey(_nameKey(block.group(1)!))) {
        firstRealPassive = block;
        break;
      }
    }

    final weaponSection = firstRealPassive == null ? text : text.substring(0, firstRealPassive.start);

    double? wpCost;
    if (weaponKey != _nameKey('Orb of Potency') && weaponKey != _nameKey('Rune of the Forgotten')) {
      final wpCostMatch = RegExp(r'\*\*Weapon Cost:\*\*\s*(\d+(?:\.\d*)?)', caseSensitive: false).firstMatch(weaponSection);
      if (wpCostMatch == null) throw Exception('Could not find Weapon Cost for $weaponType.');
      wpCost = double.parse(wpCostMatch.group(1)!);
    }

    final weaponValues = _extractBoldNumbers(weaponSection);

    final qualityMatch = RegExp(r'\*\*Quality:\*\*.*?(\d+(?:\.\d*)?)%', caseSensitive: false).firstMatch(weaponSection);
    if (qualityMatch != null && weaponValues.isNotEmpty) {
      final quality = double.parse(qualityMatch.group(1)!);
      if ((weaponValues.first - quality).abs() < 0.0001) {
        weaponValues.removeAt(0);
      }
    }

    late final List<double> wValues;
    if (weaponKey == _nameKey('Bleeding Gaze')) {
      wValues = [wpCost!, ...weaponValues];
    } else if (weaponKey == _nameKey('Orb of Potency')) {
      wValues = <double>[];
    } else if (weaponKey == _nameKey('Rune of the Forgotten')) {
      wValues = weaponValues;
    } else {
      wValues = [...weaponValues, wpCost!];
    }

    final wRarities = _convertValuesToRarities(
      wearMult: wearMult,
      label: weaponType,
      ranges: weaponDef.values,
      values: wValues,
    );

    final passiveBlueprints = <String>[];
    final realPassiveBlocks = passiveBlocks
        .where((block) => _passives.containsKey(_nameKey(block.group(1)!)))
        .toList();

    for (var i = 0; i < realPassiveBlocks.length; i++) {
      final match = realPassiveBlocks[i];
      final passiveName = match.group(1)!.trim();
      final passiveKey = _nameKey(passiveName);
      final passiveDef = _passives[passiveKey]!;

      // Read until the next REAL passive, not the next status/effect block.
      // This matters for passives like Adaptation / Living Hive / Frost Armor,
      // where the numeric values can live inside effect descriptions.
      final start = match.end;
      final end = i + 1 < realPassiveBlocks.length ? realPassiveBlocks[i + 1].start : text.length;
      final passiveSection = text.substring(start, end);

      final pValues = _extractPassiveStatValues(
        passiveKey,
        passiveSection,
        expectedCount: passiveDef.values.length,
      );
      final pRarities = _convertValuesToRarities(
        wearMult: wearMult,
        label: passiveName,
        ranges: passiveDef.values,
        values: pValues,
        allowExtraValues: true,
      );

      passiveBlueprints.add('${passiveDef.alias} ${pRarities.join(',')}');
    }

    final parts = <String>[
      animal,
      if (wear != 'WORN') wear.toLowerCase(),
      weaponDef.alias,
      if (wRarities.isNotEmpty) wRarities.join(','),
      ...passiveBlueprints,
    ];

    return parts.where((p) => p.trim().isNotEmpty).join(' ').trim();
  }

  static List<double> _extractBoldNumbers(String text) {
    // Handles:
    //   **74.6%**
    //   **+41%**
    //   +**41%**
    //   -**31.2%**
    // We use absolute numeric values because Ben Silvester's ranges are positive even
    // when Discord wording says "steal -31.2%" or "take -5.7% less".
    return RegExp(r'[+-]?\*\*\s*[+-]?(\d+(?:\.\d*)?)%?\s*\*\*')
        .allMatches(text)
        .map((m) => double.parse(m.group(1)!))
        .toList();
  }

  static List<double> _extractPassiveStatValues(
    String passiveKey,
    String passiveSection, {
    required int expectedCount,
  }) {
    final boldValues = _extractBoldNumbers(passiveSection);
    var values = _normalizePassiveValues(
      passiveKey,
      boldValues,
      expectedCount: expectedCount,
    );

    if (values.length >= expectedCount) return values;

    // Some copied Discord messages can lose markdown around passive values.
    // If bold parsing misses a value, fall back to percentage values only so
    // emoji IDs / stack counts do not pollute the blueprint.
    final percentValues = _extractPercentNumbers(passiveSection);
    if (percentValues.length >= expectedCount) {
      values = _normalizePassiveValues(
        passiveKey,
        percentValues,
        expectedCount: expectedCount,
      );
    }

    return values;
  }

  static List<double> _extractPercentNumbers(String text) {
    return RegExp(r'[+-]?(\d+(?:\.\d*)?)\s*%')
        .allMatches(text)
        .map((m) => double.parse(m.group(1)!))
        .toList();
  }

  static List<double> _normalizePassiveValues(
    String passiveKey,
    List<double> values, {
    required int expectedCount,
  }) {
    if (passiveKey == _nameKey('Living Hive') && values.length == 1) {
      final v = values.first;
      return [v, 10.0 - v];
    }

    // Some passive descriptions include effect/status blocks after the passive
    // title. When those blocks contain extra bold numbers, keep the first
    // official stat values instead of forcing the whole parser to fall back.
    if (values.length > expectedCount) {
      return values.take(expectedCount).toList();
    }

    return values;
  }

  static List<int> _convertValuesToRarities({
    required double wearMult,
    required String label,
    required List<List<double>> ranges,
    required List<double> values,
    bool allowExtraValues = false,
  }) {
    if (values.length != ranges.length) {
      if (allowExtraValues && values.length > ranges.length) {
        values = values.take(ranges.length).toList();
      } else {
        throw Exception('$label stat count mismatch. Expected ${ranges.length}, got ${values.length}: $values');
      }
    }

    final rarities = <int>[];
    for (var i = 0; i < values.length; i++) {
      final low = ranges[i][0];
      final high = ranges[i][1];
      final denom = high - low;
      if (denom == 0) throw Exception('$label has invalid stat range [$low, $high].');
      final rarity = (100 * ((values[i] - low) / denom - wearMult + 1)).round();
      rarities.add(rarity);
    }
    return rarities;
  }

  static String _normalizeDiscordText(String text) {
    var out = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    for (final marker in [
      '## Lvl',
      '### ',
      '**Quality:**',
      '**Wear:**',
      '**Type:**',
      '**Weapon Cost:**',
    ]) {
      out = out.replaceAll(marker, '\n$marker');
    }
    out = out.replaceAll('**__', '\n**__');
    return out.trim();
  }

  static String _animalTokenFromTitle(String raw) {
    final words = _stripLeadingModifiers(raw);
    final token = words
        .join(' ')
        .toLowerCase()
        .replaceAll(RegExp(r'<:[^>]+>'), ' ')
        .replaceAll(RegExp(r'[^a-z0-9_\-\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    // Preserve unknown/event animals. Neon accepts compact custom names, so if
    // the animal is not in kAnimals we still use what Discord displayed after
    // the rarity word instead of forcing a fallback.
    return token.replaceAll(RegExp(r'\s+'), '');
  }

  static List<String> _stripLeadingModifiers(String raw) {
    final words = raw.trim().split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty).toList();
    while (words.isNotEmpty && _modifierWords.contains(_wordKey(words.first))) {
      words.removeAt(0);
    }
    return words;
  }

  static String _nameKey(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[’`´]'), "'")
        .replaceAll(RegExp(r'[-_]'), ' ')
        .replaceAll(RegExp(r"[^a-z0-9\s']"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _wordKey(String raw) {
    return raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '').trim();
  }

  static String _cleanError(Object e) => e.toString().replaceFirst('Exception: ', '').trim();

  // ── Fallback simple parser ───────────────────────────────────

  static (String, List<String>) _parseTextModeFallback(
    List<String> allBlocks,
    List<String> hps,
    List<String> warnings,
  ) {
    double totalQe = 0;
    final parts = <String>[];

    for (final block in allBlocks) {
      final (part, quality, warns) = _parseSimpleBlock(block);
      parts.add(part);
      totalQe += quality;
      warnings.addAll(warns);
    }

    final qe = (totalQe / 3).round();
    return ('neon b myself vs ${parts.join(', ')} -hp ${hps.join(' ')} -m -qe$qe', warnings);
  }

  static List<String> _splitBlocks(String text) {
    final matches = RegExp(r'##\s*Lvl\s*\d+', caseSensitive: false).allMatches(text).toList();
    if (matches.isEmpty) return [];
    return [
      for (int i = 0; i < matches.length; i++)
        text.substring(matches[i].start, i + 1 < matches.length ? matches[i + 1].start : text.length).trim(),
    ];
  }

  static (String, double, List<String>) _parseSimpleBlock(String block) {
    final compact = block.replaceAll(RegExp(r'\s+'), ' ');
    final warnings = <String>[];

    final hdr = RegExp(
      r'##\s*Lvl\s*(\d+)\s+\w+\s+(.+?)(?=<:|###|-#|\*\*|$)',
      caseSensitive: false,
    ).firstMatch(compact);
    if (hdr == null) throw Exception('Could not find boss level/name.');

    final level = hdr.group(1)!;
    final (animal, animalWarn) = _resolveAnimal(hdr.group(2)!);
    if (animalWarn != null) warnings.add(animalWarn);

    final wm = RegExp(
      r'###\s+(?!__Description__)(.+?)(?=\*\*Quality|\*\*Wear|\*\*Type|\*\*Kills|###\s+__Description__|$)',
      caseSensitive: false,
    ).firstMatch(compact);
    if (wm == null) throw Exception('Could not find weapon for $level $animal.');

    final (weapon, weaponWarn) = _resolveWeapon(wm.group(1)!);
    if (weaponWarn != null) warnings.add(weaponWarn);

    final qm = RegExp(r'\*\*Quality:\*\*.*?([\d.]+)%', caseSensitive: false).firstMatch(compact);
    final quality = qm != null ? double.tryParse(qm.group(1)!) ?? 55.0 : 55.0;

    final passives = RegExp(r'\*\*__([^_]+)__\*\*')
        .allMatches(compact)
        .map((m) => kPassiveMap[_normalizeLookupKey(m.group(1)!)] ?? '')
        .where((p) => p.isNotEmpty)
        .toList();

    final passivePart = passives.isEmpty ? '' : ' ${passives.join(' ')}';
    return ('$level $animal $weapon$passivePart', quality, warnings);
  }

  static String _normalizeLookupKey(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'<:[^>]+>'), ' ')
        .replaceAll(RegExp(r"[’'`]"), ' ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static (String, String?) _resolveAnimal(String raw) {
    final cleaned = _normalizeLookupKey(raw);
    final words = cleaned.split(' ').where((w) => w.isNotEmpty && !_kRarities.contains(w)).toList();
    if (words.isEmpty) return (cleaned.replaceAll(' ', ''), 'Unknown animal: "${raw.trim()}".');

    final fullToken = words.join('');
    if (kAnimals.contains(fullToken)) return (fullToken, null);

    final lastToken = words.last;
    if (kAnimals.contains(lastToken)) return (lastToken, null);

    return (fullToken, 'Unknown animal: "${raw.trim()}" → "$fullToken"');
  }

  static (String, String?) _resolveWeapon(String raw) {
    var cleaned = _normalizeLookupKey(raw);
    for (final pat in [r'\bquality\b.*', r'\bwear\b.*', r'\btype\b.*', r'\bkills\b.*']) {
      cleaned = cleaned.replaceAll(RegExp(pat), '').trim();
    }

    final words = cleaned.split(' ').where((w) => !_kRarities.contains(w) && !_kQuality.contains(w)).toList();
    cleaned = words.join(' ').trim();

    if (kWeaponMap.containsKey(cleaned)) return (kWeaponMap[cleaned]!, null);
    final fallback = cleaned.replaceAll(' ', '');
    return (fallback, 'Unknown weapon: "${raw.trim()}" → "$fallback"');
  }

  static String _normalizeHp(String v) {
    v = v.trim().toLowerCase().replaceAll(',', '');
    if (v.isEmpty) return '80000';
    if (v.endsWith('k')) {
      final n = double.tryParse(v.substring(0, v.length - 1));
      return n != null ? (n * 1000).toInt().toString() : '80000';
    }
    if (v.endsWith('m')) {
      final n = double.tryParse(v.substring(0, v.length - 1));
      return n != null ? (n * 1000000).toInt().toString() : '80000';
    }
    return int.tryParse(v)?.toString() ?? '80000';
  }

  // ── Lookup maps for simple fallback ──────────────────────────

  static const Map<String, String> kWeaponMap = {
    'great sword': 'sword', 'greatsword': 'sword', 'sword': 'sword',
    'healing staff': 'hstaff', 'heal staff': 'hstaff', 'hstaff': 'hstaff',
    'bow': 'bow',
    'rune of the forgotten': 'rune', 'forgotten rune': 'rune', 'rune': 'rune',
    'defender s aegis': 'shield', 'defenders aegis': 'shield', 'aegis': 'shield', 'shield': 'shield',
    'orb of potency': 'orb', 'potency orb': 'orb', 'orb': 'orb',
    'vampiric staff': 'vstaff', 'vamp staff': 'vstaff', 'vstaff': 'vstaff',
    'poison dagger': 'pd', 'dagger': 'pd', 'pd': 'pd',
    'wand of absorption': 'wand', 'absorption wand': 'wand', 'wand': 'wand',
    'flame staff': 'fstaff', 'fire staff': 'fstaff', 'fstaff': 'fstaff',
    'energy staff': 'estaff', 'estaff': 'estaff',
    'spirit staff': 'sstaff', 'sstaff': 'sstaff',
    'arcane scepter': 'ascept', 'scepter': 'ascept', 'ascept': 'ascept',
    'resurrection staff': 'rstaff', 'res staff': 'rstaff', 'rstaff': 'rstaff',
    'glacial axe': 'axe', 'axe': 'axe',
    'vanguard s banner': 'vban', 'vanguards banner': 'vban', 'banner': 'vban', 'vban': 'vban',
    'culling scythe': 'sythe', 'scythe': 'sythe', 'sythe': 'sythe',
    'rune of celebration': 'crune', 'celebration rune': 'crune', 'crune': 'crune',
    'staff of purity': 'pstaff', 'purity staff': 'pstaff', 'pstaff': 'pstaff',
    'leeching scythe': 'lsy', 'leech scythe': 'lsy', 'lsy': 'lsy',
    'foul fish': 'ffish', 'fishing rod': 'ffish', 'fish': 'ffish', 'ffish': 'ffish',
    'rune of luck': 'lrune', 'luck rune': 'lrune', 'lrune': 'lrune',
    'staff of corruption': 'cstaff', 'corruption staff': 'cstaff', 'cstaff': 'cstaff',
    'soul tithe': 'soul', 'soul': 'soul',
    'briar heart staff': 'bhstaff', 'briar-heart staff': 'bhstaff', 'briarheart staff': 'bhstaff', 'bhstaff': 'bhstaff',
    'arbiter s edge': 'aedge', 'arbiters edge': 'aedge', 'arbiter edge': 'aedge', 'edge': 'aedge', 'aedge': 'aedge',
    'wounding crossbow': 'xbow', 'crossbow': 'xbow', 'xbow': 'xbow', 'wbow': 'xbow',
    'bleeding gaze': 'bgaz', 'gaze': 'bgaz', 'bgaz': 'bgaz',
    'conduit claw': 'cclaw', 'claw': 'cclaw', 'cclaw': 'cclaw',
  };

  static const Map<String, String> kPassiveMap = {
    'strength': 'str', 'str': 'str',
    'magic': 'mag', 'mag': 'mag',
    'health point': 'hp', 'health': 'hp', 'hp': 'hp',
    'weapon point': 'wp', 'wp': 'wp',
    'physical resistance': 'pr', 'pr': 'pr',
    'magical resistance': 'mr', 'magic resistance': 'mr', 'mr': 'mr',
    'lifesteal': 'ls', 'ls': 'ls',
    'thorns': 'th', 'th': 'th',
    'mana tap': 'mtap', 'mtap': 'mtap',
    'absolve': 'absv', 'absv': 'absv',
    'safeguard': 'sg', 'sg': 'sg',
    'critical': 'crit', 'crit': 'crit',
    'discharge': 'dc', 'dc': 'dc',
    'kamikaze': 'kk', 'kk': 'kk',
    'regeneration': 'hgen', 'regen': 'hgen', 'hgen': 'hgen',
    'energize': 'wgen', 'wgen': 'wgen',
    'sprout': 'sprout', 'sprt': 'sprout',
    'enrage': 'enrage', 'enra': 'enrage',
    'sacrifice': 'sac', 'sac': 'sac',
    'snail': 'snail',
    'knowledge': 'kno', 'kno': 'kno', 'n': 'kno',
    'giant slayer': 'gslay', 'gslay': 'gslay', 'slay': 'gslay',
    'adaptation': 'adapt', 'adapt': 'adapt',
    'resonance': 'res', 'res': 'res', 'reso': 'res',
    'living hive': 'swarm', 'swarm': 'swarm',
    'lone wolf': 'lwolf', 'lwolf': 'lwolf',
    'double strike': 'ds', 'ds': 'ds',
    'frost armor': 'fr', 'fr': 'fr',
  };

  static const Set<String> _kRarities = {
    'common', 'uncommon', 'rare', 'epic', 'mythical', 'legendary',
    'fabled', 'hidden', 'special', 'patreon', 'gem', 'bot', 'distorted',
  };

  static const Set<String> _kQuality = {
    'pristine', 'fine', 'decent', 'worn', 'unknown', 'empowered', 'unempowered',
    'used', 'new', 'old', 'broken', 'damaged', 'poor', 'good', 'excellent',
    'perfect', 'weak', 'strong', 'powerful', 'average', 'great', 'superb',
  };

  static const Set<String> _modifierWords = {
    'worn', 'decent', 'fine', 'pristine', 'common', 'uncommon', 'rare', 'epic',
    'legendary', 'mythic', 'mythical', 'empowered', 'shiny', 'boss',
  };

  static const Map<String, double> _wears = {
    'WORN': 1.0,
    'DECENT': 1.01,
    'FINE': 1.03,
    'PRISTINE': 1.05,
  };

  static final Map<String, _BlueprintDef> _weapons = {
    _nameKey('Great Sword'): const _BlueprintDef([[35, 55], [200, 100]], 'sword'),
    _nameKey('Healing Staff'): const _BlueprintDef([[110, 160], [225, 150]], 'hstaff'),
    _nameKey('Bow'): const _BlueprintDef([[110, 160], [220, 120]], 'bow'),
    _nameKey('Rune of the Forgotten'): const _BlueprintDef([[5, 15]], 'rune'),
    _nameKey("Defender's Aegis"): const _BlueprintDef([[30, 50], [250, 150]], 'shield'),
    _nameKey('Orb of Potency'): const _BlueprintDef([], 'orb'),
    _nameKey('Vampiric Staff'): const _BlueprintDef([[25, 45], [190, 90]], 'vstaff'),
    _nameKey('Poison Dagger'): const _BlueprintDef([[70, 100], [30, 50], [200, 100]], 'pd'),
    _nameKey('Wand of Absorption'): const _BlueprintDef([[80, 115], [20, 40], [250, 150]], 'wand'),
    _nameKey('Flame Staff'): const _BlueprintDef([[75, 95], [20, 40], [70, 100], [200, 100]], 'fstaff'),
    _nameKey('Energy Staff'): const _BlueprintDef([[35, 65], [200, 100]], 'estaff'),
    _nameKey('Spirit Staff'): const _BlueprintDef([[30, 50], [20, 30], [250, 150]], 'sstaff'),
    _nameKey('Arcane Scepter'): const _BlueprintDef([[65, 95], [200, 125]], 'ascept'),
    _nameKey('Resurrection Staff'): const _BlueprintDef([[60, 90], [400, 300]], 'rstaff'),
    _nameKey('Glacial Axe'): const _BlueprintDef([[40, 60], [260, 160]], 'axe'),
    _nameKey("Vanguard's Banner"): const _BlueprintDef([[15, 25], [25, 35], [40, 50], [290, 235]], 'vban'),
    _nameKey('Culling Scythe'): const _BlueprintDef([[70, 100], [45, 75], [200, 100]], 'sythe'),
    _nameKey('Rune of Celebration'): const _BlueprintDef([[20, 45], [15, 35], [200, 100]], 'crune'),
    _nameKey('Staff of Purity'): const _BlueprintDef([[50, 100], [15, 25], [250, 150]], 'pstaff'),
    _nameKey('Leeching Scythe'): const _BlueprintDef([[50, 80], [40, 60], [30, 60], [30, 60], [230, 130]], 'lsy'),
    _nameKey('Foul Fish'): const _BlueprintDef([[50, 80], [20, 50], [280, 180]], 'ffish'),
    _nameKey('Rune of Luck'): const _BlueprintDef([[1, 40], [1, 40], [1, 40], [1, 40], [1, 40], [200, 100]], 'lrune'),
    _nameKey('Staff of Corruption'): const _BlueprintDef([[70, 50], [80, 120], [250, 150]], 'cstaff'),
    _nameKey('Soul Tithe'): const _BlueprintDef([[10, 25], [0.35, 0.45], [100, 50]], 'soul'),
    _nameKey('Briar-Heart Staff'): const _BlueprintDef([[25, 50], [20, 30], [20, 30], [240, 140]], 'bhstaff'),
    _nameKey("Arbiter's Edge"): const _BlueprintDef([[10, 20], [20, 30], [225, 125]], 'aedge'),
    _nameKey('Wounding Crossbow'): const _BlueprintDef([[220, 300], [10, 25], [480, 280]], 'xbow'),
    _nameKey('Bleeding Gaze'): const _BlueprintDef([[20, 10], [30, 50], [20, 40], [150, 200]], 'bgaz'),
    _nameKey('Conduit Claw'): const _BlueprintDef([[20, 50], [120, 170], [200, 100]], 'cclaw'),
  };

  static final Map<String, _BlueprintDef> _passives = {
    _nameKey('Strength'): const _BlueprintDef([[5, 20]], 'str'),
    _nameKey('Magic'): const _BlueprintDef([[5, 20]], 'mag'),
    _nameKey('Health Point'): const _BlueprintDef([[5, 20]], 'hp'),
    _nameKey('Weapon Point'): const _BlueprintDef([[10, 30]], 'wp'),
    _nameKey('Physical Resistance'): const _BlueprintDef([[15, 35]], 'pr'),
    _nameKey('Magical Resistance'): const _BlueprintDef([[15, 35]], 'mr'),
    _nameKey('Magic Resistance'): const _BlueprintDef([[15, 35]], 'mr'),
    _nameKey('Lifesteal'): const _BlueprintDef([[15, 35]], 'ls'),
    _nameKey('Thorns'): const _BlueprintDef([[15, 35]], 'th'),
    _nameKey('Mana Tap'): const _BlueprintDef([[15, 30]], 'mtap'),
    _nameKey('Absolve'): const _BlueprintDef([[60, 80]], 'absv'),
    _nameKey('Safeguard'): const _BlueprintDef([[20, 40]], 'sg'),
    _nameKey('Critical'): const _BlueprintDef([[10, 30], [25, 50]], 'crit'),
    _nameKey('Discharge'): const _BlueprintDef([[110, 150]], 'dc'),
    _nameKey('Kamikaze'): const _BlueprintDef([[50, 75]], 'kk'),
    _nameKey('Regeneration'): const _BlueprintDef([[5, 10]], 'hgen'),
    _nameKey('Energize'): const _BlueprintDef([[20, 40]], 'wgen'),
    _nameKey('Sprout'): const _BlueprintDef([[20, 40]], 'sprout'),
    _nameKey('Enrage'): const _BlueprintDef([[2, 5]], 'enrage'),
    _nameKey('Snail'): const _BlueprintDef([[5, 15]], 'snail'),
    _nameKey('Sacrifice'): const _BlueprintDef([[25, 50], [15, 35]], 'sac'),
    _nameKey('Knowledge'): const _BlueprintDef([[5, 15]], 'kno'),
    _nameKey('Giant Slayer'): const _BlueprintDef([[10, 25]], 'gslay'),
    _nameKey('Adaptation'): const _BlueprintDef([[5, 10], [5, 10]], 'adapt'),
    _nameKey('Resonance'): const _BlueprintDef([[5, 10], [5, 10]], 'res'),
    _nameKey('Living Hive'): const _BlueprintDef([[8, 2], [2, 8]], 'swarm'),
    _nameKey('Lone Wolf'): const _BlueprintDef([[10, 30], [10, 30]], 'lwolf'),
    _nameKey('Double Strike'): const _BlueprintDef([[10, 25], [15, 30], [35, 20]], 'ds'),
    _nameKey('Frost Armor'): const _BlueprintDef([[10, 20]], 'fr'),
    _nameKey('Knowledge Passive'): const _BlueprintDef([[5, 15]], 'kno'),
    _nameKey('Giant Slayer Passive'): const _BlueprintDef([[10, 25]], 'gslay'),
    _nameKey('Magic Resistance'): const _BlueprintDef([[15, 35]], 'mr'),
  };
}

class _BlueprintDef {
  final List<List<double>> values;
  final String alias;

  const _BlueprintDef(this.values, this.alias);
}
