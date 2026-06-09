// lib/widgets/icon_picker.dart
import 'package:flutter/material.dart';
import '../models/boss.dart';
import '../theme.dart';

/// A tappable chip that shows the current icon + name.
/// Tapping it opens a bottom-sheet picker with all options + search.
class IconPicker extends StatelessWidget {
  final String? value;
  final List<String> options;
  final Map<String, String> fileAliases;  // shortcut → file stem
  final String assetFolder;               // 'weapons' or 'passives'
  final String hint;
  final ValueChanged<String?> onChanged;
  final bool compact;

  const IconPicker({
    super.key,
    required this.value,
    required this.options,
    required this.fileAliases,
    required this.assetFolder,
    required this.onChanged,
    this.hint = 'Select...',
    this.compact = false,
  });

  String _assetPath(String name) {
    final stem = fileAliases[name] ?? name;
    return 'assets/$assetFolder/$stem.webp';
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;

    return GestureDetector(
      onTap: () => _showPicker(context),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 10,
          vertical:   compact ? 4 : 8,
        ),
        decoration: BoxDecoration(
          color:        AppTheme.panel2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasValue ? AppTheme.accent.withValues(alpha: 0.5) : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            if (hasValue) ...[
              _IconImage(path: _assetPath(value!), size: compact ? 18 : 22),
              SizedBox(width: compact ? 4 : 6),
              Expanded(
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPri,
                    fontSize: compact ? 10 : 13,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ] else
              Expanded(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textMut,
                    fontSize: compact ? 10 : 13,
                  ),
                ),
              ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more,
                 size: compact ? 13 : 16, color: AppTheme.textMut),
          ],
        ),
      ),
    );
  }

  void _showPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _PickerSheet(
        current:     value,
        options:     options,
        assetFolder: assetFolder,
        fileAliases: fileAliases,
        onSelected:  (v) { onChanged(v); Navigator.pop(context); },
      ),
    );
  }
}

// ─── Bottom sheet with search ────────────────────────────────

class _PickerSheet extends StatefulWidget {
  final String? current;
  final List<String> options;
  final String assetFolder;
  final Map<String, String> fileAliases;
  final ValueChanged<String?> onSelected;
  const _PickerSheet({
    required this.current,
    required this.options,
    required this.assetFolder,
    required this.fileAliases,
    required this.onSelected,
  });
  @override State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  final _controller = TextEditingController();
  String _filter = '';

  @override void dispose() { _controller.dispose(); super.dispose(); }

  String _path(String name) {
    final stem = widget.fileAliases[name] ?? name;
    return 'assets/${widget.assetFolder}/$stem.webp';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter.isEmpty
        ? widget.options
        : widget.options
            .where((o) => o.toLowerCase().contains(_filter.toLowerCase()))
            .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scroll) => Column(
        children: [
          // Handle
          Container(
            width: 36, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Clear option
          if (widget.current != null && widget.current!.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.clear, color: AppTheme.danger, size: 20),
              title: const Text('Clear selection',
                  style: TextStyle(color: AppTheme.danger, fontSize: 13)),
              onTap: () => widget.onSelected(null),
              dense: true,
            ),
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              style: const TextStyle(color: AppTheme.textPri),
              decoration: const InputDecoration(
                hintText: 'Search...',
                prefixIcon: Icon(Icons.search, color: AppTheme.textMut, size: 18),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          const Divider(height: 1),
          // Icon grid
          Expanded(
            child: GridView.builder(
              controller: scroll,
              padding: const EdgeInsets.all(10),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.85,
              ),
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final name    = filtered[i];
                final current = widget.current == name;
                return GestureDetector(
                  onTap: () => widget.onSelected(name),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    decoration: BoxDecoration(
                      color: current
                          ? AppTheme.accent.withValues(alpha: 0.2)
                          : AppTheme.panel2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: current ? AppTheme.accent : AppTheme.border,
                        width: current ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _IconImage(path: _path(name), size: 36),
                        const SizedBox(height: 5),
                        Text(
                          name,
                          style: TextStyle(
                            fontSize: 10,
                            color: current ? AppTheme.accent : AppTheme.textMut,
                            fontWeight: current ? FontWeight.bold : FontWeight.normal,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Simple image widget with fallback ───────────────────────

class _IconImage extends StatelessWidget {
  final String path;
  final double size;
  const _IconImage({required this.path, required this.size});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      path,
      width: size, height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => SizedBox(
        width: size, height: size,
        child: Icon(Icons.help_outline,
                    size: size * 0.6, color: AppTheme.textMut),
      ),
    );
  }
}
