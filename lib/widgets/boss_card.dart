// lib/widgets/boss_card.dart
import 'package:flutter/material.dart';
import '../models/boss.dart';
import '../theme.dart';
import 'icon_picker.dart';

class BossCard extends StatelessWidget {
  final int index;
  final Boss boss;
  final ValueChanged<Boss> onChanged;

  const BossCard({
    super.key,
    required this.index,
    required this.boss,
    required this.onChanged,
  });

  void _update(Boss updated) => onChanged(updated);

  @override
  Widget build(BuildContext context) {
    final slots = passiveSlots(boss.weapon);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.accent.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'Boss ${index + 1}',
                    style: const TextStyle(
                      color: AppTheme.accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (boss.isDead) ...[
                  const SizedBox(width: 8),
                  const _Tag('💀 Dead', AppTheme.danger),
                ],
                if (boss.rarity != null) ...[
                  const SizedBox(width: 8),
                  _Tag(boss.rarity!, _rarityColor(boss.rarity!)),
                ],
                const Spacer(),
                // QE badge
                _QeChip(
                  qe: boss.qe,
                  onChanged: (v) => _update(boss.copyWith(qe: v)),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Level + HP row
            Row(
              children: [
                Expanded(
                  child: _LabeledField(
                    label: 'Level',
                    child: TextFormField(
                      key: ValueKey('boss-$index-level-${boss.level ?? ''}'),
                      initialValue: boss.level?.toString() ?? '',
                      style: const TextStyle(color: AppTheme.textPri, fontSize: 14),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: '—',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      onChanged: (v) => _update(boss.copyWith(level: int.tryParse(v))),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: _LabeledField(
                    label: 'HP',
                    child: TextFormField(
                      key: ValueKey('boss-$index-hp-${boss.hp}'),
                      initialValue: boss.hp.toString(),
                      style: TextStyle(
                        color: boss.isDead ? AppTheme.danger : AppTheme.textPri,
                        fontSize: 14,
                        fontFamily: 'monospace',
                      ),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: '0',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      onChanged: (v) => _update(boss.copyWith(hp: int.tryParse(v) ?? 0)),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Animal
            _LabeledField(
              label: 'Animal',
              child: _SearchDropdown(
                value:     boss.animal,
                options:   kAnimals,
                hint:      'Select animal…',
                onChanged: (v) => _update(boss.copyWith(animal: v)),
              ),
            ),

            const SizedBox(height: 10),

            // Weapon
            _LabeledField(
              label: 'Weapon',
              child: IconPicker(
                value:       boss.weapon,
                options:     kWeaponShortcuts,
                fileAliases: kWeaponFileAlias,
                assetFolder: 'weapons',
                hint:        'Select weapon…',
                onChanged:   (v) => _update(boss.copyWith(weapon: v)),
              ),
            ),

            const SizedBox(height: 10),

            // Passives
            _LabeledField(
              label: 'Passives',
              child: slots == 0
                  ? const Text(
                      'No passive slots for this weapon',
                      style: TextStyle(color: AppTheme.textMut, fontSize: 12),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final available = constraints.maxWidth.isFinite && constraints.maxWidth > 0
                            ? constraints.maxWidth
                            : MediaQuery.sizeOf(context).width - 64;

                        final safeAvailable = available <= 0 ? 120.0 : available;
                        final gap = 6.0;
                        final rawWidth = slots == 1
                            ? safeAvailable
                            : (safeAvailable - (gap * (slots - 1))) / slots;
                        final itemWidth = rawWidth <= 0 ? safeAvailable : rawWidth;

                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (int i = 0; i < slots; i++)
                              SizedBox(
                                width: itemWidth,
                                child: IconPicker(
                                  value: i < boss.passives.length ? boss.passives[i] : null,
                                  options:     kPassiveShortcuts,
                                  fileAliases: kPassiveFileAlias,
                                  assetFolder: 'passives',
                                  hint:        'P${i + 1}',
                                  compact:     true,
                                  onChanged:   (v) {
                                    final p = List<String>.from(boss.passives);
                                    while (p.length <= i) p.add('');
                                    p[i] = v ?? '';
                                    _update(boss.copyWith(passives: p));
                                  },
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Color _rarityColor(String rarity) {
    return switch (rarity.toLowerCase()) {
      'fabled'    => AppTheme.gold,
      'legendary' => const Color(0xFFFFD700),
      'mythical'  => const Color(0xFFB44FEF),
      'epic'      => AppTheme.accent,
      'rare'      => AppTheme.acc2,
      'uncommon'  => AppTheme.green,
      _           => AppTheme.textMut,
    };
  }
}

// ─── QE chip ─────────────────────────────────────────────────

class _QeChip extends StatelessWidget {
  final int qe;
  final ValueChanged<int> onChanged;
  const _QeChip({required this.qe, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _edit(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppTheme.panel2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_graph, size: 13, color: AppTheme.gold),
            const SizedBox(width: 4),
            Text(
              'QE $qe%',
              style: const TextStyle(
                color: AppTheme.gold,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _edit(BuildContext context) {
    final ctrl = TextEditingController(text: qe.toString());
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.panel,
        title: const Text('Edit QE', style: TextStyle(color: AppTheme.textPri)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: AppTheme.textPri),
          decoration: const InputDecoration(
            hintText: '55', suffixText: '%',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMut)),
          ),
          ElevatedButton(
            onPressed: () {
              final v = int.tryParse(ctrl.text);
              if (v != null) onChanged(v.clamp(0, 100));
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ─── Reusable helpers ─────────────────────────────────────────

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  const _Tag(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
  );
}

class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const _LabeledField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: AppTheme.textMut, fontSize: 11)),
      const SizedBox(height: 4),
      child,
    ],
  );
}

class _SearchDropdown extends StatefulWidget {
  final String? value;
  final List<String> options;
  final String hint;
  final ValueChanged<String?> onChanged;
  const _SearchDropdown({
    required this.value,
    required this.options,
    required this.hint,
    required this.onChanged,
  });
  @override State<_SearchDropdown> createState() => _SearchDropdownState();
}

class _SearchDropdownState extends State<_SearchDropdown> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _showSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.panel2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.value ?? widget.hint,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.value != null ? AppTheme.textPri : AppTheme.textMut,
                  fontSize: 14,
                ),
              ),
            ),
            const Icon(Icons.expand_more, size: 18, color: AppTheme.textMut),
          ],
        ),
      ),
    );
  }

  void _showSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        String filter = '';
        return StatefulBuilder(builder: (ctx, setState) {
          final shown = filter.isEmpty
              ? widget.options
              : widget.options.where((o) => o.toLowerCase().contains(filter)).toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.5,
            maxChildSize: 0.85,
            expand: false,
            builder: (_, scroll) => Column(
              children: [
                Container(
                  width: 36, height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search animal…',
                      prefixIcon: Icon(Icons.search, size: 18, color: AppTheme.textMut),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => filter = v.toLowerCase()),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    controller: scroll,
                    itemCount: shown.length,
                    itemBuilder: (_, i) => ListTile(
                      title: Text(shown[i],
                          style: const TextStyle(color: AppTheme.textPri, fontSize: 14)),
                      selected: shown[i] == widget.value,
                      selectedTileColor: AppTheme.accent.withValues(alpha: 0.1),
                      onTap: () {
                        widget.onChanged(shown[i]);
                        Navigator.pop(context);
                      },
                      dense: true,
                    ),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}
