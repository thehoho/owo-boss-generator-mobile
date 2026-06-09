// lib/screens/text_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/command_service.dart';
import '../theme.dart';

class TextScreen extends StatefulWidget {
  const TextScreen({super.key});
  @override State<TextScreen> createState() => _TextScreenState();
}

class _TextScreenState extends State<TextScreen> {
  final _boss1 = TextEditingController();
  final _boss2 = TextEditingController();
  final _boss3 = TextEditingController();
  final _hp1 = TextEditingController();
  final _hp2 = TextEditingController();
  final _hp3 = TextEditingController();

  String _command = '';
  List<String> _warnings = [];
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_boss1, _boss2, _boss3, _hp1, _hp2, _hp3]) {
      c.dispose();
    }
    super.dispose();
  }

  void _markEdited() {
    if (_command.isEmpty && _warnings.isEmpty) return;
    setState(() {
      _command = '';
      _warnings = [];
    });
  }

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _warnings = [];
    });

    try {
      final (cmd, warns) = CommandService.parseTextMode(
        _boss1.text,
        _boss2.text,
        _boss3.text,
        _hp1.text,
        _hp2.text,
        _hp3.text,
      );

      setState(() {
        _command = cmd;
        _warnings = warns;
        _loading = false;
      });

      await Clipboard.setData(ClipboardData(text: cmd));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(children: [
            Icon(Icons.check_circle, color: AppTheme.green, size: 18),
            SizedBox(width: 8),
            Text('Command copied!'),
          ]),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      setState(() => _loading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString(), style: const TextStyle(color: AppTheme.danger)),
        ),
      );
    }
  }

  void _clearAll() {
    for (final c in [_boss1, _boss2, _boss3, _hp1, _hp2, _hp3]) {
      c.clear();
    }
    setState(() {
      _command = '';
      _warnings = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.panel,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '① Run wboss i in Discord\n'
                  '② Copy each boss message → tap Paste on the matching box\n'
                  '③ Enter HP values, or leave blank for 80000\n'
                  '④ Tap Generate & Copy',
                  style: TextStyle(color: AppTheme.textMut, fontSize: 12, height: 1.7),
                ),
                SizedBox(height: 8),
                Text(
                  'Exact blueprint parser credit: Pencilvester.',
                  style: TextStyle(color: AppTheme.textMut, fontSize: 11),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          for (int i = 0; i < 3; i++) ...[
            _BossBox(
              label: 'Boss ${i + 1}',
              controller: [_boss1, _boss2, _boss3][i],
              hpController: [_hp1, _hp2, _hp3][i],
              onEdited: _markEdited,
            ),
            const SizedBox(height: 10),
          ],

          const SizedBox(height: 6),

          Row(children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _generate,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.bolt, size: 18),
                label: Text(_loading ? 'Generating…' : 'Generate & Copy'),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: _clearAll,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.panel2,
                foregroundColor: AppTheme.textMut,
              ),
              child: const Text('Clear All'),
            ),
          ]),

          if (_warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.warning_amber, color: Colors.orange, size: 16),
                    SizedBox(width: 6),
                    Text(
                      'Warnings',
                      style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  for (final w in _warnings)
                    Text('• $w', style: const TextStyle(color: Colors.orange, fontSize: 12)),
                ],
              ),
            ),
          ],

          if (_command.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.panel,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(
                      child: Text(
                        'Generated Command',
                        style: TextStyle(color: AppTheme.textMut, fontSize: 11),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Clipboard.setData(ClipboardData(text: _command)),
                      child: const Icon(Icons.copy, size: 16, color: AppTheme.textMut),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  SelectableText(
                    _command,
                    style: const TextStyle(
                      color: AppTheme.acc2,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _BossBox extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextEditingController hpController;
  final VoidCallback onEdited;

  const _BossBox({
    required this.label,
    required this.controller,
    required this.hpController,
    required this.onEdited,
  });

  Future<void> _pasteFromClipboard(BuildContext context) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty.')),
      );
      return;
    }

    controller.text = text;
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
    onEdited();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label pasted.')),
    );
  }

  void _clearBox() {
    controller.clear();
    hpController.clear();
    onEdited();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AppTheme.textPri,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                _MiniButton(
                  icon: Icons.content_paste,
                  label: 'Paste',
                  onTap: () => _pasteFromClipboard(context),
                ),
                const SizedBox(width: 6),
                _MiniButton(
                  icon: Icons.clear,
                  label: 'Clear',
                  onTap: _clearBox,
                  danger: true,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
            child: TextField(
              controller: controller,
              maxLines: 5,
              minLines: 3,
              style: const TextStyle(color: AppTheme.textPri, fontSize: 12, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                hintText: 'Paste boss message here…',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (_) => onEdited(),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(children: [
              const Text('HP: ', style: TextStyle(color: AppTheme.textMut, fontSize: 12)),
              SizedBox(
                width: 130,
                child: TextField(
                  controller: hpController,
                  style: const TextStyle(color: AppTheme.textPri, fontSize: 12),
                  keyboardType: TextInputType.text,
                  decoration: const InputDecoration(
                    hintText: '80k or 80000',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  onChanged: (_) => onEdited(),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _MiniButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppTheme.danger : AppTheme.acc2;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
