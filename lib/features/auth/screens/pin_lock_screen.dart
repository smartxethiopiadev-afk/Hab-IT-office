import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/app_core.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_ui_widgets.dart';

class PinLockScreen extends StatefulWidget {
  final AuthController controller;
  final ThemeController themeController;

  const PinLockScreen({
    super.key,
    required this.controller,
    required this.themeController,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _hasError = false;
  late final AnimationController _shakeCtrl;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (widget.controller.isBusy || _pin.length >= 4) return;
    HapticFeedback.lightImpact();
    setState(() {
      _hasError = false;
      _pin += digit;
    });
    if (_pin.length == 4) _submit();
  }

  void _onBackspace() {
    if (widget.controller.isBusy || _pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _hasError = false;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  Future<void> _submit() async {
    final ok = await widget.controller.unlockWithPin(_pin);
    if (!ok && mounted) {
      HapticFeedback.heavyImpact();
      setState(() {
        _hasError = true;
        _pin = '';
      });
      _shakeCtrl.forward(from: 0);
    }
  }

  Future<void> _confirmReset() async {
    final p = VsCodeColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Virtual Office?'),
        content: Text(
          'This will clear your saved Token and PIN so you can sign in again.',
          style: TextStyle(color: p.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: VsCodeColors.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.controller.resetAll();
  }

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);

    return Scaffold(
      body: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (e) {
          if (e is! KeyDownEvent) return;
          if (e.logicalKey == LogicalKeyboardKey.backspace) {
            _onBackspace();
          } else if (e.character != null &&
              RegExp(r'^[0-9]$').hasMatch(e.character!)) {
            _onDigit(e.character!);
          }
        },
        child: CyberBackground(
          child: Stack(
            children: [
              Positioned(
                top: 12,
                right: 16,
                child: ThemeToggleChip(themeController: widget.themeController),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 390),
                    child: FrostedGlassCard(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const GlowingLogoBadge(icon: Icons.lock_outline_rounded),
                          const SizedBox(height: 18),
                          Text(
                            'Virtual Office',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: p.textBright,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _hasError
                                ? (widget.controller.error ?? 'Incorrect PIN')
                                : 'Enter your 4-digit PIN to unlock',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: _hasError
                                  ? VsCodeColors.errorRed
                                  : p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 28),
                          AnimatedBuilder(
                            animation: _shakeCtrl,
                            builder: (_, child) {
                              final dx = math.sin(_shakeCtrl.value * math.pi * 5) *
                                  12 *
                                  (1 - _shakeCtrl.value);
                              return Transform.translate(
                                  offset: Offset(dx, 0), child: child);
                            },
                            child: GlowingPinDots(
                                length: _pin.length, hasError: _hasError),
                          ),
                          const SizedBox(height: 28),
                          if (widget.controller.isBusy)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 84),
                              child: CircularProgressIndicator(
                                  color: VsCodeColors.accentBlue),
                            )
                          else
                            SleekPinKeypad(
                              onDigit: _onDigit,
                              onBackspace: _onBackspace,
                              onReset: _confirmReset,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}