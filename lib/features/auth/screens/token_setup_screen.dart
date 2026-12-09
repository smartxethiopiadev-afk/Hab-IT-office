import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/app_core.dart';
import '../../../core/app_utils.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_ui_widgets.dart';

class TokenSetupScreen extends StatefulWidget {
  final AuthController controller;
  final ThemeController themeController;

  const TokenSetupScreen({
    super.key,
    required this.controller,
    required this.themeController,
  });

  @override
  State<TokenSetupScreen> createState() => _TokenSetupScreenState();
}

class _TokenSetupScreenState extends State<TokenSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tokenCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();
  bool _hideToken = true;

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteToken() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() => _tokenCtrl.text = data.text!.trim());
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _connect() async {
    if (!_formKey.currentState!.validate()) return;
    await widget.controller.setupTokenAndPin(
      rawToken: _tokenCtrl.text,
      pin: _pinCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    return Scaffold(
      body: CyberBackground(
        child: Stack(
          children: [
            Positioned(
              top: 12,
              right: 16,
              child: ThemeToggleChip(themeController: widget.themeController),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isDesktop ? 460 : 420),
                  child: FrostedGlassCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: GlowingLogoBadge()),
                          const SizedBox(height: 18),
                          Text(
                            'Virtual Office',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: p.textBright,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sign in with your GitHub Token once. All your repositories will load automatically.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 22),

                          // Token Input
                          TextFormField(
                            controller: _tokenCtrl,
                            obscureText: _hideToken,
                            decoration: InputDecoration(
                              labelText: 'GitHub Personal Access Token',
                              hintText: 'ghp_xxxxxxxxxxxx...',
                              prefixIcon: const Icon(Icons.vpn_key_outlined, size: 19),
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Paste',
                                    icon: const Icon(Icons.content_paste_rounded, size: 18),
                                    onPressed: _pasteToken,
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      _hideToken
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 19,
                                    ),
                                    onPressed: () =>
                                        setState(() => _hideToken = !_hideToken),
                                  ),
                                ],
                              ),
                            ),
                            validator: (v) => (v == null || v.trim().length < 10)
                                ? 'Enter a valid GitHub Token'
                                : null,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tip: Enable "repo" and "workflow" scopes in GitHub Token settings.',
                            style: TextStyle(fontSize: 11, color: p.textSecondary),
                          ),
                          const SizedBox(height: 16),

                          // PIN Inputs
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _pinCtrl,
                                  obscureText: true,
                                  keyboardType: TextInputType.number,
                                  maxLength: 4,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: '4-Digit PIN',
                                    hintText: '••••',
                                    counterText: '',
                                    prefixIcon: Icon(Icons.lock_outline, size: 19),
                                  ),
                                  validator: (v) => (v == null || v.length != 4)
                                      ? '4 digits'
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _confirmPinCtrl,
                                  obscureText: true,
                                  keyboardType: TextInputType.number,
                                  maxLength: 4,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Confirm PIN',
                                    hintText: '••••',
                                    counterText: '',
                                    prefixIcon:
                                        Icon(Icons.check_circle_outline, size: 19),
                                  ),
                                  validator: (v) =>
                                      v != _pinCtrl.text ? 'Mismatch' : null,
                                ),
                              ),
                            ],
                          ),

                          if (widget.controller.error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: VsCodeColors.errorRed.withAlpha(25),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: VsCodeColors.errorRed.withAlpha(90)),
                              ),
                              child: Text(
                                widget.controller.error!,
                                style: const TextStyle(
                                    color: VsCodeColors.errorRed, fontSize: 12),
                              ),
                            ),
                          ],

                          const SizedBox(height: 22),
                          SizedBox(
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: widget.controller.isBusy ? null : _connect,
                              icon: widget.controller.isBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.arrow_forward_rounded, size: 20),
                              label: Text(
                                widget.controller.isBusy
                                    ? 'Verifying Token...'
                                    : 'Connect & Browse Repositories',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}