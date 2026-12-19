import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/splash_screen.dart';
import 'services/offline_manager.dart';
import 'services/analytics_service.dart';
import 'services/session_guard.dart';
import 'services/entrance_exam_service.dart';
import 'services/feedback_service.dart';
import 'services/supabase_failover_service.dart';

void main() {
  runZonedGuarded<Future<void>>(() async {
    // 1. Ensure widget bindings are safely initialized at the very beginning inside the zone
    WidgetsFlutterBinding.ensureInitialized();

    // Edge-to-edge (Android 15+ / targetSdk 35+): handled by Flutter, no
    // deprecated window APIs needed on the native side.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    // 2. Error reporting
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('[FlutterError] Uncaught Flutter Framework Error: ${details.exception}');
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('[PlatformDispatcher] Uncaught Async Platform Error: $error\n$stack');
      return true;
    };

    // 3. Custom ErrorWidget builder to present a structured, copyable error UI instead of gray/white screens
    ErrorWidget.builder = (FlutterErrorDetails details) {
      return GlobalCustomErrorWidget(details: details);
    };

    // 4. Load fast local preferences
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 2));
    } catch (e, stack) {
      debugPrint('[SharedPreferences] Local cache init notice: $e\n$stack');
    }

    try {
      GoogleFonts.config.allowRuntimeFetching = true;
    } catch (e) {
      debugPrint('[GoogleFonts] Runtime fetch notice: $e');
    }

    // 5. Launch Flutter application UI immediately
    runApp(EthioConceptCenterApp(prefs: prefs));

    // 6. Non-blocking background initialization of secondary services
    _initServicesBackground();
  }, (Object error, StackTrace stack) {
    debugPrint('[runZonedGuarded] Uncaught Async Exception: $error');
    debugPrint(stack.toString());
  });
}

/// A developer-friendly fallback UI displayed whenever a rendering crash or unhandled UI error occurs.
class GlobalCustomErrorWidget extends StatefulWidget {
  final FlutterErrorDetails details;
  const GlobalCustomErrorWidget({super.key, required this.details});

  @override
  State<GlobalCustomErrorWidget> createState() => _GlobalCustomErrorWidgetState();
}

class _GlobalCustomErrorWidgetState extends State<GlobalCustomErrorWidget> {
  bool _copied = false;

  void _copyToClipboard(BuildContext context) {
    final String errorLog = "EXCEPTION:\n${widget.details.exceptionAsString()}\n\nSTACK TRACE:\n${widget.details.stack.toString()}";
    Clipboard.setData(ClipboardData(text: errorLog));
    setState(() {
      _copied = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text("Error details copied to clipboard"),
          ],
        ),
        duration: Duration(seconds: 3),
        backgroundColor: Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String exceptionString = widget.details.exceptionAsString();
    final String stackTraceString = widget.details.stack?.toString() ?? 'No stack trace available.';

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F172A),
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1E293B),
          elevation: 0,
          leading: const Padding(
            padding: EdgeInsets.all(12.0),
            child: Icon(Icons.bug_report_rounded, color: Color(0xFFEF4444)),
          ),
          title: const Text(
            "Application Error Encountered",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
          ),
          actions: [
            Builder(
              builder: (ctx) => IconButton(
                icon: Icon(
                  _copied ? Icons.check_circle_rounded : Icons.copy_rounded,
                  color: _copied ? const Color(0xFF10B981) : Colors.white70,
                ),
                tooltip: "Copy Error",
                onPressed: () => _copyToClipboard(ctx),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Warning Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0x66EF4444), width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: const BoxDecoration(
                          color: Color(0x26EF4444),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "UI Rendering Exception Caught",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            SizedBox(height: 4),
                            Text(
                              "The exact details below describe what went wrong during runtime.",
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "EXCEPTION MESSAGE",
                  style: TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 120),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF020617),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      exceptionString,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Color(0xFFF87171),
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "STACK TRACE",
                  style: TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF020617),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        stackTraceString,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: Color(0xFFCBD5E1),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (ctx) => SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _copyToClipboard(ctx),
                      icon: Icon(_copied ? Icons.check_circle_rounded : Icons.copy_rounded, size: 18),
                      label: Text(_copied ? "Copied to Clipboard" : "Copy Error Details"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00BFFF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


Future<void> _initServicesBackground() async {
  // Initialize offline manager locally
  try {
    await OfflineManager.init();
  } catch (e) {
    debugPrint('[OfflineManager] Local init notice: $e');
  }

  // Initialize Primary Supabase client (with Failover backup support)
  try {
    await SupabaseFailoverService.initializePrimary();
  } catch (e) {
    debugPrint('[Supabase] Background init notice: $e');
  }

  // Start automatic offline-to-online sync listener
  try {
    OfflineManager.onOnlineReconnectCallback = () {
      EntranceExamService.syncPendingScoresOnline();
      FeedbackService.getSubmittedItems();
    };
    OfflineManager.startAutoSyncListener();
  } catch (e) {
    debugPrint('[OfflineManager] AutoSync init notice: $e');
  }

  // Single startup session & package check (Zero Polling!)
  try {
    unawaited(SessionGuard.checkActiveSessionSilently());
  } catch (e) {
    debugPrint('[SessionGuard] Init notice: $e');
  }
}


class AppStateProvider extends InheritedWidget {
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLanguage;

  const AppStateProvider({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.onToggleTheme,
    required this.onToggleLanguage,
    required super.child,
  });

  static AppStateProvider of(BuildContext context) {
    final AppStateProvider? result = context.dependOnInheritedWidgetOfExactType<AppStateProvider>();
    assert(result != null, 'No AppStateProvider found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(AppStateProvider oldWidget) {
    return oldWidget.isDarkMode != isDarkMode || oldWidget.languageCode != languageCode;
  }
}

class EthioConceptCenterApp extends StatefulWidget {
  final SharedPreferences? prefs;
  const EthioConceptCenterApp({super.key, this.prefs});

  @override
  State<EthioConceptCenterApp> createState() => _EthioConceptCenterAppState();
}

class _EthioConceptCenterAppState extends State<EthioConceptCenterApp> {
  late bool _isDarkMode;
  late String _languageCode; // 'en' or 'am' (Amharic)

  @override
  void initState() {
    super.initState();
    _isDarkMode = widget.prefs?.getBool('isDarkMode') ?? false;
    _languageCode = widget.prefs?.getString('languageCode') ?? 'en';
  }

  void toggleTheme() async {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    if (widget.prefs != null) {
      await widget.prefs!.setBool('isDarkMode', _isDarkMode);
    }
    AnalyticsService.logThemeChanged(_isDarkMode);
  }

  void toggleLanguage() async {
    setState(() {
      _languageCode = _languageCode == 'en' ? 'am' : 'en';
    });
    if (widget.prefs != null) {
      await widget.prefs!.setString('languageCode', _languageCode);
    }
    AnalyticsService.logLanguageChanged(_languageCode);
  }

  @override
  Widget build(BuildContext context) {
    return AppStateProvider(
      isDarkMode: _isDarkMode,
      languageCode: _languageCode,
      onToggleTheme: toggleTheme,
      onToggleLanguage: toggleLanguage,
      child: MaterialApp(
        navigatorKey: SessionGuard.navigatorKey,
        title: 'Grade 9-12 Learning App',
        debugShowCheckedModeBanner: false,
        builder: (BuildContext context, Widget? child) {
          // ignore: deprecated_member_use
          return MaterialUiCompatibilityBridge(
            child: child ?? const SizedBox.shrink(),
          );
        },
        
        // Modern palette for light & dark modes with transparent splash/highlight to eliminate ugly dark touch overlays
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          buttonTheme: const ButtonThemeData(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            focusColor: Colors.transparent,
            hoverColor: Colors.transparent,
          ),
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF00BFFF),
            surface: Color(0xFFF1F5F9),
            onPrimary: Colors.white,
            onSurface: Color(0xFF1E2843),
          ),
          iconButtonTheme: IconButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.12);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.06);
                }
                return Colors.transparent;
              }),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.12);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.06);
                }
                return Colors.transparent;
              }),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return Colors.white.withValues(alpha: 0.18);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return Colors.white.withValues(alpha: 0.10);
                }
                return Colors.transparent;
              }),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.12);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.06);
                }
                return Colors.transparent;
              }),
            ),
          ),
          tabBarTheme: const TabBarThemeData(
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStatePropertyAll(Colors.transparent),
          ),
          cardTheme: const CardThemeData(
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
          ),
          textTheme: const TextTheme(
            titleLarge: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00BFFF)),
            bodyLarge: TextStyle(color: Color(0xFF42526E)),
          ),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          buttonTheme: const ButtonThemeData(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            focusColor: Colors.transparent,
            hoverColor: Colors.transparent,
          ),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF00BFFF),
            surface: Color(0xFF0F172A),
            onPrimary: Color(0xFF0F172A),
            onSurface: Color(0xFFFAFAFA),
          ),
          iconButtonTheme: IconButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.15);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.15);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return Colors.white.withValues(alpha: 0.20);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return Colors.white.withValues(alpha: 0.10);
                }
                return Colors.transparent;
              }),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: ButtonStyle(
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.15);
                }
                if (states.contains(WidgetState.hovered) || states.contains(WidgetState.focused)) {
                  return const Color(0xFF00BFFF).withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
            ),
          ),
          tabBarTheme: const TabBarThemeData(
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStatePropertyAll(Colors.transparent),
          ),
          cardTheme: const CardThemeData(
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
          ),
          textTheme: const TextTheme(
            titleLarge: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            bodyLarge: TextStyle(color: Color(0xFF94A3B8)),
          ),
        ),
        themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
        
        // Automated screen navigation observer for Google Analytics
        navigatorObservers: [
          AnalyticsService.observer,
        ],
        
        // Launch splash screen with named route settings for automated GA screen capture
        home: SplashScreen(
          isDarkMode: _isDarkMode,
          languageCode: _languageCode,
          onToggleTheme: toggleTheme,
          onToggleLanguage: toggleLanguage,
        ),
      ),
    );
  }
}
