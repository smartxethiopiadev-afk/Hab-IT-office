import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/app_core.dart';
import '../../core/app_utils.dart';

// ============================================================================
// 1. MODELS (Workflow Run & Release Asset)
// ============================================================================

class WorkflowRunModel {
  final int id;
  final String name;
  final int runNumber;
  final String status;
  final String? conclusion;

  const WorkflowRunModel({
    required this.id,
    required this.name,
    required this.runNumber,
    required this.status,
    required this.conclusion,
  });

  factory WorkflowRunModel.fromJson(Map<String, dynamic> json) {
    return WorkflowRunModel(
      id: (json['id'] ?? 0) as int,
      name: (json['name'] ?? 'Workflow').toString(),
      runNumber: (json['run_number'] ?? 0) as int,
      status: (json['status'] ?? 'unknown').toString(),
      conclusion: json['conclusion']?.toString(),
    );
  }

  bool get isRunning => status == 'queued' || status == 'in_progress';
  bool get isSuccess => status == 'completed' && conclusion == 'success';
}

class ReleaseAssetModel {
  final int id;
  final String name;
  final String apiUrl;
  final int sizeBytes;

  const ReleaseAssetModel({
    required this.id,
    required this.name,
    required this.apiUrl,
    required this.sizeBytes,
  });

  factory ReleaseAssetModel.fromJson(Map<String, dynamic> json) {
    return ReleaseAssetModel(
      id: (json['id'] ?? 0) as int,
      name: (json['name'] ?? 'file').toString(),
      apiUrl: (json['url'] ?? '').toString(),
      sizeBytes: (json['size'] ?? 0) as int,
    );
  }

  bool get isApk => name.toLowerCase().endsWith('.apk');

  String get friendlyLabel {
    if (name.contains('arm64-v8a')) return 'Android APK (64-bit • Modern Phones)';
    if (name.contains('armeabi-v7a')) return 'Android APK (32-bit • Older Phones)';
    if (name.contains('x86_64')) return 'Android APK (x86_64 • Tablet/Emulator)';
    if (name.toLowerCase().endsWith('.zip')) return 'Windows Desktop (.exe inside ZIP)';
    return name;
  }

  String get formattedSize =>
      '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class ReleaseModel {
  final String tagName;
  final String name;
  final List<ReleaseAssetModel> assets;

  const ReleaseModel({
    required this.tagName,
    required this.name,
    required this.assets,
  });

  factory ReleaseModel.fromJson(Map<String, dynamic> json) {
    final list = (json['assets'] as List<dynamic>? ?? []);
    return ReleaseModel(
      tagName: (json['tag_name'] ?? '').toString(),
      name: (json['name'] ?? 'Release').toString(),
      assets: list
          .map((e) => ReleaseAssetModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

// ============================================================================
// 2. BUILD CONTROLLER
// ============================================================================

class BuildController extends ChangeNotifier {
  final String token;
  final String owner;
  final String repo;
  final String branch;
  late final GithubHttpClient _client;

  BuildController({
    required this.token,
    required this.owner,
    required this.repo,
    required this.branch,
  }) {
    _client = GithubHttpClient(token: token);
  }

  List<WorkflowRunModel> _runs = [];
  List<ReleaseModel> _releases = [];
  bool _isLoading = false;
  bool _isTriggering = false;
  String? _error;
  String _selectedTarget = 'all';

  final Map<int, double> _progress = {};
  final Map<int, String> _downloadedPaths = {};
  Timer? _pollTimer;

  List<WorkflowRunModel> get runs => _runs;
  List<ReleaseModel> get releases => _releases;
  bool get isLoading => _isLoading;
  bool get isTriggering => _isTriggering;
  String? get error => _error;
  String get selectedTarget => _selectedTarget;

  double? progressFor(int assetId) => _progress[assetId];
  String? downloadedPathFor(int assetId) => _downloadedPaths[assetId];

  void setTarget(String target) {
    _selectedTarget = target;
    notifyListeners();
  }

  Future<void> refreshAll({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final runsFuture = _client.get(
        'https://api.github.com/repos/$owner/$repo/actions/runs?per_page=10',
      );
      final relFuture = _client.get(
        'https://api.github.com/repos/$owner/$repo/releases?per_page=5',
      );

      final res = await Future.wait([runsFuture, relFuture]);
      final runList =
          ((res[0] as Map<String, dynamic>)['workflow_runs'] as List<dynamic>? ?? []);
      final relList = (res[1] as List<dynamic>);

      _runs = runList
          .map((e) => WorkflowRunModel.fromJson(e as Map<String, dynamic>))
          .toList();
      _releases = relList
          .map((e) => ReleaseModel.fromJson(e as Map<String, dynamic>))
          .toList();

      if (_runs.any((r) => r.isRunning)) {
        _startPolling();
      } else {
        _stopPolling();
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _startPolling() {
    if (_pollTimer?.isActive ?? false) return;
    _pollTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => refreshAll(silent: true),
    );
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<bool> triggerBuild() async {
    _isTriggering = true;
    _error = null;
    notifyListeners();

    try {
      await _client.post(
        'https://api.github.com/repos/$owner/$repo/actions/workflows/02_build_release.yml/dispatches',
        {
          'ref': branch,
          'inputs': {'target': _selectedTarget},
        },
      );
      await Future.delayed(const Duration(seconds: 2));
      await refreshAll(silent: true);
      _startPolling();
      return true;
    } catch (e) {
      _error = 'Failed to start build: $e';
      return false;
    } finally {
      _isTriggering = false;
      notifyListeners();
    }
  }

  Future<File?> downloadAsset(ReleaseAssetModel asset) async {
    _progress[asset.id] = 0.01;
    _error = null;
    notifyListeners();

    try {
      final req = http.Request('GET', Uri.parse(asset.apiUrl));
      req.headers['Authorization'] = 'Bearer $token';
      req.headers['Accept'] = 'application/octet-stream';
      req.headers['X-GitHub-Api-Version'] = '2022-11-28';

      final streamRes = await http.Client().send(req);
      if (streamRes.statusCode < 200 || streamRes.statusCode >= 300) {
        throw ApiException('Download failed', statusCode: streamRes.statusCode);
      }

      final dir = Platform.isWindows
          ? ((await getDownloadsDirectory()) ??
              await getApplicationDocumentsDirectory())
          : await getApplicationDocumentsDirectory();

      final file = File('${dir.path}${Platform.pathSeparator}${asset.name}');
      final sink = file.openWrite();
      final total = streamRes.contentLength ?? asset.sizeBytes;
      int received = 0;

      await for (final chunk in streamRes.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          _progress[asset.id] = (received / total).clamp(0.0, 1.0);
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();

      _progress.remove(asset.id);
      _downloadedPaths[asset.id] = file.path;
      notifyListeners();
      return file;
    } catch (e) {
      _progress.remove(asset.id);
      _error = 'Download failed: $e';
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }
}

// ============================================================================
// 3. BUILD CENTER SCREEN
// ============================================================================

class BuildCenterScreen extends StatefulWidget {
  final String token;
  final String owner;
  final String repo;
  final String branch;

  const BuildCenterScreen({
    super.key,
    required this.token,
    required this.owner,
    required this.repo,
    required this.branch,
  });

  @override
  State<BuildCenterScreen> createState() => _BuildCenterScreenState();
}

class _BuildCenterScreenState extends State<BuildCenterScreen> {
  late final BuildController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = BuildController(
      token: widget.token,
      owner: widget.owner,
      repo: widget.repo,
      branch: widget.branch,
    )..refreshAll();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _onTrigger() async {
    final ok = await _ctrl.triggerBuild();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            ok ? const Color(0xFF1A382B) : const Color(0xFF451A1A),
        content: Text(
          ok
              ? 'GitHub Actions build started! Tracking status below.'
              : (_ctrl.error ?? 'Failed to start build'),
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _onDownloadOrOpen(ReleaseAssetModel asset) async {
    final existing = _ctrl.downloadedPathFor(asset.id);
    if (existing != null && File(existing).existsSync()) {
      await OpenFilex.open(existing);
      return;
    }
    final file = await _ctrl.downloadAsset(asset);
    if (file != null && mounted) {
      await OpenFilex.open(file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    return Scaffold(
      backgroundColor: p.canvasBg,
      appBar: AppBar(
        backgroundColor: p.titleBarBg,
        title: const Row(
          children: [
            Icon(Icons.rocket_launch_rounded,
                color: VsCodeColors.successGreen, size: 20),
            SizedBox(width: 10),
            Text('Build & Release Center', style: TextStyle(fontSize: 16)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _ctrl.refreshAll,
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isDesktop ? 880 : 600),
              child: RefreshIndicator(
                onRefresh: _ctrl.refreshAll,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // 1. Trigger Build Card
                    _buildTriggerCard(p),
                    const SizedBox(height: 20),

                    if (_ctrl.error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: VsCodeColors.errorRed.withAlpha(25),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: VsCodeColors.errorRed.withAlpha(100)),
                        ),
                        child: Text(
                          _ctrl.error!,
                          style: const TextStyle(
                              color: VsCodeColors.errorRed, fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 2. Releases (3 APKs + Windows .zip)
                    _sectionTitle(p, Icons.download_for_offline_outlined,
                        'Available Releases (3 APKs & Windows)'),
                    const SizedBox(height: 10),
                    if (_ctrl.isLoading && _ctrl.releases.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(
                              color: VsCodeColors.accentBlue),
                        ),
                      )
                    else if (_ctrl.releases.isEmpty)
                      _emptyBox(
                          p, 'No releases yet. Tap "Start Build" above to create one.')
                    else
                      ..._ctrl.releases
                          .take(2)
                          .map((r) => _buildReleaseCard(p, r)),

                    const SizedBox(height: 20),

                    // 3. Recent Action Runs
                    _sectionTitle(
                        p, Icons.history_rounded, 'GitHub Actions History'),
                    const SizedBox(height: 10),
                    if (_ctrl.runs.isEmpty && !_ctrl.isLoading)
                      _emptyBox(p, 'No workflow runs found.')
                    else
                      ..._ctrl.runs.take(6).map((r) => _buildRunTile(p, r)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTriggerCard(IdePalette p) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VsCodeColors.accentBlue.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.build_circle_rounded,
                  color: VsCodeColors.accentBlue, size: 22),
              const SizedBox(width: 8),
              Text(
                'Manual Build Trigger',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textBright),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Choose what to build via GitHub Actions:',
            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _targetChip(p, 'All (3 APKs + Windows)', 'all'),
              _targetChip(p, 'Android (3 APKs)', 'android_only'),
              _targetChip(p, 'Windows (.exe)', 'windows_only'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _ctrl.isTriggering ? null : _onTrigger,
              icon: _ctrl.isTriggering
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.play_arrow_rounded, size: 22),
              label: Text(
                _ctrl.isTriggering ? 'Starting Build...' : 'Start Build Now',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _targetChip(IdePalette p, String label, String val) {
    final selected = _ctrl.selectedTarget == val;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: selected ? Colors.white : p.textPrimary,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      selected: selected,
      selectedColor: VsCodeColors.accentBlue,
      backgroundColor: p.inputBg,
      side: BorderSide(color: selected ? VsCodeColors.accentBlue : p.border),
      onSelected: (_) => _ctrl.setTarget(val),
    );
  }

  Widget _buildReleaseCard(IdePalette p, ReleaseModel rel) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: VsCodeColors.successGreen.withAlpha(35),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  rel.tagName,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: VsCodeColors.successGreen,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  rel.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.textBright),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...rel.assets.map((asset) {
            final progress = _ctrl.progressFor(asset.id);
            final savedPath = _ctrl.downloadedPathFor(asset.id);
            final isDone = savedPath != null && File(savedPath).existsSync();

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.editorBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        asset.isApk
                            ? Icons.android_rounded
                            : Icons.desktop_windows_rounded,
                        color: asset.isApk
                            ? VsCodeColors.successGreen
                            : VsCodeColors.accentBlue,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asset.friendlyLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: p.textBright,
                              ),
                            ),
                            Text(
                              '${asset.name} • ${asset.formattedSize}',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (progress == null)
                        ElevatedButton(
                          onPressed: () => _onDownloadOrOpen(asset),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDone
                                ? const Color(0xFF16A34A)
                                : VsCodeColors.accentBlue,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                          child: Text(
                            isDone
                                ? (asset.isApk ? 'Install' : 'Open')
                                : 'Download',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: p.inputBg,
                        color: VsCodeColors.successGreen,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRunTile(IdePalette p, WorkflowRunModel run) {
    final color = run.isRunning
        ? VsCodeColors.warningYellow
        : run.isSuccess
            ? VsCodeColors.successGreen
            : VsCodeColors.errorRed;

    final icon = run.isRunning
        ? Icons.autorenew_rounded
        : run.isSuccess
            ? Icons.check_circle_rounded
            : Icons.cancel_rounded;

    final label = run.isRunning
        ? 'Running...'
        : run.isSuccess
            ? 'Success'
            : 'Failed';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${run.name} (#${run.runNumber})',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.textBright),
                ),
                Text(label, style: TextStyle(fontSize: 11.5, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(IdePalette p, IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: VsCodeColors.accentBlue),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
              fontSize: 14, fontWeight: FontWeight.w700, color: p.textBright),
        ),
      ],
    );
  }

  Widget _emptyBox(IdePalette p, String msg) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Text(msg, style: TextStyle(fontSize: 12.5, color: p.textSecondary)),
    );
  }
}