import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import '../../../core/app_utils.dart';
import '../models/ide_models.dart';
import '../services/github_ide_service.dart';

class IdeController extends ChangeNotifier {
  final GithubIdeService service;

  IdeController({required this.service});

  // Tree & Drawer State
  List<FileNodeModel> _tree = [];
  final Set<String> _expandedFolders = {};
  final Set<String> _allFilePaths = {};
  final List<String> _allFolderPaths = [];
  String _treeSearch = '';
  bool _isLoadingTree = false;
  String? _treeError;
  int _drawerTabIndex = 0; // 0:Files, 1:Search, 2:Changes, 3:Builds, 4:Account

  // Editor & Tabs State
  final List<OpenTabModel> _tabs = [];
  int _activeTabIndex = -1;
  bool _isLoadingFile = false;
  bool _isBusyAction = false;
  double _fontSize = 13.5;
  bool _zenMode = false;
  CodeColorPreset _colorPreset = CodeColorPreset.presets.first;

  // In-File Find & Replace State
  bool _showFindBar = false;
  String _findQuery = '';
  List<int> _matchOffsets = [];
  int _currentMatchIdx = -1;

  // Global Repo Search State
  List<String> _globalSearchResults = [];

  List<FileNodeModel> get tree => _tree;
  Set<String> get expandedFolders => _expandedFolders;
  List<String> get allFolderPaths => _allFolderPaths;
  String get treeSearch => _treeSearch;
  bool get isLoadingTree => _isLoadingTree;
  String? get treeError => _treeError;
  int get drawerTabIndex => _drawerTabIndex;

  List<OpenTabModel> get tabs => _tabs;
  int get activeTabIndex => _activeTabIndex;
  OpenTabModel? get activeTab =>
      (_activeTabIndex >= 0 && _activeTabIndex < _tabs.length)
          ? _tabs[_activeTabIndex]
          : null;
  List<OpenTabModel> get modifiedTabs =>
      _tabs.where((t) => t.isDirty).toList();

  bool get isLoadingFile => _isLoadingFile;
  bool get isBusyAction => _isBusyAction;
  double get fontSize => _fontSize;
  bool get zenMode => _zenMode;
  CodeColorPreset get colorPreset => _colorPreset;

  bool get showFindBar => _showFindBar;
  String get findQuery => _findQuery;
  List<int> get matchOffsets => _matchOffsets;
  int get currentMatchIdx => _currentMatchIdx;
  List<String> get globalSearchResults => _globalSearchResults;

  bool fileExists(String path) =>
      _allFilePaths.contains(path.trim().replaceFirst(RegExp(r'^/+'), ''));

  void setDrawerTab(int index) {
    _drawerTabIndex = index;
    notifyListeners();
  }

  void setColorPreset(CodeColorPreset preset) {
    _colorPreset = preset;
    notifyListeners();
  }

  void zoomFont(double delta) {
    _fontSize = (_fontSize + delta).clamp(10.0, 22.0);
    notifyListeners();
  }

  void toggleZenMode() {
    _zenMode = !_zenMode;
    notifyListeners();
  }

  Future<void> loadTree() async {
    _isLoadingTree = true;
    _treeError = null;
    notifyListeners();

    try {
      _tree = await service.fetchFileTree();
      _allFilePaths.clear();
      _allFolderPaths.clear();
      _indexTree(_tree);

      for (final node in _tree) {
        if (node.isDirectory && node.name == 'lib') {
          _expandedFolders.add(node.path);
        }
      }
    } catch (e) {
      _treeError = e.toString();
    } finally {
      _isLoadingTree = false;
      notifyListeners();
    }
  }

  void _indexTree(List<FileNodeModel> nodes) {
    for (final n in nodes) {
      if (n.isDirectory) {
        _allFolderPaths.add(n.path);
        _indexTree(n.children);
      } else {
        _allFilePaths.add(n.path);
      }
    }
  }

  void toggleFolder(String path) {
    if (_expandedFolders.contains(path)) {
      _expandedFolders.remove(path);
    } else {
      _expandedFolders.add(path);
    }
    notifyListeners();
  }

  void collapseAllFolders() {
    _expandedFolders.clear();
    notifyListeners();
  }

  void setTreeSearch(String query) {
    _treeSearch = query.trim().toLowerCase();
    _globalSearchResults = _treeSearch.isEmpty
        ? []
        : _allFilePaths
            .where((p) => p.toLowerCase().contains(_treeSearch))
            .toList();
    notifyListeners();
  }

  // --- Open File & Setup Undo/Redo + Accurate Cursor Tracking ---
  Future<void> openFile(String path) async {
    final existingIdx = _tabs.indexWhere((t) => t.path == path);
    if (existingIdx != -1) {
      _activeTabIndex = existingIdx;
      notifyListeners();
      return;
    }

    _isLoadingFile = true;
    notifyListeners();

    try {
      final data = await service.readFile(path);
      _createAndActivateTab(path: path, sha: data.sha, content: data.content);
    } finally {
      _isLoadingFile = false;
      notifyListeners();
    }
  }

  void _createAndActivateTab({
    required String path,
    required String sha,
    required String content,
  }) {
    final ctrl = CodeController(
      text: content,
      language: SyntaxHelper.detectLanguage(path),
    );

    final tab = OpenTabModel(
      path: path,
      name: path.split('/').last,
      sha: sha,
      originalContent: content,
      controller: ctrl,
    );

    ctrl.addListener(() {
      _updateCursor(tab);
      if (!tab.isInternalEdit &&
          (tab.undoStack.isEmpty || tab.undoStack.last != ctrl.text)) {
        tab.undoStack.add(ctrl.text);
        if (tab.undoStack.length > 40) tab.undoStack.removeAt(0);
        tab.redoStack.clear();
      }
      notifyListeners();
    });

    _tabs.add(tab);
    _activeTabIndex = _tabs.length - 1;
  }

  void _updateCursor(OpenTabModel tab) {
    final offset = tab.controller.selection.baseOffset;
    if (offset < 0 || offset > tab.controller.text.length) return;
    final before = tab.controller.text.substring(0, offset);
    final lines = before.split('\n');
    tab.cursorLine = lines.length;
    tab.cursorColumn = lines.last.length + 1;
  }

  void selectTab(int index) {
    if (index >= 0 && index < _tabs.length) {
      _activeTabIndex = index;
      if (_showFindBar) updateFindQuery(_findQuery);
      notifyListeners();
    }
  }

  void closeTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _tabs[index].controller.dispose();
    _tabs.removeAt(index);
    if (_tabs.isEmpty) {
      _activeTabIndex = -1;
    } else if (_activeTabIndex >= _tabs.length) {
      _activeTabIndex = _tabs.length - 1;
    }
    notifyListeners();
  }

  void undo() {
    final tab = activeTab;
    if (tab == null || !tab.canUndo) return;
    tab.isInternalEdit = true;
    final current = tab.undoStack.removeLast();
    tab.redoStack.add(current);
    final prev = tab.undoStack.last;
    tab.controller.value = TextEditingValue(
      text: prev,
      selection: TextSelection.collapsed(offset: prev.length),
    );
    tab.isInternalEdit = false;
    notifyListeners();
  }

  void redo() {
    final tab = activeTab;
    if (tab == null || !tab.canRedo) return;
    tab.isInternalEdit = true;
    final next = tab.redoStack.removeLast();
    tab.undoStack.add(next);
    tab.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    tab.isInternalEdit = false;
    notifyListeners();
  }

  void insertTextAtCursor(String symbol) {
    final tab = activeTab;
    if (tab == null) return;
    final ctrl = tab.controller;
    final sel = ctrl.selection;
    final text = ctrl.text;
    final start = sel.start >= 0 ? sel.start : text.length;
    final end = sel.end >= 0 ? sel.end : text.length;
    final newText = text.replaceRange(start, end, symbol);
    ctrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + symbol.length),
    );
  }

  void jumpToOffset(int offset) {
    final tab = activeTab;
    if (tab == null) return;
    final safe = offset.clamp(0, tab.controller.text.length);
    tab.controller.selection = TextSelection.collapsed(offset: safe);
    _updateCursor(tab);
    notifyListeners();
  }

  // --- In-File Find & Replace ---
  void toggleFindBar() {
    _showFindBar = !_showFindBar;
    if (!_showFindBar) {
      _findQuery = '';
      _matchOffsets = [];
      _currentMatchIdx = -1;
    }
    notifyListeners();
  }

  void updateFindQuery(String query) {
    _findQuery = query;
    _matchOffsets = [];
    _currentMatchIdx = -1;
    final tab = activeTab;
    if (tab != null && query.isNotEmpty) {
      final lowerText = tab.controller.text.toLowerCase();
      final lowerQ = query.toLowerCase();
      int start = 0;
      while (true) {
        final idx = lowerText.indexOf(lowerQ, start);
        if (idx == -1) break;
        _matchOffsets.add(idx);
        start = idx + lowerQ.length;
      }
      if (_matchOffsets.isNotEmpty) {
        _currentMatchIdx = 0;
        _selectFindMatch(0);
      }
    }
    notifyListeners();
  }

  void nextMatch() {
    if (_matchOffsets.isEmpty) return;
    _currentMatchIdx = (_currentMatchIdx + 1) % _matchOffsets.length;
    _selectFindMatch(_currentMatchIdx);
    notifyListeners();
  }

  void prevMatch() {
    if (_matchOffsets.isEmpty) return;
    _currentMatchIdx =
        (_currentMatchIdx - 1 + _matchOffsets.length) % _matchOffsets.length;
    _selectFindMatch(_currentMatchIdx);
    notifyListeners();
  }

  void _selectFindMatch(int idx) {
    final tab = activeTab;
    if (tab == null || idx < 0 || idx >= _matchOffsets.length) return;
    final start = _matchOffsets[idx];
    tab.controller.selection = TextSelection(
      baseOffset: start,
      extentOffset: start + _findQuery.length,
    );
    _updateCursor(tab);
  }

  int replaceAllInFile(String replacement) {
    final tab = activeTab;
    if (tab == null || _findQuery.isEmpty) return 0;
    final count = _matchOffsets.length;
    if (count == 0) return 0;
    final updated = tab.controller.text.replaceAll(
      RegExp(RegExp.escape(_findQuery), caseSensitive: false),
      replacement,
    );
    tab.controller.text = updated;
    updateFindQuery(_findQuery);
    return count;
  }

  // --- Format JSON cleanly ---
  bool formatJsonActiveFile() {
    final tab = activeTab;
    if (tab == null) return false;
    try {
      final decoded = jsonDecode(tab.controller.text);
      tab.controller.text = const JsonEncoder.withIndent('  ').convert(decoded);
      return true;
    } catch (_) {
      return false;
    }
  }

  // --- Smart *cut ... *cut Replace or Delete ---
  void applySmartCutReplacement(SmartCutMatch match, String replacement) {
    final tab = activeTab;
    if (tab == null) return;
    final updated = SmartCutHelper.replaceMatch(
      tab.controller.text,
      match,
      replacement,
    );
    tab.controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(
        offset: (match.startMarkerIndex + replacement.length)
            .clamp(0, updated.length),
      ),
    );
  }

  // --- GitHub File Operations (Push, Create File/Folder, Rename, Delete) ---
  Future<void> pushActiveTab(String commitMessage) async {
    final tab = activeTab;
    if (tab == null) return;
    _isBusyAction = true;
    notifyListeners();

    try {
      final newSha = await service.pushFile(
        path: tab.path,
        content: tab.controller.text,
        commitMessage: commitMessage,
        sha: tab.sha,
      );
      tab.sha = newSha;
      tab.originalContent = tab.controller.text;
    } finally {
      _isBusyAction = false;
      notifyListeners();
    }
  }

  Future<void> createFileOrFolder({
    required String path,
    required String content,
    bool openAfter = true,
  }) async {
    final clean = path.trim().replaceFirst(RegExp(r'^/+'), '');
    if (clean.isEmpty) return;

    _isBusyAction = true;
    notifyListeners();

    try {
      final sha = await service.pushFile(
        path: clean,
        content: content,
        commitMessage: 'Create $clean via Virtual Office',
      );
      await loadTree();
      if (openAfter) {
        _createAndActivateTab(path: clean, sha: sha, content: content);
      }
    } finally {
      _isBusyAction = false;
      notifyListeners();
    }
  }

  Future<void> deleteNode(FileNodeModel node) async {
    if (node.isDirectory) return;
    _isBusyAction = true;
    notifyListeners();

    try {
      await service.deleteFile(path: node.path, sha: node.sha);
      final openIdx = _tabs.indexWhere((t) => t.path == node.path);
      if (openIdx != -1) closeTab(openIdx);
      await loadTree();
    } finally {
      _isBusyAction = false;
      notifyListeners();
    }
  }

  Future<void> renameNode(FileNodeModel node, String newPath) async {
    final cleanNew = newPath.trim().replaceFirst(RegExp(r'^/+'), '');
    if (cleanNew.isEmpty || cleanNew == node.path) return;
    _isBusyAction = true;
    notifyListeners();

    try {
      await service.renameFile(
        oldPath: node.path,
        oldSha: node.sha,
        newPath: cleanNew,
      );
      final openIdx = _tabs.indexWhere((t) => t.path == node.path);
      if (openIdx != -1) closeTab(openIdx);
      await loadTree();
    } finally {
      _isBusyAction = false;
      notifyListeners();
    }
  }

  // --- Pick & Upload Files (.txt, .json, .dart) or Merge Multiple .txt ---
  Future<List<({String name, String content})>> pickDeviceTextFiles({
    bool allowMultiple = true,
  }) async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: allowMultiple,
      type: FileType.any,
    );
    if (res == null) return [];

    final List<({String name, String content})> loaded = [];
    for (final pf in res.files) {
      if (pf.path != null) {
        final content = await File(pf.path!).readAsString();
        loaded.add((name: pf.name, content: content));
      }
    }
    return loaded;
  }

  @override
  void dispose() {
    for (final t in _tabs) {
      t.controller.dispose();
    }
    super.dispose();
  }
}