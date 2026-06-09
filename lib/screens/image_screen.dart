// lib/screens/image_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../models/boss.dart';
import '../services/detection_service.dart';
import '../services/command_service.dart';
import '../theme.dart';
import '../widgets/boss_card.dart';

class ImageScreen extends StatefulWidget {
  const ImageScreen({super.key});
  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen> {
  File? _imageFile;
  List<Boss> _bosses = _defaultBosses();
  String _command = '';
  bool _loading = false;
  String? _errorMsg;

  static List<Boss> _defaultBosses() => [Boss(), Boss(), Boss()];

  @override
  void initState() {
    super.initState();
    // Listen for images shared from other apps (e.g. Discord)
    ReceiveSharingIntent.instance.getMediaStream().listen((files) {
      if (files.isNotEmpty) _loadFile(File(files.first.path));
    });
    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      if (files.isNotEmpty) _loadFile(File(files.first.path));
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) _loadFile(File(picked.path));
  }

  Future<void> _loadFile(File file) async {
    setState(() {
      _imageFile = file;
      _loading = true;
      _errorMsg = null;
    });
    try {
      final bosses = await DetectionService.processImage(file);
      final cmd = CommandService.build(bosses, qeOverride: 55);
      setState(() {
        _bosses = bosses;
        _command = cmd;
        _loading = false;
      });
      _copyToClipboard(cmd);
    } catch (e) {
      setState(() {
        _loading = false;
        _errorMsg = e.toString();
      });
    }
  }

  void _rebuildCommand() {
    final cmd = CommandService.build(_bosses, qeOverride: 55);
    setState(() => _command = cmd);
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(children: [
          Icon(Icons.check_circle, color: AppTheme.green, size: 18),
          SizedBox(width: 8),
          Text('Command copied to clipboard!'),
        ]),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Drop zone ─────────────────────────────────────────
          GestureDetector(
            onTap: _pickImage,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: _imageFile != null ? 140 : 120,
              decoration: BoxDecoration(
                color: AppTheme.panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _loading ? AppTheme.accent : AppTheme.border,
                  width: _loading ? 1.5 : 1,
                ),
              ),
              child: _imageFile != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Stack(fit: StackFit.expand, children: [
                        Container(
                          color: Colors.black,
                          child: Image.file(_imageFile!, fit: BoxFit.contain),
                        ),
                        if (_loading)
                          Container(
                            color: Colors.black54,
                            child: const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(
                                      color: AppTheme.accent),
                                  SizedBox(height: 10),
                                  Text('Scanning…',
                                      style: TextStyle(color: Colors.white)),
                                ],
                              ),
                            ),
                          ),
                      ]),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 36, color: AppTheme.textMut),
                        const SizedBox(height: 8),
                        const Text('Tap to select screenshot',
                            style: TextStyle(
                                color: AppTheme.textMut, fontSize: 14)),
                        const SizedBox(height: 4),
                        const Text(
                            'Best: save/download the boss image, then upload it here',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppTheme.textMut, fontSize: 12)),
                      ],
                    ),
            ),
          ),

          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.panel.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border.withValues(alpha: 0.7)),
            ),
            child: const Text(
              'For the most reliable scan: download/save the boss image first, then tap the box above to upload it. Direct sharing from Discord may not appear on every Android phone.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppTheme.textMut, fontSize: 11, height: 1.45),
            ),
          ),

          if (_errorMsg != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
              ),
              child: Row(children: [
                const Icon(Icons.error_outline,
                    color: AppTheme.danger, size: 18),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(_errorMsg!,
                        style: const TextStyle(
                            color: AppTheme.danger, fontSize: 12))),
              ]),
            ),
          ],

          const SizedBox(height: 16),

          // ── 3 boss cards ──────────────────────────────────────
          for (int i = 0; i < 3; i++)
            BossCard(
              index: i,
              boss: _bosses[i],
              onChanged: (b) {
                _bosses[i] = b;
                _rebuildCommand();
              },
            ),

          const SizedBox(height: 16),

          // ── Generated command ─────────────────────────────────
          if (_command.isNotEmpty) ...[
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
                  const Text('Generated Command',
                      style: TextStyle(color: AppTheme.textMut, fontSize: 12)),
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
            const SizedBox(height: 12),
          ],

          // ── Action buttons ────────────────────────────────────
          Row(children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed:
                    _command.isEmpty ? null : () => _copyToClipboard(_command),
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy Command'),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: _rebuildCommand,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.panel2,
                foregroundColor: AppTheme.textPri,
              ),
              child: const Text('Rebuild'),
            ),
          ]),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
