// lib/models/boss.dart

/// Represents one detected boss card.
class Boss {
  int? level;
  String? rarity;
  String? animal;
  String? weapon;
  List<String> passives;
  int hp;
  int qe;
  bool isDead;

  Boss({
    this.level,
    this.rarity,
    this.animal,
    this.weapon,
    List<String>? passives,
    this.hp = 0,
    this.qe = 55,
    this.isDead = false,
  }) : passives = passives ?? [];

  /// Build the boss portion of the neon command: "41 sheep bhstaff dc pr".
  String toCommandPart() {
    final parts = <String>[];

    if (level != null) {
      parts.add(level.toString());
    }

    final animalToken = animal?.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
    if (animalToken != null && animalToken.isNotEmpty) {
      parts.add(animalToken);
    }

    final weaponToken = weapon?.trim().toLowerCase();
    if (weaponToken != null && weaponToken.isNotEmpty) {
      parts.add(weaponToken);
    }

    for (final p in passives) {
      final passiveToken = p.trim().toLowerCase();
      if (passiveToken.isNotEmpty) parts.add(passiveToken);
    }

    return parts.join(' ');
  }

  Boss copyWith({
    int? level,
    String? rarity,
    String? animal,
    String? weapon,
    List<String>? passives,
    int? hp,
    int? qe,
    bool? isDead,
  }) {
    return Boss(
      level:    level    ?? this.level,
      rarity:   rarity   ?? this.rarity,
      animal:   animal   ?? this.animal,
      weapon:   weapon   ?? this.weapon,
      passives: passives ?? List.from(this.passives),
      hp:       hp       ?? this.hp,
      qe:       qe       ?? this.qe,
      isDead:   isDead   ?? this.isDead,
    );
  }
}

/// Tier → QE midpoint for auto-fill.
const Map<String, int> kFrameQeMid = {
  'Common':    10,
  'Uncommon':  30,
  'Rare':      50,
  'Epic':      70,
  'Mythical':  87,
  'Legendary': 97,
  'Fabled':   100,
};

const Map<String, String> kFrameRange = {
  'Common':    '0–20%',
  'Uncommon':  '21–40%',
  'Rare':      '41–60%',
  'Epic':      '61–80%',
  'Mythical':  '81–94%',
  'Legendary': '95–99%',
  'Fabled':    '100%',
};

/// Weapons with NO passive slots (Rune of the Forgotten only).
const Set<String> kNoPassiveWeapons = {'rune'};

/// Weapons with 2 passive slots (Orb of Potency).
const Set<String> kDoublePassiveWeapons = {'orb'};

/// Returns how many passive slots this weapon has.
/// Edge cases:
/// - rune = 1 passive slot
/// - orb = 3 passive slots
/// - everything else = 2 passive slots
int passiveSlots(String? weapon) {
  final token = weapon?.trim().toLowerCase();
  if (token == 'orb') return 3;
  if (token == 'rune') return 1;
  return 2;
}

/// All known weapon shortcuts (matches asset filenames).
/// All 29 weapon shortcuts, sorted alphabetically.
const List<String> kWeaponShortcuts = [
  'aedge','ascept','axe','bgaz','bhstaff','bow','cclaw','crune','cstaff',
  'estaff','ffish','fstaff','hstaff','lrune','lsy','orb','pd','pstaff',
  'rstaff','rune','shield','soul','sstaff','sword','sythe','vban','vstaff',
  'wand','xbow',
];

/// Weapon filename aliases: shortcut → actual file stem in assets/weapons/.
const Map<String, String> kWeaponFileAlias = {
  // These must match your real asset filenames exactly on Android.
  // User asset names: assets/weapons/B-Gas.webp and assets/weapons/Size.webp
  'bgaz':   'bgaz',
  'cclaw':  'claw',
  'aedge':  'edge',
  'ascept': 'scepter',
  'sythe':  'sythe',
};

/// All known passive shortcuts.
/// All 28 passive shortcuts, sorted alphabetically.
const List<String> kPassiveShortcuts = [
  'absv','adapt','crit','dc','ds','enrage','fr','gslay','hgen','hp',
  'kk','kno','ls','lwolf','mag','mr','mtap','pr','res','sac','sg',
  'snail','sprout','str','swarm','th','wgen','wp',
];

/// Passive filename aliases: shortcut → actual file stem in assets/passives/.
const Map<String, String> kPassiveFileAlias = {
  // User asset name: assets/passives/Sprout.webp
  'sprout': 'sprout',
  'enrage': 'enra',
};

/// All OwO battle animals used by boss cards (common → distorted).
const List<String> kAnimals = [
  'bee','bug','snail','beetle','butterfly',
  'chick','mouse','chicken','rabbit','chipmunk',
  'sheep','pig','cow','dog','cat',
  'crocodile','tiger','penguin','elephant','whale',
  'dragon','unicorn','snowman','ghost','dove',
  'pbird','pdolphin','pogre','pscorpion','ptiger',
  'camel','fish','panda','shrimp','spider',
  'deer','fox','lion','owl','squid',
  'boar','eagle','frog','gorilla','wolf',
  'dinobot','giraffbot','slothbot','hedgebot','lobbot',
  'koala','lizard','monkey','snake','octopus',
  'glitchparrot','glitchotter','glitchraccoon','glitchflamingo','glitchzebra',
];