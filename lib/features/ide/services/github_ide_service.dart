import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../../core/app_core.dart';
import '../../../core/app_utils.dart';
import '../models/ide_models.dart';

class GithubIdeService {
  final String token;
  final String owner;
  final String repo;
  final String branch;
  late final GithubHttpClient _client;

  GithubIdeService({
    required this.token,
    required this.owner,
    required this.repo,
    required this.branch,
  }) {
    _client = GithubHttpClient(token: token);
  }

  String _contentUrl(String path, {bool withRef = false}) {
    final clean = path.startsWith('/') ? path.substring(1) : path;
    final ref = withRef ? '?ref=$branch' : '';
    return 'https://api.github.com/repos/$owner/$repo/contents/$clean$ref';
  }

  Future<List<FileNodeModel>> fetchFileTree() async {
    final url =
        'https://api.github.com/repos/$owner/$repo/git/trees/$branch?recursive=1';
    final data = await _client.get(url) as Map<String, dynamic>;
    final raw = (data['tree'] as List<dynamic>? ?? []);
    return _buildHierarchy(raw);
  }

  List<FileNodeModel> _buildHierarchy(List<dynamic> flatItems) {
    final Map<String, FileNodeModel> folderMap = {};
    final List<FileNodeModel> roots = [];

    final sorted = List<Map<String, dynamic>>.from(
      flatItems.whereType<Map<String, dynamic>>(),
    )..sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));

    for (final item in sorted) {
      final path = item['path'] as String;
      final type = item['type'] as String;
      final sha = (item['sha'] ?? '').toString();
      final parts = path.split('/');

      final node = FileNodeModel(
        name: parts.last,
        path: path,
        sha: sha,
        isDirectory: type == 'tree',
      );

      if (node.isDirectory) folderMap[path] = node;

      if (parts.length == 1) {
        roots.add(node);
      } else {
        final parentPath = parts.sublist(0, parts.length - 1).join('/');
        final parent = folderMap[parentPath];
        if (parent != null) {
          parent.children.add(node);
        } else {
          roots.add(node);
        }
      }
    }

    _sortTree(roots);
    return roots;
  }

  void _sortTree(List<FileNodeModel> nodes) {
    nodes.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    for (final n in nodes) {
      if (n.isDirectory && n.children.isNotEmpty) _sortTree(n.children);
    }
  }

  Future<({String content, String sha})> readFile(String path) async {
    final data =
        await _client.get(_contentUrl(path, withRef: true)) as Map<String, dynamic>;
    final raw = (data['content'] ?? '').toString();
    final content = raw.isEmpty ? '' : Base64Converter.decode(raw);
    return (content: content, sha: (data['sha'] ?? '').toString());
  }

  Future<String> pushFile({
    required String path,
    required String content,
    required String commitMessage,
    String? sha,
  }) async {
    final body = <String, dynamic>{
      'message': commitMessage,
      'content': Base64Converter.encode(content),
      'branch': branch,
    };
    if (sha != null && sha.isNotEmpty) body['sha'] = sha;

    final res = await _client.put(_contentUrl(path), body) as Map<String, dynamic>;
    final contentObj = res['content'] as Map<String, dynamic>?;
    return (contentObj?['sha'] ?? sha ?? '').toString();
  }

  Future<void> deleteFile({
    required String path,
    required String sha,
    String? message,
  }) async {
    await _client.delete(_contentUrl(path), {
      'message': message ?? 'Delete $path via Virtual Office',
      'sha': sha,
      'branch': branch,
    });
  }

  Future<void> renameFile({
    required String oldPath,
    required String oldSha,
    required String newPath,
  }) async {
    final fileData = await readFile(oldPath);
    await pushFile(
      path: newPath,
      content: fileData.content,
      commitMessage: 'Rename $oldPath -> $newPath',
    );
    await deleteFile(
      path: oldPath,
      sha: oldSha,
      message: 'Remove old $oldPath after rename',
    );
  }

  Future<File> downloadSingleFile(String path) async {
    final data = await readFile(path);
    final dir = await _saveDirectory();
    final fileName = path.split('/').last;
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    return file.writeAsString(data.content);
  }

  Future<File> downloadProjectZip() async {
    final url = 'https://api.github.com/repos/$owner/$repo/zipball/$branch';
    final res = await http.get(Uri.parse(url), headers: {
      'Authorization': 'Bearer $token',
      'Accept': 'application/vnd.github+json',
    });
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException('ZIP download failed', statusCode: res.statusCode);
    }
    final dir = await _saveDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$repo-$branch.zip');
    return file.writeAsBytes(res.bodyBytes);
  }

  Future<Directory> _saveDirectory() async {
    if (Platform.isWindows) {
      return (await getDownloadsDirectory()) ??
          await getApplicationDocumentsDirectory();
    }
    return await getApplicationDocumentsDirectory();
  }
}