import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:flutter_highlight/themes/vs2015.dart';
import 'package:highlight/highlight.dart' show Mode;
import 'package:highlight/languages/css.dart';
import 'package:highlight/languages/dart.dart';
import 'package:highlight/languages/javascript.dart';
import 'package:highlight/languages/json.dart';
import 'package:highlight/languages/markdown.dart';
import 'package:highlight/languages/xml.dart';
import 'package:highlight/languages/yaml.dart';
import 'app_core.dart';

class ResponsiveHelper {
  ResponsiveHelper._();
  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= 820;
  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < 820;
}

class Base64Converter {
  Base64Converter._();

  static String decode(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    return utf8.decode(base64Decode(clean));
  }

  static String encode(String plain) => base64Encode(utf8.encode(plain));
}

// ============================================================================
// FILE ICON MAPPER
// ============================================================================

class FileIconInfo {
  final IconData icon;
  final Color color;
  const FileIconInfo(this.icon, this.color);
}

class FileIconMapper {
  FileIconMapper._();

  static FileIconInfo forFile(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.dart')) {
      return const FileIconInfo(Icons.code_rounded, Color(0xFF38BDF8));
    } else if (lower.endsWith('.html') || lower.endsWith('.xml')) {
      return const FileIconInfo(Icons.code_off_rounded, Color(0xFFF97316));
    } else if (lower.endsWith('.css')) {
      return const FileIconInfo(Icons.tag_rounded, Color(0xFFA78BFA));
    } else if (lower.endsWith('.js') || lower.endsWith('.ts')) {
      return const FileIconInfo(Icons.javascript_rounded, Color(0xFFFACC15));
    } else if (lower.endsWith('.json')) {
      return const FileIconInfo(Icons.data_object_rounded, Color(0xFFEAB308));
    } else if (lower.endsWith('.yaml') || lower.endsWith('.yml')) {
      return const FileIconInfo(Icons.tune_rounded, Color(0xFFFB7185));
    } else if (lower.endsWith('.md') || lower.endsWith('.txt')) {
      return const FileIconInfo(Icons.article_outlined, Color(0xFF60A5FA));
    } else if (lower.endsWith('.png') || lower.endsWith('.jpg')) {
      return const FileIconInfo(Icons.image_outlined, Color(0xFFC084FC));
    }
    return const FileIconInfo(Icons.insert_drive_file_outlined, Color(0xFF94A3B8));
  }
}

// ============================================================================
// SYNTAX HIGHLIGHTING HELPER (Dark + White Light Mode)
// ============================================================================

class SyntaxHelper {
  SyntaxHelper._();

  static Mode detectLanguage(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.dart')) return dart;
    if (lower.endsWith('.yaml') || lower.endsWith('.yml')) return yaml;
    if (lower.endsWith('.json')) return json;
    if (lower.endsWith('.md')) return markdown;
    if (lower.endsWith('.html') || lower.endsWith('.xml')) return xml;
    if (lower.endsWith('.js')) return javascript;
    if (lower.endsWith('.css')) return css;
    return dart;
  }

  static String languageLabel(String path) {
    final ext = path.split('.').last.toUpperCase();
    return ext.isEmpty || ext == path.toUpperCase() ? 'TEXT' : ext;
  }

  static Map<String, TextStyle> themeFor(IdePalette palette) {
    if (palette.isDark) {
      final map = Map<String, TextStyle>.from(vs2015Theme);
      map['root'] = TextStyle(
        backgroundColor: palette.editorBg,
        color: palette.textPrimary,
      );
      return map;
    } else {
      final map = Map<String, TextStyle>.from(githubTheme);
      map['root'] = TextStyle(
        backgroundColor: palette.editorBg,
        color: palette.textPrimary,
      );
      return map;
    }
  }
}

// ============================================================================
// CODE SECTION OUTLINE PARSER (Jump straight to classes, widgets, sections)
// ============================================================================

class CodeSectionItem {
  final String title;
  final int lineNumber;
  final int charOffset;
  final String kind; // 'class', 'method', 'section'

  const CodeSectionItem({
    required this.title,
    required this.lineNumber,
    required this.charOffset,
    required this.kind,
  });
}

class CodeOutlineParser {
  CodeOutlineParser._();

  static List<CodeSectionItem> parse(String content) {
    final List<CodeSectionItem> items = [];
    final lines = content.split('\n');
    int offset = 0;

    final classReg = RegExp(r'^\s*(abstract\s+)?class\s+([A-Za-z0-9_]+)');
    final fnReg = RegExp(
      r'^\s*(Future<[^>]+>|Widget|void|String|bool|int|double|function)\s+([A-Za-z0-9_]+)\s*\(',
    );
    final sectionReg = RegExp(r'^\s*//\s*=+\s*(.+)');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final classMatch = classReg.firstMatch(line);
      if (classMatch != null) {
        items.add(CodeSectionItem(
          title: classMatch.group(2)!,
          lineNumber: i + 1,
          charOffset: offset,
          kind: 'class',
        ));
      } else {
        final sectionMatch = sectionReg.firstMatch(line);
        if (sectionMatch != null) {
          items.add(CodeSectionItem(
            title: sectionMatch.group(1)!.replaceAll('=', '').trim(),
            lineNumber: i + 1,
            charOffset: offset,
            kind: 'section',
          ));
        } else {
          final fnMatch = fnReg.firstMatch(line);
          if (fnMatch != null) {
            items.add(CodeSectionItem(
              title: '${fnMatch.group(2)}()',
              lineNumber: i + 1,
              charOffset: offset,
              kind: 'method',
            ));
          }
        }
      }
      offset += line.length + 1;
    }
    return items;
  }
}

// ============================================================================
// SMART *cut ... *cut MARKER ENGINE (Select ሳያደርጉ Replace / Cut / Delete)
// ============================================================================

class SmartCutMatch {
  final int startMarkerIndex;
  final int endMarkerIndex;
  final int blockEndIndex;
  final String extractedCode;

  const SmartCutMatch({
    required this.startMarkerIndex,
    required this.endMarkerIndex,
    required this.blockEndIndex,
    required this.extractedCode,
  });
}

class SmartCutHelper {
  SmartCutHelper._();
  static const String marker = '*cut';

  static SmartCutMatch? findMarkers(String text) {
    final first = text.indexOf(marker);
    if (first == -1) return null;

    final second = text.indexOf(marker, first + marker.length);
    if (second == -1) return null;

    final extracted = text.substring(first + marker.length, second).trim();
    return SmartCutMatch(
      startMarkerIndex: first,
      endMarkerIndex: second,
      blockEndIndex: second + marker.length,
      extractedCode: extracted,
    );
  }

  static String replaceMatch(
    String fullText,
    SmartCutMatch match,
    String replacement,
  ) {
    return fullText.replaceRange(
      match.startMarkerIndex,
      match.blockEndIndex,
      replacement,
    );
  }

  static String deleteMatch(String fullText, SmartCutMatch match) {
    return fullText.replaceRange(match.startMarkerIndex, match.blockEndIndex, '');
  }
}