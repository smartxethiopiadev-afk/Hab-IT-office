import 'package:flutter/material.dart';
import '../../../core/app_core.dart';
import '../../../core/app_utils.dart';
import '../controllers/ide_controller.dart';
import '../models/ide_models.dart';

class IdeDrawerShell extends StatefulWidget {
  final IdeController controller;
  final ThemeController themeController;
  final Future<void> Function(String path) onOpenFile;
  final void Function({String initialFolder, bool isFolder}) onNewItem;
  final Future<void> Function({String initialFolder}) onUploadSingleFiles;
  final VoidCallback onOpenTxtMerger;
  final Future<void> Function(FileNodeModel node) onDeleteNode;
  final Future<void> Function(FileNodeModel node) onRenameNode;
  final Future<void> Function(String path) onDownloadFile;
  final VoidCallback onDownloadProjectZip;
  final VoidCallback onOpenBuilds;
  final VoidCallback onSwitchRepo;
  final VoidCallback onLockApp;

  const IdeDrawerShell({
    super.key,
    required this.controller,
    required this.themeController,
    required this.onOpenFile,
    required this.onNewItem,
    required this.onUploadSingleFiles,
    required this.onOpenTxtMerger,
    required this.onDeleteNode,
    required this.onRenameNode,
    required this.onDownloadFile,
    required this.onDownloadProjectZip,
    required this.onOpenBuilds,
    required this.onSwitchRepo,
    required this.onLockApp,
  });

  @override
  State<IdeDrawerShell> createState() => _IdeDrawerShellState();
}

class _IdeDrawerShellState extends State<IdeDrawerShell> {
  bool _showSearchInput = false;

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final ctrl = widget.controller;

    return Container(
      color: p.sidebarBg,
      child: Column(
        children: [
          // 1. Top 5-Tab Navigation Strip (Matches & beats Spck style)
          _DrawerTopTabs(
            selectedIndex: ctrl.drawerTabIndex,
            modifiedCount: ctrl.modifiedTabs.length,
            onSelect: ctrl.setDrawerTab,
          ),
          const Divider(height: 1),

          // 2. Active Drawer Body
          Expanded(
            child: switch (ctrl.drawerTabIndex) {
              0 => _buildFilesTab(p, ctrl),
              1 => _buildGlobalSearchTab(p, ctrl),
              2 => _buildChangesTab(p, ctrl),
              3 => _buildQuickBuildsTab(p),
              _ => _buildAccountThemeTab(p),
            },
          ),

          // 3. Bottom Pinned Dual Actions (+ New File | + New Folder)
          const Divider(height: 1),
          SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => widget.onNewItem(isFolder: false),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.note_add_outlined,
                            size: 18, color: p.textPrimary),
                        const SizedBox(width: 8),
                        Text(
                          'New File',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, height: 24, color: p.border),
                Expanded(
                  child: InkWell(
                    onTap: () => widget.onNewItem(isFolder: true),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.create_new_folder_outlined,
                            size: 18, color: p.textPrimary),
                        const SizedBox(width: 8),
                        Text(
                          'New Folder',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilesTab(IdePalette p, IdeController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Files Header + Quick Tools
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 6, 4),
          child: Row(
            children: [
              Text(
                'Files',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: p.textBright,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Filter Files',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.search_rounded,
                  size: 19,
                  color: _showSearchInput ? VsCodeColors.accentBlue : p.textSecondary,
                ),
                onPressed: () {
                  setState(() => _showSearchInput = !_showSearchInput);
                  if (!_showSearchInput) ctrl.setTreeSearch('');
                },
              ),
              IconButton(
                tooltip: 'Collapse All',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.unfold_less_rounded,
                    size: 19, color: p.textSecondary),
                onPressed: ctrl.collapseAllFolders,
              ),
              IconButton(
                tooltip: 'Refresh',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.refresh_rounded, size: 19, color: p.textSecondary),
                onPressed: ctrl.loadTree,
              ),
              PopupMenuButton<String>(
                tooltip: 'More Actions',
                icon: Icon(Icons.more_horiz_rounded,
                    size: 19, color: p.textSecondary),
                color: p.cardBg,
                onSelected: (v) {
                  if (v == 'upload') widget.onUploadSingleFiles();
                  if (v == 'merge_txt') widget.onOpenTxtMerger();
                  if (v == 'zip') widget.onDownloadProjectZip();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'upload',
                    child: Row(
                      children: [
                        Icon(Icons.upload_file_rounded,
                            size: 18, color: VsCodeColors.accentBlue),
                        SizedBox(width: 10),
                        Text('Upload Files (.txt/.json/...)'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'merge_txt',
                    child: Row(
                      children: [
                        Icon(Icons.merge_type_rounded,
                            size: 18, color: VsCodeColors.mintGreen),
                        SizedBox(width: 10),
                        Text('Merge Multiple .txt -> 1 File'),
                      ],
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'zip',
                    child: Row(
                      children: [
                        Icon(Icons.folder_zip_outlined,
                            size: 18, color: VsCodeColors.warningYellow),
                        SizedBox(width: 10),
                        Text('Download Full Project (.zip)'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (_showSearchInput)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: SizedBox(
              height: 36,
              child: TextField(
                autofocus: true,
                onChanged: ctrl.setTreeSearch,
                style: const TextStyle(fontSize: 12.5),
                decoration: const InputDecoration(
                  hintText: 'Search files...',
                  prefixIcon: Icon(Icons.search_rounded, size: 17),
                  contentPadding: EdgeInsets.symmetric(vertical: 0),
                ),
              ),
            ),
          ),

        // Repository Banner
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  ctrl.service.repo.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: p.textSecondary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: VsCodeColors.accentBlue.withAlpha(35),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  ctrl.service.branch,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: VsCodeColors.accentCyan,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Tree List
        Expanded(
          child: ctrl.isLoadingTree
              ? const Center(
                  child: CircularProgressIndicator(color: VsCodeColors.accentBlue),
                )
              : ctrl.treeError != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off_rounded,
                                color: VsCodeColors.errorRed, size: 32),
                            const SizedBox(height: 8),
                            Text(
                              ctrl.treeError!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12, color: p.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: ctrl.loadTree,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      children: _buildTreeRows(p, ctrl, ctrl.tree, 0),
                    ),
        ),
      ],
    );
  }

  List<Widget> _buildTreeRows(
    IdePalette p,
    IdeController ctrl,
    List<FileNodeModel> nodes,
    int depth,
  ) {
    final List<Widget> widgets = [];
    final q = ctrl.treeSearch;

    for (final node in nodes) {
      if (q.isNotEmpty && !node.isDirectory) {
        if (!node.path.toLowerCase().contains(q)) continue;
      }

      if (node.isDirectory) {
        final children = _buildTreeRows(p, ctrl, node.children, depth + 1);
        if (q.isNotEmpty && children.isEmpty) continue;
        final isExpanded =
            q.isNotEmpty || ctrl.expandedFolders.contains(node.path);

        widgets.add(_TreeRowTile(
          palette: p,
          node: node,
          depth: depth,
          isExpanded: isExpanded,
          isSelected: false,
          onTap: () => ctrl.toggleFolder(node.path),
          onNewHere: () =>
              widget.onNewItem(initialFolder: '${node.path}/', isFolder: false),
          onUploadHere: () =>
              widget.onUploadSingleFiles(initialFolder: '${node.path}/'),
        ));
        if (isExpanded) widgets.addAll(children);
      } else {
        final selected = ctrl.activeTab?.path == node.path;
        widgets.add(_TreeRowTile(
          palette: p,
          node: node,
          depth: depth,
          isExpanded: false,
          isSelected: selected,
          onTap: () => widget.onOpenFile(node.path),
          onRename: () => widget.onRenameNode(node),
          onDownload: () => widget.onDownloadFile(node.path),
          onDelete: () => widget.onDeleteNode(node),
        ));
      }
    }
    return widgets;
  }

  Widget _buildGlobalSearchTab(IdePalette p, IdeController ctrl) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Search Repository',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: p.textBright,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: ctrl.setTreeSearch,
            decoration: const InputDecoration(
              hintText: 'Type filename or path...',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ctrl.globalSearchResults.isEmpty
                ? Center(
                    child: Text(
                      ctrl.treeSearch.isEmpty
                          ? 'Type to find any file quickly'
                          : 'No matching files',
                      style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                    ),
                  )
                : ListView.builder(
                    itemCount: ctrl.globalSearchResults.length,
                    itemBuilder: (_, idx) {
                      final path = ctrl.globalSearchResults[idx];
                      final iconInfo = FileIconMapper.forFile(path);
                      return ListTile(
                        dense: true,
                        leading:
                            Icon(iconInfo.icon, color: iconInfo.color, size: 18),
                        title: Text(
                          path.split('/').last,
                          style: TextStyle(
                            color: p.textBright,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          path,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textSecondary, fontSize: 11),
                        ),
                        onTap: () => widget.onOpenFile(path),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildChangesTab(IdePalette p, IdeController ctrl) {
    final modified = ctrl.modifiedTabs;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Modified Files (${modified.length})',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: p.textBright,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: modified.isEmpty
                ? Center(
                    child: Text(
                      'All open files are synced with GitHub',
                      style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                    ),
                  )
                : ListView.builder(
                    itemCount: modified.length,
                    itemBuilder: (_, idx) {
                      final tab = modified[idx];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.edit_note_rounded,
                            color: VsCodeColors.modifiedOrange),
                        title: Text(tab.name,
                            style: TextStyle(color: p.textBright, fontSize: 13)),
                        subtitle: Text(tab.path,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.textSecondary, fontSize: 11)),
                        trailing: const Text('M',
                            style: TextStyle(
                                color: VsCodeColors.modifiedOrange,
                                fontWeight: FontWeight.w700)),
                        onTap: () => widget.onOpenFile(tab.path),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickBuildsTab(IdePalette p) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Build & Release',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: p.textBright,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.rocket_launch_rounded,
                    color: VsCodeColors.mintGreen, size: 28),
                const SizedBox(height: 10),
                Text(
                  '3 Split APKs & Windows .exe',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: p.textBright,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Trigger manual GitHub Actions builds and download APKs or Desktop builds.',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: widget.onOpenBuilds,
                    icon: const Icon(Icons.open_in_new_rounded, size: 17),
                    label: const Text('Open Build Center'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountThemeTab(IdePalette p) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          'Workspace Settings',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: p.textBright,
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: p.cardBg,
          leading: Icon(
            widget.themeController.isDark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded,
            color: VsCodeColors.warningYellow,
          ),
          title: Text(
            widget.themeController.isDark
                ? 'Switch to White Light Mode'
                : 'Switch to Dark Mode',
            style: TextStyle(color: p.textBright, fontSize: 13.5),
          ),
          onTap: widget.themeController.toggleTheme,
        ),
        const SizedBox(height: 8),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: p.cardBg,
          leading: const Icon(Icons.upload_file_rounded,
              color: VsCodeColors.accentBlue),
          title: Text('Upload Files (.txt / .json)',
              style: TextStyle(color: p.textBright, fontSize: 13.5)),
          onTap: () => widget.onUploadSingleFiles(),
        ),
        const SizedBox(height: 8),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: p.cardBg,
          leading:
              const Icon(Icons.merge_type_rounded, color: VsCodeColors.mintGreen),
          title: Text('Merge Multiple .txt -> 1 File',
              style: TextStyle(color: p.textBright, fontSize: 13.5)),
          onTap: widget.onOpenTxtMerger,
        ),
        const SizedBox(height: 8),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: p.cardBg,
          leading:
              const Icon(Icons.swap_horiz_rounded, color: VsCodeColors.accentCyan),
          title: Text('Switch / Create Repository',
              style: TextStyle(color: p.textBright, fontSize: 13.5)),
          onTap: widget.onSwitchRepo,
        ),
        const SizedBox(height: 8),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: p.cardBg,
          leading: const Icon(Icons.lock_outline_rounded,
              color: VsCodeColors.errorRed),
          title: Text('Lock Virtual Office',
              style: TextStyle(color: p.textBright, fontSize: 13.5)),
          onTap: widget.onLockApp,
        ),
      ],
    );
  }
}

class _DrawerTopTabs extends StatelessWidget {
  final int selectedIndex;
  final int modifiedCount;
  final void Function(int) onSelect;

  const _DrawerTopTabs({
    required this.selectedIndex,
    required this.modifiedCount,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final items = [
      (Icons.folder_outlined, 'Files'),
      (Icons.search_rounded, 'Search'),
      (Icons.account_tree_outlined, 'Changes'),
      (Icons.rocket_launch_outlined, 'Builds'),
      (Icons.person_outline_rounded, 'Account'),
    ];

    return SizedBox(
      height: 50,
      child: Row(
        children: List.generate(items.length, (i) {
          final active = i == selectedIndex;
          return Expanded(
            child: InkWell(
              onTap: () => onSelect(i),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: active ? VsCodeColors.textBright : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      items[i].$1,
                      size: 21,
                      color: active ? p.textBright : p.textSecondary,
                    ),
                    if (i == 2 && modifiedCount > 0)
                      Positioned(
                        top: 8,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: VsCodeColors.accentBlue,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$modifiedCount',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _TreeRowTile extends StatelessWidget {
  final IdePalette palette;
  final FileNodeModel node;
  final int depth;
  final bool isExpanded;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onNewHere;
  final VoidCallback? onUploadHere;
  final VoidCallback? onRename;
  final VoidCallback? onDownload;
  final VoidCallback? onDelete;

  const _TreeRowTile({
    required this.palette,
    required this.node,
    required this.depth,
    required this.isExpanded,
    required this.isSelected,
    required this.onTap,
    this.onNewHere,
    this.onUploadHere,
    this.onRename,
    this.onDownload,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final iconInfo = FileIconMapper.forFile(node.name);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1.5),
      decoration: BoxDecoration(
        color: isSelected ? palette.activeItemBg : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: EdgeInsets.only(
              left: 10.0 + (depth * 13.0), right: 4, top: 6, bottom: 6),
          child: Row(
            children: [
              if (node.isDirectory) ...[
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 16,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: 4),
                Icon(
                  isExpanded ? Icons.folder_open_rounded : Icons.folder_rounded,
                  size: 17,
                  color: const Color(0xFFEAB308),
                ),
              ] else ...[
                const SizedBox(width: 14),
                Icon(iconInfo.icon, size: 16, color: iconInfo.color),
              ],
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  node.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected ? palette.textBright : palette.textPrimary,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_horiz_rounded,
                    size: 16, color: palette.textSecondary),
                color: palette.cardBg,
                onSelected: (v) {
                  if (v == 'new_here') onNewHere?.call();
                  if (v == 'upload_here') onUploadHere?.call();
                  if (v == 'rename') onRename?.call();
                  if (v == 'download') onDownload?.call();
                  if (v == 'delete') onDelete?.call();
                },
                itemBuilder: (_) => node.isDirectory
                    ? const [
                        PopupMenuItem(
                            value: 'new_here', child: Text('New File Here')),
                        PopupMenuItem(
                            value: 'upload_here', child: Text('Upload Here')),
                      ]
                    : const [
                        PopupMenuItem(value: 'rename', child: Text('Rename')),
                        PopupMenuItem(value: 'download', child: Text('Download')),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete',
                              style: TextStyle(color: VsCodeColors.errorRed)),
                        ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}