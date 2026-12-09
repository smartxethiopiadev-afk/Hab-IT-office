import 'package:flutter/material.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/dracula.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:flutter_highlight/themes/monokai-sublime.dart';
import 'package:flutter_highlight/themes/vs2015.dart';
import '../../../core/app_core.dart';

class FileNodeModel {
  final String name;
  final String path;
  final String sha;
  final bool isDirectory;
  final List<FileNodeModel> children;

  FileNodeModel({
    required this.name,
    required this.path,
    required this.sha,
    required this.isDirectory,
    List<FileNodeModel>? children,
  }) : children = children ?? [];
}

class OpenTabModel {
  final String path;
  final String name;
  String sha;
  String originalContent;
  final CodeController controller;
  int cursorLine;
  int cursorColumn;

  // Undo / Redo History Stacks
  final List<String> undoStack = [];
  final List<String> redoStack = [];
  bool isInternalEdit = false;

  OpenTabModel({
    required this.path,
    required this.name,
    required this.sha,
    required this.originalContent,
    required this.controller,
    this.cursorLine = 1,
    this.cursorColumn = 1,
  }) {
    undoStack.add(originalContent);
  }

  bool get isDirty => controller.text != originalContent;
  bool get canUndo => undoStack.length > 1;
  bool get canRedo => redoStack.isNotEmpty;
}

class CodeColorPreset {
  final String id;
  final String name;
  final Color previewBg;
  final Color previewAccent;
  final Map<String, TextStyle> themeMap;

  const CodeColorPreset({
    required this.id,
    required this.name,
    required this.previewBg,
    required this.previewAccent,
    required this.themeMap,
  });

  static final List<CodeColorPreset> presets = [
    CodeColorPreset(
      id: 'vscode_dark',
      name: 'VS Code Dark+',
      previewBg: const Color(0xFF1E1E1E),
      previewAccent: const Color(0xFF569CD6),
      themeMap: vs2015Theme,
    ),
    CodeColorPreset(
      id: 'monokai',
      name: 'Monokai Vivid',
      previewBg: const Color(0xFF23241F),
      previewAccent: const Color(0xFFF92672),
      themeMap: monokaiSublimeTheme,
    ),
    CodeColorPreset(
      id: 'dracula',
      name: 'Dracula Neon',
      previewBg: const Color(0xFF282A36),
      previewAccent: const Color(0xFFBD93F9),
      themeMap: draculaTheme,
    ),
    CodeColorPreset(
      id: 'atom_dark',
      name: 'Atom One Dark',
      previewBg: const Color(0xFF282C34),
      previewAccent: const Color(0xFF61AFEF),
      themeMap: atomOneDarkTheme,
    ),
    CodeColorPreset(
      id: 'github_light',
      name: 'Crisp White Light',
      previewBg: const Color(0xFFFFFFFF),
      previewAccent: const Color(0xFF0366D6),
      themeMap: githubTheme,
    ),
  ];

  Map<String, TextStyle> resolvedStyles(IdePalette palette) {
    final map = Map<String, TextStyle>.from(themeMap);
    // Keep editor root aligned with chosen preset or light palette
    final bg = palette.isDark ? previewBg : const Color(0xFFFFFFFF);
    final baseTheme = palette.isDark ? map : Map<String, TextStyle>.from(githubTheme);
    baseTheme['root'] = TextStyle(
      backgroundColor: bg,
      color: palette.isDark
          ? (themeMap['root']?.color ?? palette.textPrimary)
          : const Color(0xFF1E293B),
    );
    return baseTheme;
  }
}