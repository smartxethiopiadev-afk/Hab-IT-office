import 'package:flutter/material.dart';
import '../../../core/app_core.dart';
import '../controllers/auth_controller.dart';
import '../models/github_repo_model.dart';
import '../widgets/auth_ui_widgets.dart';
import '../widgets/create_repo_sheet.dart';

class RepoPickerScreen extends StatefulWidget {
  final AuthController controller;
  final ThemeController themeController;

  const RepoPickerScreen({
    super.key,
    required this.controller,
    required this.themeController,
  });

  @override
  State<RepoPickerScreen> createState() => _RepoPickerScreenState();
}

class _RepoPickerScreenState extends State<RepoPickerScreen> {
  String _search = '';
  String _filter = 'all'; // 'all', 'private', 'public'

  Future<void> _openCreateRepo() async {
    final p = VsCodeColors.of(context);
    final created = await showModalBottomSheet<GithubRepoModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CreateRepoSheet(controller: widget.controller),
    );

    if (created != null && mounted) {
      await widget.controller.selectRepository(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final user = widget.controller.user;
    final filtered = widget.controller.repositories.where((r) {
      final matchesSearch = _search.isEmpty ||
          r.name.toLowerCase().contains(_search) ||
          r.description.toLowerCase().contains(_search);
      final matchesFilter = _filter == 'all' ||
          (_filter == 'private' && r.isPrivate) ||
          (_filter == 'public' && !r.isPrivate);
      return matchesSearch && matchesFilter;
    }).toList();

    return Scaffold(
      body: CyberBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                // User Profile & Quick Controls
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: FrostedGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: VsCodeColors.accentBlue,
                          backgroundImage:
                              (user != null && user.avatarUrl.isNotEmpty)
                                  ? NetworkImage(user.avatarUrl)
                                  : null,
                          child: (user == null || user.avatarUrl.isEmpty)
                              ? const Icon(Icons.person, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.name ?? 'GitHub Developer',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textBright,
                                ),
                              ),
                              Text(
                                '@${user?.login ?? '...'} • Pick a Repository',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: VsCodeColors.mintGreen,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ThemeToggleChip(themeController: widget.themeController),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Refresh',
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: widget.controller.loadRepositories,
                        ),
                        IconButton(
                          tooltip: 'Lock',
                          icon: const Icon(Icons.lock_outline_rounded, size: 20),
                          onPressed: widget.controller.lockApp,
                        ),
                      ],
                    ),
                  ),
                ),

                // Search Bar + New Repo Button
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (v) =>
                              setState(() => _search = v.trim().toLowerCase()),
                          decoration: const InputDecoration(
                            hintText: 'Search your repositories...',
                            prefixIcon: Icon(Icons.search_rounded, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _openCreateRepo,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 20),
                          label: const Text('New Repo'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Filter Chips
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _FilterPill(
                        label: 'All (${widget.controller.repositories.length})',
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'Private',
                        selected: _filter == 'private',
                        onTap: () => setState(() => _filter = 'private'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'Public',
                        selected: _filter == 'public',
                        onTap: () => setState(() => _filter = 'public'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Repository List
                Expanded(
                  child: widget.controller.isBusy &&
                          widget.controller.repositories.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: VsCodeColors.accentBlue),
                        )
                      : filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.folder_off_outlined,
                                      size: 44, color: p.textSecondary),
                                  const SizedBox(height: 10),
                                  Text('No repositories found',
                                      style: TextStyle(color: p.textSecondary)),
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    onPressed: _openCreateRepo,
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Create New Repository'),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: widget.controller.loadRepositories,
                              child: ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                itemCount: filtered.length,
                                itemBuilder: (_, idx) => _RepoCard(
                                  repo: filtered[idx],
                                  onTap: () => widget.controller
                                      .selectRepository(filtered[idx]),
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

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: selected ? Colors.white : p.textSecondary,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      selected: selected,
      selectedColor: VsCodeColors.accentBlue,
      backgroundColor: p.inputBg,
      side: BorderSide(color: selected ? VsCodeColors.accentBlue : p.border),
      onSelected: (_) => onTap(),
    );
  }
}

class _RepoCard extends StatelessWidget {
  final GithubRepoModel repo;
  final VoidCallback onTap;
  const _RepoCard({required this.repo, required this.onTap});

  Color _langColor(String lang) {
    final l = lang.toLowerCase();
    if (l == 'dart') return const Color(0xFF00B4AB);
    if (l == 'html') return const Color(0xFFE34C26);
    if (l == 'javascript') return const Color(0xFFF1E05A);
    if (l == 'python') return const Color(0xFF3572A5);
    return VsCodeColors.accentCyan;
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.cardBg.withAlpha(p.isDark ? 225 : 245),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: (repo.isPrivate
                            ? VsCodeColors.warningYellow
                            : VsCodeColors.accentBlue)
                        .withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    repo.isPrivate
                        ? Icons.lock_outline_rounded
                        : Icons.public_rounded,
                    color: repo.isPrivate
                        ? VsCodeColors.warningYellow
                        : VsCodeColors.accentBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              repo.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: p.textBright,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: p.inputBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              repo.defaultBranch,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: VsCodeColors.mintGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (repo.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          repo.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _langColor(repo.language),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(repo.language,
                              style: TextStyle(
                                  fontSize: 11, color: p.textSecondary)),
                          const SizedBox(width: 12),
                          const Icon(Icons.star_border_rounded,
                              size: 14, color: VsCodeColors.warningYellow),
                          const SizedBox(width: 3),
                          Text('${repo.stars}',
                              style: TextStyle(
                                  fontSize: 11, color: p.textSecondary)),
                          const Spacer(),
                          Text(repo.updatedAgo,
                              style: TextStyle(
                                  fontSize: 10.5, color: p.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: p.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}