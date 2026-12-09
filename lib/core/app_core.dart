import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

// ============================================================================
// 1. IDE THEME PALETTE (Dark+ & Crisp White Light+ Mode)
// ============================================================================

class IdePalette {
  final bool isDark;
  final Color canvasBg;
  final Color editorBg;
  final Color sidebarBg;
  final Color cardBg;
  final Color titleBarBg;
  final Color inputBg;
  final Color border;
  final Color activeItemBg;
  final Color textBright;
  final Color textPrimary;
  final Color textSecondary;

  const IdePalette({
    required this.isDark,
    required this.canvasBg,
    required this.editorBg,
    required this.sidebarBg,
    required this.cardBg,
    required this.titleBarBg,
    required this.inputBg,
    required this.border,
    required this.activeItemBg,
    required this.textBright,
    required this.textPrimary,
    required this.textSecondary,
  });

  // Spck / VS Code Dark Slate-Navy Palette
  static const IdePalette dark = IdePalette(
    isDark: true,
    canvasBg: Color(0xFF0F111A),
    editorBg: Color(0xFF161922),
    sidebarBg: Color(0xFF1B1F2A),
    cardBg: Color(0xFF1E222D),
    titleBarBg: Color(0xFF1B1F2A),
    inputBg: Color(0xFF252A38),
    border: Color(0xFF2D3343),
    activeItemBg: Color(0xFF2A3248),
    textBright: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFE2E8F0),
    textSecondary: Color(0xFF94A3B8),
  );

  // Crisp White Light+ Mode Palette
  static const IdePalette light = IdePalette(
    isDark: false,
    canvasBg: Color(0xFFF1F5F9),
    editorBg: Color(0xFFFFFFFF),
    sidebarBg: Color(0xFFF8FAFC),
    cardBg: Color(0xFFFFFFFF),
    titleBarBg: Color(0xFFF8FAFC),
    inputBg: Color(0xFFE2E8F0),
    border: Color(0xFFCBD5E1),
    activeItemBg: Color(0xFFDBEAFE),
    textBright: Color(0xFF0F172A),
    textPrimary: Color(0xFF1E293B),
    textSecondary: Color(0xFF64748B),
  );
}

class VsCodeColors {
  VsCodeColors._();
  static const Color accentBlue = Color(0xFF007ACC);
  static const Color accentCyan = Color(0xFF38BDF8);
  static const Color successGreen = Color(0xFF22C55E);
  static const Color mintGreen = Color(0xFF4EC9B0);
  static const Color warningYellow = Color(0xFFF59E0B);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color modifiedOrange = Color(0xFFF59E0B);

  static IdePalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? IdePalette.dark
        : IdePalette.light;
  }
}

class ThemeController extends ChangeNotifier {
  final SecureVault _vault = SecureVault();
  ThemeMode _themeMode = ThemeMode.dark;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> loadSavedTheme() async {
    final saved = await _vault.getThemeMode();
    if (saved == 'light') {
      _themeMode = ThemeMode.light;
      notifyListeners();
    }
  }

  Future<void> toggleTheme() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await _vault.saveThemeMode(_themeMode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData build(IdePalette p) {
    return ThemeData(
      useMaterial3: true,
      brightness: p.isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: p.canvasBg,
      primaryColor: VsCodeColors.accentBlue,
      colorScheme: ColorScheme(
        brightness: p.isDark ? Brightness.dark : Brightness.light,
        primary: VsCodeColors.accentBlue,
        onPrimary: Colors.white,
        secondary: VsCodeColors.mintGreen,
        onSecondary: Colors.white,
        error: VsCodeColors.errorRed,
        onError: Colors.white,
        surface: p.cardBg,
        onSurface: p.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.titleBarBg,
        foregroundColor: p.textBright,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: VsCodeColors.accentBlue, width: 1.6),
        ),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: p.textSecondary.withAlpha(160), fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: VsCodeColors.accentBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. SECURITY & SECURE STORAGE
// ============================================================================

class StorageKeys {
  StorageKeys._();
  static const String pinHash = 'vo_v3_pin_hash';
  static const String encryptedToken = 'vo_v3_encrypted_token';
  static const String selectedOwner = 'vo_v3_owner';
  static const String selectedRepo = 'vo_v3_repo';
  static const String selectedBranch = 'vo_v3_branch';
  static const String themeMode = 'vo_v3_theme';
}

class PinHasher {
  PinHasher._();
  static const String _salt = 'virtual_office_v3_pin_salt';

  static String hashPin(String pin) =>
      sha256.convert(utf8.encode('$pin:$_salt')).toString();

  static bool verifyPin(String inputPin, String storedHash) =>
      hashPin(inputPin) == storedHash;
}

class TokenCipher {
  TokenCipher._();
  static const String _salt = 'virtual_office_v3_aes_salt';

  static enc.Key _deriveKey(String pin) {
    final digest = sha256.convert(utf8.encode('$pin:$_salt'));
    return enc.Key(Uint8List.fromList(digest.bytes));
  }

  static String encryptToken(String plainToken, String pin) {
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(_deriveKey(pin)));
    return '${iv.base64}:${encrypter.encrypt(plainToken, iv: iv).base64}';
  }

  static String decryptToken(String cipherText, String pin) {
    final parts = cipherText.split(':');
    if (parts.length != 2) throw const FormatException('Invalid token cipher');
    final iv = enc.IV.fromBase64(parts[0]);
    final encrypter = enc.Encrypter(enc.AES(_deriveKey(pin)));
    return encrypter.decrypt64(parts[1], iv: iv);
  }
}

class SecureVault {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<bool> hasAuthSetup() async {
    final hash = await _storage.read(key: StorageKeys.pinHash);
    final token = await _storage.read(key: StorageKeys.encryptedToken);
    return hash != null && token != null;
  }

  Future<void> saveAuth({
    required String pinHash,
    required String encryptedToken,
  }) async {
    await _storage.write(key: StorageKeys.pinHash, value: pinHash);
    await _storage.write(key: StorageKeys.encryptedToken, value: encryptedToken);
  }

  Future<String?> getPinHash() => _storage.read(key: StorageKeys.pinHash);
  Future<String?> getEncryptedToken() =>
      _storage.read(key: StorageKeys.encryptedToken);

  Future<void> saveSelectedRepo({
    required String owner,
    required String repo,
    required String branch,
  }) async {
    await _storage.write(key: StorageKeys.selectedOwner, value: owner);
    await _storage.write(key: StorageKeys.selectedRepo, value: repo);
    await _storage.write(key: StorageKeys.selectedBranch, value: branch);
  }

  Future<Map<String, String>?> getSelectedRepo() async {
    final owner = await _storage.read(key: StorageKeys.selectedOwner);
    final repo = await _storage.read(key: StorageKeys.selectedRepo);
    final branch = await _storage.read(key: StorageKeys.selectedBranch);
    if (owner == null || repo == null || branch == null) return null;
    return {'owner': owner, 'repo': repo, 'branch': branch};
  }

  Future<void> saveThemeMode(String mode) =>
      _storage.write(key: StorageKeys.themeMode, value: mode);

  Future<String?> getThemeMode() => _storage.read(key: StorageKeys.themeMode);

  Future<void> clearAll() => _storage.deleteAll();
}

// ============================================================================
// 3. GITHUB HTTP CLIENT (GET, POST, PUT, DELETE)
// ============================================================================

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() =>
      statusCode != null ? 'Error $statusCode: $message' : message;
}

class GithubHttpClient {
  final String token;
  final http.Client _client;

  GithubHttpClient({required this.token, http.Client? client})
      : _client = client ?? http.Client();

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
      };

  Future<dynamic> get(String url) async {
    final res = await _client.get(Uri.parse(url), headers: _headers);
    return _handle(res);
  }

  Future<dynamic> post(String url, Map<String, dynamic> body) async {
    final res = await _client.post(
      Uri.parse(url),
      headers: _headers,
      body: jsonEncode(body),
    );
    return _handle(res);
  }

  Future<dynamic> put(String url, Map<String, dynamic> body) async {
    final res = await _client.put(
      Uri.parse(url),
      headers: _headers,
      body: jsonEncode(body),
    );
    return _handle(res);
  }

  Future<dynamic> delete(String url, Map<String, dynamic> body) async {
    final res = await _client.delete(
      Uri.parse(url),
      headers: _headers,
      body: jsonEncode(body),
    );
    return _handle(res);
  }

  dynamic _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    String msg = 'Request failed';
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['message'] != null) {
        msg = decoded['message'].toString();
      }
    } catch (_) {}
    throw ApiException(msg, statusCode: res.statusCode);
  }
}