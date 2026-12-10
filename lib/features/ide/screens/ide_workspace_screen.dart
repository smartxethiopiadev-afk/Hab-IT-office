import 'package:flutter/material.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import '../../../core/app_core.dart';
import '../../../core/app_utils.dart';
import '../controllers/ide_controller.dart';
import '../models/ide_models.dart';
import '../services/github_ide_service.dart';
import '../widgets/ide_drawer_shell.dart';
import '../widgets/ide_editor_widgets.dart';

class IdeWorkspaceScreen extends StatefulWidget {
  final String token;
  final String owner;
  final String repo;
  final String branch;
  final ThemeController themeController;
  final VoidCallback onOpenBuilds;
  final VoidCallback onSwitchRepo;
  final VoidCallback onLockApp;

  const IdeWorkspaceScreen({
    super.key,
    required this.token,
    required this.owner,
    required this.repo,
    required this.branch,
    required this.themeController,
    required this.onOpenBuilds,
    required this.onSwitchRepo,
    required this.onLockApp,
  });

  @override
  State<IdeWorkspaceScreen> createState() => _IdeWorkspaceScreenState();
}

class _IdeWorkspaceScreenState extends State<IdeWorkspaceScreen> {
  late final IdeController _ctrl;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    final service = GithubIdeService(
      token: widget.token,
      owner: widget.owner,
      repo: widget.repo,
      branch: widget.branch,
    );
    _ctrl = IdeController(service: service)..loadTree();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  // --- Smart New File / Folder Dialog (Folder Chips + Duplicate Check) ---
  Future<void> _showNewItemDialog({
    String initialFolder = '',
    bool isFolder = false,
  }) async {
    final pathCtrl = TextEditingController(text: initialFolder);
    bool duplicateFound = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final p = VsCodeColors.of(ctx);
          final previewPath = isFolder
              ? '${pathCtrl.text.trim().replaceAll(RegExp(r'/+$'), '')}/.gitkeep'
              : pathCtrl.text.trim();
          duplicateFound =
              previewPath.isNotEmpty && _ctrl.fileExists(previewPath);

          return AlertDialog(
            title: Text(isFolder ? 'Create New Folder' : 'Create New File'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_ctrl.allFolderPaths.isNotEmpty) ...[
                    Text('Quick Folders:',
                        style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 32,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: _ctrl.allFolderPaths.take(10).map((folder) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text('$folder/',
                                  style: const TextStyle(fontSize: 11)),
                              onPressed: () {
                                setDialogState(() {
                                  pathCtrl.text = '$folder/';
                                  pathCtrl.selection = TextSelection.collapsed(
                                      offset: pathCtrl.text.length);
                                });
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: pathCtrl,
                    autofocus: true,
                    onChanged: (_) => setDialogState(() {}),
                    style:
                        const TextStyle(fontFamily: 'monospace', fontSize: 13),
                    decoration: InputDecoration(
                      labelText: isFolder ? 'Folder Path' : 'File Path',
                      hintText:
                          isFolder ? 'lib/widgets' : 'lib/features/home.dart',
                    ),
                  ),
                  if (duplicateFound) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Warning: A file with this exact path already exists!',
                      style: TextStyle(
                        fontSize: 12,
                        color: VsCodeColors.warningYellow,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: duplicateFound || pathCtrl.text.trim().isEmpty
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        try {
                          await _ctrl.createFileOrFolder(
                            path: previewPath,
                            content: isFolder
                                ? ''
                                : '// Created in Virtual Office\n',
                            openAfter: !isFolder,
                          );
                          if (mounted) {
                            _toast(isFolder ? 'Folder created!' : 'File created!');
                          }
                        } catch (e) {
                          if (mounted) _toast('Error: $e', error: true);
                        }
                      },
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _uploadFiles({String initialFolder = ''}) async {
    final picked = await _ctrl.pickDeviceTextFiles(allowMultiple: true);
    if (picked.isEmpty || !mounted) return;

    for (final f in picked) {
      final targetPath = '$initialFolder${f.name}';
      await _ctrl.createFileOrFolder(
        path: targetPath,
        content: f.content,
        openAfter: picked.length == 1,
      );
    }
    if (mounted) _toast('Uploaded ${picked.length} file(s)!');
  }

  Future<void> _openTxtMerger() async {
    final p = VsCodeColors.of(context);
    final merged = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TxtMergerSheet(controller: _ctrl),
    );
    if (merged == true && mounted) {
      _toast('Merged and pushed successfully!');
    }
  }

  Future<void> _pushActiveFile() async {
    final tab = _ctrl.activeTab;
    if (tab == null) return;
    final msgCtrl = TextEditingController(text: 'Update ${tab.name}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save & Push to GitHub'),
        content: TextField(
          controller: msgCtrl,
          decoration: const InputDecoration(labelText: 'Commit Message'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Push'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      try {
        await _ctrl.pushActiveTab(
          msgCtrl.text.trim().isEmpty ? 'Update ${tab.name}' : msgCtrl.text.trim(),
        );
        if (mounted) _toast('Pushed to GitHub!');
      } catch (e) {
        if (mounted) _toast('Push failed: $e', error: true);
      }
    }
  }

  Future<void> _renameNode(FileNodeModel node) async {
    final pathCtrl = TextEditingController(text: node.path);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename / Move File'),
        content: TextField(
          controller: pathCtrl,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Rename')),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await _ctrl.renameNode(node, pathCtrl.text);
        if (mounted) _toast('Renamed successfully!');
      } catch (e) {
        if (mounted) _toast('Rename failed: $e', error: true);
      }
    }
  }

  Future<void> _deleteNode(FileNodeModel node) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete File?'),
        content: Text('Are you sure you want to delete "${node.path}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: VsCodeColors.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await _ctrl.deleteNode(node);
        if (mounted) _toast('Deleted ${node.name}');
      } catch (e) {
        if (mounted) _toast('Delete failed: $e', error: true);
      }
    }
  }

  void _openColorPicker() {
    final p = VsCodeColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Choose Code Color Theme',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textBright)),
            const SizedBox(height: 12),
            ...CodeColorPreset.presets.map((preset) {
              final active = _ctrl.colorPreset.id == preset.id;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: preset.previewBg,
                  child: Icon(Icons.code_rounded,
                      color: preset.previewAccent, size: 18),
                ),
                title: Text(preset.name, style: TextStyle(color: p.textBright)),
                trailing: active
                    ? const Icon(Icons.check_circle_rounded,
                        color: VsCodeColors.successGreen)
                    : null,
                onTap: () {
                  _ctrl.setColorPreset(preset);
                  Navigator.pop(ctx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openSectionOutline() {
    final tab = _ctrl.activeTab;
    if (tab == null) return;
    final sections = CodeOutlineParser.parse(tab.controller.text);
    final p = VsCodeColors.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: p.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Code Sections (${sections.length})',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textBright)),
            const SizedBox(height: 10),
            if (sections.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text('No classes or sections detected in this file.',
                    style: TextStyle(color: p.textSecondary)),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sections.length,
                  itemBuilder: (_, idx) {
                    final s = sections[idx];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        s.kind == 'class'
                            ? Icons.class_outlined
                            : s.kind == 'section'
                                ? Icons.bookmark_outline_rounded
                                : Icons.functions_rounded,
                        color: s.kind == 'class'
                            ? VsCodeColors.warningYellow
                            : VsCodeColors.accentCyan,
                        size: 19,
                      ),
                      title: Text(s.title,
                          style: TextStyle(
                              color: p.textBright,
                              fontFamily: 'monospace',
                              fontSize: 13)),
                      trailing: Text('Ln ${s.lineNumber}',
                          style: TextStyle(
                              color: p.textSecondary, fontSize: 11.5)),
                      onTap: () {
                        _ctrl.jumpToOffset(s.charOffset);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openSmartCut() {
    showDialog(
      context: context,
      builder: (_) => SmartCutDialog(controller: _ctrl),
    );
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            error ? const Color(0xFF451A1A) : const Color(0xFF1A382B),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  Widget _buildDrawerShell() {
    return IdeDrawerShell(
      controller: _ctrl,
      themeController: widget.themeController,
      onOpenFile: (path) async {
        await _ctrl.openFile(path);
        if (mounted && (_scaffoldKey.currentState?.isDrawerOpen ?? false)) {
          Navigator.pop(context);
        }
      },
      onNewItem: _showNewItemDialog,
      onUploadSingleFiles: _uploadFiles,
      onOpenTxtMerger: _openTxtMerger,
      onDeleteNode: _deleteNode,
      onRenameNode: _renameNode,
      onDownloadFile: (path) async {
        final f = await _ctrl.service.downloadSingleFile(path);
        if (mounted) _toast('Saved to ${f.path}');
      },
      onDownloadProjectZip: () async {
        final f = await _ctrl.service.downloadProjectZip();
        if (mounted) _toast('ZIP saved to ${f.path}');
      },
      onOpenBuilds: widget.onOpenBuilds,
      onSwitchRepo: widget.onSwitchRepo,
      onLockApp: widget.onLockApp,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final p = VsCodeColors.of(context);
        final isDesktop = ResponsiveHelper.isDesktop(context);
        final tab = _ctrl.activeTab;
        final iconInfo = tab != null
            ? FileIconMapper.forFile(tab.name)
            : const FileIconInfo(Icons.terminal_rounded, VsCodeColors.accentBlue);

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: p.editorBg,
          appBar: _ctrl.zenMode
              ? null
              : AppBar(
                  backgroundColor: p.titleBarBg,
                  leading: isDesktop
                      ? const Icon(Icons.terminal_rounded,
                          color: VsCodeColors.accentBlue)
                      : IconButton(
                          icon: const Icon(Icons.menu_rounded),
                          onPressed: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                        ),
                  titleSpacing: 4,
                  title: Row(
                    children: [
                      Icon(iconInfo.icon, size: 18, color: iconInfo.color),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          tab?.name ?? widget.repo,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    if (tab != null)
                      IconButton(
                        tooltip: 'Find in File',
                        icon: Icon(
                          Icons.search_rounded,
                          color: _ctrl.showFindBar
                              ? VsCodeColors.accentBlue
                              : p.textSecondary,
                        ),
                        onPressed: _ctrl.toggleFindBar,
                      ),
                    if (tab != null)
                      IconButton(
                        tooltip: 'Save & Push',
                        icon: Icon(
                          Icons.cloud_upload_rounded,
                          color: tab.isDirty
                              ? VsCodeColors.accentCyan
                              : p.textSecondary,
                        ),
                        onPressed: _ctrl.isBusyAction ? null : _pushActiveFile,
                      ),
                    IconButton(
                      tooltip: 'Build & Release Center',
                      icon: const Icon(Icons.play_arrow_rounded,
                          color: VsCodeColors.successGreen, size: 26),
                      onPressed: widget.onOpenBuilds,
                    ),
                  ],
                ),
          drawer: isDesktop
              ? null
              : Drawer(
                  width: MediaQuery.of(context).size.width * 0.84,
                  child: SafeArea(child: _buildDrawerShell()),
                ),
          floatingActionButton: _ctrl.zenMode
              ? FloatingActionButton.small(
                  onPressed: _ctrl.toggleZenMode,
                  child: const Icon(Icons.fullscreen_exit_rounded),
                )
              : null,
          body: Row(
            children: [
              if (isDesktop && !_ctrl.zenMode)
                SizedBox(width: 280, child: _buildDrawerShell()),
              if (isDesktop && !_ctrl.zenMode) const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    if (_ctrl.tabs.isNotEmpty && !_ctrl.zenMode)
                      EditorTabsBar(
                        controller: _ctrl,
                        themeController: widget.themeController,
                        onOpenColorPicker: _openColorPicker,
                        onOpenOutline: _openSectionOutline,
                        onOpenSmartCut: _openSmartCut,
                      ),
                    if (_ctrl.showFindBar && tab != null)
                      FindReplaceBar(controller: _ctrl),
                    Expanded(child: _buildCodeArea(p, tab)),
                    if (!_ctrl.zenMode)
                      MobileBottomDock(
                        controller: _ctrl,
                        onSmartCutTap: _openSmartCut,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCodeArea(IdePalette p, OpenTabModel? tab) {
    if (_ctrl.isLoadingFile) {
      return const Center(
        child: CircularProgressIndicator(color: VsCodeColors.accentBlue),
      );
    }

    if (tab == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.code_rounded, size: 54, color: p.textSecondary),
              const SizedBox(height: 14),
              Text(
                widget.repo,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: p.textBright,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Open a file from the menu, upload .txt/.json files, or trigger a build.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.textSecondary),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    icon: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Open Files'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openTxtMerger,
                    icon: const Icon(Icons.merge_type_rounded, size: 18),
                    label: const Text('Merge .txt Files'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    // Accurate Pixel-Aligned Line Numbers + Chosen Color Preset
    final styles = _ctrl.colorPreset.resolvedStyles(p);
    final editorBg = styles['root']?.backgroundColor ?? p.editorBg;

    return Container(
      color: editorBg,
      child: CodeTheme(
        data: CodeThemeData(styles: styles),
        child: SingleChildScrollView(
          child: CodeField(
            controller: tab.controller,
            textStyle: TextStyle(
              fontFamily: 'monospace',
              fontSize: _ctrl.fontSize,
              height: 1.55,
            ),
            gutterStyle: GutterStyle(
              background: editorBg,
              width: 48,
              margin: 6,
              showLineNumbers: true,
              showFoldingHandles: false,
              showErrors: false,
              textStyle: TextStyle(
                fontFamily: 'monospace',
                fontSize: _ctrl.fontSize,
                height: 1.55,
                color: p.textSecondary.withAlpha(155),
              ),
            ),
          ),
        ),
      ),
    );
  }
}