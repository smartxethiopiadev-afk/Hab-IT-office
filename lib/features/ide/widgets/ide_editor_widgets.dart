import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/app_core.dart';
import '../../../core/app_utils.dart';
import '../controllers/ide_controller.dart';
import '../models/ide_models.dart';

// ============================================================================
// 1. EDITOR TABS BAR (Multi-Tabs + Color Theme Picker + Font Zoom + Zen)
// ============================================================================

class EditorTabsBar extends StatelessWidget {
  final IdeController controller;
  final ThemeController themeController;
  final VoidCallback onOpenColorPicker;
  final VoidCallback onOpenOutline;
  final VoidCallback onOpenSmartCut;

  const EditorTabsBar({
    super.key,
    required this.controller,
    required this.themeController,
    required this.onOpenColorPicker,
    required this.onOpenOutline,
    required this.onOpenSmartCut,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: p.sidebarBg,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: controller.tabs.length,
              itemBuilder: (context, idx) {
                final tab = controller.tabs[idx];
                final active = idx == controller.activeTabIndex;
                final iconInfo = FileIconMapper.forFile(tab.name);

                return InkWell(
                  onTap: () => controller.selectTab(idx),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: active ? p.editorBg : Colors.transparent,
                      border: Border(
                        bottom: BorderSide(
                          color: active
                              ? iconInfo.color
                              : Colors.transparent,
                          width: 2.2,
                        ),
                        right: BorderSide(color: p.border, width: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(iconInfo.icon, size: 15, color: iconInfo.color),
                        const SizedBox(width: 7),
                        Text(
                          tab.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.normal,
                            color: active ? p.textBright : p.textSecondary,
                          ),
                        ),
                        if (tab.isDirty) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: VsCodeColors.modifiedOrange,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => controller.closeTab(idx),
                          borderRadius: BorderRadius.circular(4),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(Icons.close_rounded,
                                size: 14, color: p.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: p.textSecondary),
            color: p.cardBg,
            onSelected: (v) {
              if (v == 'colors') onOpenColorPicker();
              if (v == 'outline') onOpenOutline();
              if (v == 'smart_cut') onOpenSmartCut();
              if (v == 'theme') themeController.toggleTheme();
              if (v == 'zoom_in') controller.zoomFont(1.5);
              if (v == 'zoom_out') controller.zoomFont(-1.5);
              if (v == 'zen') controller.toggleZenMode();
              if (v == 'json') controller.formatJsonActiveFile();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'colors',
                child: Text('Code Color Theme...'),
              ),
              PopupMenuItem(
                value: 'theme',
                child: Text(themeController.isDark
                    ? 'Switch to White Mode'
                    : 'Switch to Dark Mode'),
              ),
              const PopupMenuItem(
                value: 'outline',
                child: Text('Code Sections (Outline)'),
              ),
              const PopupMenuItem(
                value: 'smart_cut',
                child: Text('Run *cut ... *cut Action'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'zoom_in', child: Text('Font Size +')),
              const PopupMenuItem(value: 'zoom_out', child: Text('Font Size -')),
              const PopupMenuItem(value: 'json', child: Text('Format JSON')),
              PopupMenuItem(
                value: 'zen',
                child: Text(controller.zenMode ? 'Exit Zen Mode' : 'Zen Mode'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. IN-FILE FIND & REPLACE BAR
// ============================================================================

class FindReplaceBar extends StatefulWidget {
  final IdeController controller;
  const FindReplaceBar({super.key, required this.controller});

  @override
  State<FindReplaceBar> createState() => _FindReplaceBarState();
}

class _FindReplaceBarState extends State<FindReplaceBar> {
  final _findCtrl = TextEditingController();
  final _replaceCtrl = TextEditingController();
  bool _showReplace = false;

  @override
  void dispose() {
    _findCtrl.dispose();
    _replaceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final c = widget.controller;
    final count = c.matchOffsets.length;
    final current = count == 0 ? 0 : c.currentMatchIdx + 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.sidebarBg,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => setState(() => _showReplace = !_showReplace),
                child: Icon(
                  _showReplace
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: _findCtrl,
                    autofocus: true,
                    onChanged: c.updateFindQuery,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Find in file...',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$current/$count',
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
                onPressed: c.prevMatch,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                onPressed: c.nextMatch,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 19),
                onPressed: c.toggleFindBar,
              ),
            ],
          ),
          if (_showReplace) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(width: 28),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextField(
                      controller: _replaceCtrl,
                      style: const TextStyle(fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Replace with...',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final n = c.replaceAllInFile(_replaceCtrl.text);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Replaced $n occurrences')),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('Replace All', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// 3. SMART *cut ... *cut POPUP DIALOG (Replace / Copy & Cut / Delete)
// ============================================================================

class SmartCutDialog extends StatefulWidget {
  final IdeController controller;
  const SmartCutDialog({super.key, required this.controller});

  @override
  State<SmartCutDialog> createState() => _SmartCutDialogState();
}

class _SmartCutDialogState extends State<SmartCutDialog> {
  final _replaceCtrl = TextEditingController();

  @override
  void dispose() {
    _replaceCtrl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() => _replaceCtrl.text = data!.text!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final tab = widget.controller.activeTab;
    final match =
        tab != null ? SmartCutHelper.findMarkers(tab.controller.text) : null;

    if (match == null) {
      return AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.content_cut_rounded, color: VsCodeColors.accentBlue),
            SizedBox(width: 10),
            Text('Smart *cut Tool', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Text(
          'Place "*cut" at the start and "*cut" at the end of any code block you want to edit or delete without dragging selection.',
          style: TextStyle(color: p.textSecondary, height: 1.45, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              widget.controller.insertTextAtCursor('*cut');
              Navigator.pop(context);
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Insert *cut at Cursor'),
          ),
        ],
      );
    }

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.content_cut_rounded, color: VsCodeColors.mintGreen),
          SizedBox(width: 10),
          Text('Selected *cut Block', style: TextStyle(fontSize: 16)),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Captured Code:',
                  style: TextStyle(fontSize: 12, color: p.textSecondary)),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 130),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.editorBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.border),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    match.extractedCode.isEmpty
                        ? '(Empty block)'
                        : match.extractedCode,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Replacement Code (Optional):',
                      style: TextStyle(fontSize: 12, color: p.textSecondary)),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _paste,
                    icon: const Icon(Icons.content_paste_rounded, size: 15),
                    label: const Text('Paste', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              TextField(
                controller: _replaceCtrl,
                maxLines: 5,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                decoration: const InputDecoration(
                  hintText: 'Paste or type replacement code here...',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: match.extractedCode));
            widget.controller.applySmartCutReplacement(match, '');
            Navigator.pop(context);
          },
          child: const Text('Copy & Cut'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: VsCodeColors.errorRed),
          onPressed: () {
            widget.controller.applySmartCutReplacement(match, '');
            Navigator.pop(context);
          },
          child: const Text('Delete'),
        ),
        ElevatedButton(
          onPressed: () {
            widget.controller
                .applySmartCutReplacement(match, _replaceCtrl.text);
            Navigator.pop(context);
          },
          child: const Text('Replace'),
        ),
      ],
    );
  }
}

// ============================================================================
// 4. MULTI-.TXT / .JSON MERGER & UPLOAD BOTTOM SHEET
// ============================================================================

class TxtMergerSheet extends StatefulWidget {
  final IdeController controller;
  const TxtMergerSheet({super.key, required this.controller});

  @override
  State<TxtMergerSheet> createState() => _TxtMergerSheetState();
}

class _TxtMergerSheetState extends State<TxtMergerSheet> {
  final List<({String name, String content})> _pickedFiles = [];
  final _targetPathCtrl = TextEditingController(text: 'lib/merged_output.dart');
  bool _busy = false;

  @override
  void dispose() {
    _targetPathCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    final files = await widget.controller.pickDeviceTextFiles(allowMultiple: true);
    if (files.isNotEmpty) {
      setState(() => _pickedFiles.addAll(files));
    }
  }

  String _mergedContent() {
    final buf = StringBuffer();
    for (int i = 0; i < _pickedFiles.length; i++) {
      final f = _pickedFiles[i];
      if (i > 0) buf.writeln('\n');
      buf.writeln('// === Merged from: ${f.name} ===');
      buf.write(f.content);
    }
    return buf.toString();
  }

  Future<void> _mergeAndPush() async {
    if (_pickedFiles.isEmpty || _targetPathCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.controller.createFileOrFolder(
        path: _targetPathCtrl.text.trim(),
        content: _mergedContent(),
        openAfter: true,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Merge failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.merge_type_rounded, color: VsCodeColors.mintGreen),
              const SizedBox(width: 10),
              Text(
                'Merge Multiple .txt / .json -> 1 File',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textBright),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickFiles,
            icon: const Icon(Icons.add_circle_outline_rounded),
            label: const Text('Select .txt / .json / .dart Files from Device'),
          ),
          const SizedBox(height: 10),
          if (_pickedFiles.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              decoration: BoxDecoration(
                color: p.editorBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _pickedFiles.length,
                itemBuilder: (_, idx) => ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 11,
                    backgroundColor: VsCodeColors.accentBlue,
                    child: Text('${idx + 1}',
                        style:
                            const TextStyle(fontSize: 10, color: Colors.white)),
                  ),
                  title: Text(_pickedFiles[idx].name,
                      style: TextStyle(color: p.textBright, fontSize: 12.5)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 17),
                    onPressed: () => setState(() => _pickedFiles.removeAt(idx)),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _targetPathCtrl,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: const InputDecoration(
              labelText: 'Output File Path in Repo',
              hintText: 'lib/merged_output.dart',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed:
                  (_pickedFiles.isEmpty || _busy) ? null : _mergeAndPush,
              icon: _busy
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.cloud_upload_rounded, size: 18),
              label: Text(_busy ? 'Merging & Pushing...' : 'Merge into 1 File & Push'),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 5. MOBILE BOTTOM DOCK (Accurate Ln/Col Status Bar + Cursor/Symbol Bar)
// ============================================================================

class MobileBottomDock extends StatelessWidget {
  final IdeController controller;
  final VoidCallback onSmartCutTap;

  const MobileBottomDock({
    super.key,
    required this.controller,
    required this.onSmartCutTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final tab = controller.activeTab;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Status Line (Ln X, Col Y | Language | LF | UTF-8)
        Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.sidebarBg,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Row(
            children: [
              Text(
                tab != null
                    ? 'Ln ${tab.cursorLine}, Col ${tab.cursorColumn}'
                    : 'Ready',
                style: TextStyle(fontSize: 11, color: p.textSecondary),
              ),
              const SizedBox(width: 14),
              Text('Sp: 2',
                  style: TextStyle(fontSize: 11, color: p.textSecondary)),
              const Spacer(),
              Text(
                tab != null ? SyntaxHelper.languageLabel(tab.path) : 'IDE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Text('LF', style: TextStyle(fontSize: 11, color: p.textSecondary)),
              const SizedBox(width: 12),
              Text('UTF-8',
                  style: TextStyle(fontSize: 11, color: p.textSecondary)),
            ],
          ),
        ),

        // Quick Action & Symbol Toolbar
        if (tab != null)
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: p.titleBarBg,
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              children: [
                _ToolBtn(
                  label: '→|',
                  tooltip: 'Tab',
                  onTap: () => controller.insertTextAtCursor('  '),
                ),
                _IconToolBtn(
                  icon: Icons.undo_rounded,
                  enabled: tab.canUndo,
                  onTap: controller.undo,
                ),
                _IconToolBtn(
                  icon: Icons.redo_rounded,
                  enabled: tab.canRedo,
                  onTap: controller.redo,
                ),
                _ToolBtn(
                  label: '✂ *cut',
                  highlight: true,
                  onTap: onSmartCutTap,
                ),
                for (final sym in const [
                  '{',
                  '}',
                  '(',
                  ')',
                  '[',
                  ']',
                  ';',
                  '=',
                  '=> ',
                  '<',
                  '>',
                  "'",
                  '"',
                ])
                  _ToolBtn(
                    label: sym.trim(),
                    onTap: () => controller.insertTextAtCursor(sym),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final String label;
  final String? tooltip;
  final bool highlight;
  final VoidCallback onTap;

  const _ToolBtn({
    required this.label,
    this.tooltip,
    this.highlight = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: highlight
            ? VsCodeColors.accentBlue.withAlpha(45)
            : p.inputBg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(minWidth: 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: highlight ? VsCodeColors.accentCyan : p.textBright,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconToolBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _IconToolBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 36,
          child: Icon(
            icon,
            size: 19,
            color: enabled ? p.textBright : p.textSecondary.withAlpha(90),
          ),
        ),
      ),
    );
  }
}