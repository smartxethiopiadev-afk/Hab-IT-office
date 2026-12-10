import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/app_core.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/screens/pin_lock_screen.dart';
import 'features/auth/screens/repo_picker_screen.dart';
import 'features/auth/screens/token_setup_screen.dart';
import 'features/builds/build_center_screen.dart';
import 'features/ide/screens/ide_workspace_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VirtualOfficeApp());
}

class VirtualOfficeApp extends StatefulWidget {
  const VirtualOfficeApp({super.key});

  @override
  State<VirtualOfficeApp> createState() => _VirtualOfficeAppState();
}

class _VirtualOfficeAppState extends State<VirtualOfficeApp> {
  final AuthController _auth = AuthController();
  final ThemeController _theme = ThemeController();

  @override
  void initState() {
    super.initState();
    _theme.loadSavedTheme();
    _auth.initialize();
  }

  @override
  void dispose() {
    _auth.dispose();
    _theme.dispose();
    super.dispose();
  }

  void _syncSystemBars(bool isDark) {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor:
            isDark ? IdePalette.dark.titleBarBg : IdePalette.light.titleBarBg,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor:
            isDark ? IdePalette.dark.canvasBg : IdePalette.light.canvasBg,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_auth, _theme]),
      builder: (context, _) {
        _syncSystemBars(_theme.isDark);

        return MaterialApp(
          title: 'Virtual Office',
          debugShowCheckedModeBanner: false,
          themeMode: _theme.themeMode,
          theme: AppTheme.build(IdePalette.light),
          darkTheme: AppTheme.build(IdePalette.dark),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: _buildScreen(),
          ),
        );
      },
    );
  }

  Widget _buildScreen() {
    switch (_auth.state) {
      case AuthFlowState.loading:
        return const Scaffold(
          key: ValueKey('loading'),
          body: Center(
            child: CircularProgressIndicator(color: VsCodeColors.accentBlue),
          ),
        );

      case AuthFlowState.needsSetup:
        return TokenSetupScreen(
          key: const ValueKey('setup'),
          controller: _auth,
          themeController: _theme,
        );

      case AuthFlowState.locked:
        return PinLockScreen(
          key: const ValueKey('lock'),
          controller: _auth,
          themeController: _theme,
        );

      case AuthFlowState.pickRepo:
        return RepoPickerScreen(
          key: const ValueKey('picker'),
          controller: _auth,
          themeController: _theme,
        );

      case AuthFlowState.authenticated:
        final repo = _auth.activeRepo!;
        final token = _auth.token!;
        final owner = repo['owner']!;
        final repoName = repo['repo']!;
        final branch = repo['branch']!;

        return Builder(
          key: ValueKey('ide-$owner/$repoName'),
          builder: (navCtx) => IdeWorkspaceScreen(
            token: token,
            owner: owner,
            repo: repoName,
            branch: branch,
            themeController: _theme,
            onSwitchRepo: _auth.openRepoSwitcher,
            onLockApp: _auth.lockApp,
            onOpenBuilds: () {
              Navigator.of(navCtx).push(
                MaterialPageRoute(
                  builder: (_) => BuildCenterScreen(
                    token: token,
                    owner: owner,
                    repo: repoName,
                    branch: branch,
                  ),
                ),
              );
            },
          ),
        );
    }
  }
}