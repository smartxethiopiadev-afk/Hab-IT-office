import 'package:flutter/material.dart';
import '../../../core/app_core.dart';
import '../controllers/auth_controller.dart';

class CreateRepoSheet extends StatefulWidget {
  final AuthController controller;
  const CreateRepoSheet({super.key, required this.controller});

  @override
  State<CreateRepoSheet> createState() => _CreateRepoSheetState();
}

class _CreateRepoSheetState extends State<CreateRepoSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _isPrivate = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    final repo = await widget.controller.createRepository(
      name: _nameCtrl.text,
      description: _descCtrl.text,
      isPrivate: _isPrivate,
    );
    if (repo != null && mounted) {
      Navigator.pop(context, repo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          return Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Icon(Icons.add_box_rounded,
                        color: VsCodeColors.successGreen, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'Create New Repository',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.textBright,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Repository Name',
                    hintText: 'my-flutter-project',
                    prefixIcon: Icon(Icons.folder_special_outlined, size: 20),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Repository name is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Description (Optional)',
                    hintText: 'Created from Virtual Office',
                    prefixIcon: Icon(Icons.notes_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.inputBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isPrivate,
                    activeTrackColor: VsCodeColors.successGreen,
                    onChanged: (v) => setState(() => _isPrivate = v),
                    title: Text(
                      _isPrivate ? 'Private Repository' : 'Public Repository',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textBright,
                      ),
                    ),
                    subtitle: Text(
                      _isPrivate
                          ? 'Visible only to you'
                          : 'Visible to everyone on GitHub',
                      style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                    ),
                  ),
                ),
                if (widget.controller.error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.controller.error!,
                    style: const TextStyle(color: VsCodeColors.errorRed, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: widget.controller.isBusy ? null : _create,
                    icon: widget.controller.isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.rocket_launch_rounded, size: 18),
                    label: Text(
                      widget.controller.isBusy
                          ? 'Creating...'
                          : 'Create & Open Workspace',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}