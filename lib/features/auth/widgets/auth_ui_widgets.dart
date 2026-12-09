import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/app_core.dart';

class CyberBackground extends StatelessWidget {
  final Widget child;
  const CyberBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    final colors = p.isDark
        ? const [Color(0xFF0A0D14), Color(0xFF121722), Color(0xFF161B22)]
        : const [Color(0xFFF8FAFC), Color(0xFFEFF6FF), Color(0xFFE2E8F0)];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -100,
            left: -80,
            child: _AmbientOrb(
              size: 280,
              color: VsCodeColors.accentBlue.withAlpha(p.isDark ? 55 : 35),
            ),
          ),
          Positioned(
            bottom: -120,
            right: -70,
            child: _AmbientOrb(
              size: 320,
              color: VsCodeColors.mintGreen.withAlpha(p.isDark ? 35 : 30),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _GridPainter(isDark: p.isDark)),
          ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _AmbientOrb extends StatelessWidget {
  final double size;
  final Color color;
  const _AmbientOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color, blurRadius: 120, spreadRadius: 50)],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  final bool isDark;
  _GridPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDark ? Colors.white.withAlpha(6) : Colors.black.withAlpha(7)
      ..strokeWidth = 1;
    const step = 34.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.isDark != isDark;
}

class FrostedGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const FrostedGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: p.cardBg.withAlpha(p.isDark ? 210 : 230),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: p.isDark ? Colors.white.withAlpha(22) : p.border,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(p.isDark ? 120 : 25),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class GlowingLogoBadge extends StatelessWidget {
  final IconData icon;
  const GlowingLogoBadge({super.key, this.icon = Icons.terminal_rounded});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [VsCodeColors.accentBlue, Color(0xFF0284C7)],
        ),
        border: Border.all(color: Colors.white.withAlpha(65)),
        boxShadow: [
          BoxShadow(
            color: VsCodeColors.accentBlue.withAlpha(110),
            blurRadius: 22,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(icon, size: 34, color: Colors.white),
    );
  }
}

class ThemeToggleChip extends StatelessWidget {
  final ThemeController themeController;
  const ThemeToggleChip({super.key, required this.themeController});

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Material(
      color: p.cardBg.withAlpha(220),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: themeController.toggleTheme,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                themeController.isDark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                size: 16,
                color: themeController.isDark
                    ? VsCodeColors.warningYellow
                    : VsCodeColors.accentBlue,
              ),
              const SizedBox(width: 6),
              Text(
                themeController.isDark ? 'Light' : 'Dark',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GlowingPinDots extends StatelessWidget {
  final int length;
  final bool hasError;
  const GlowingPinDots({
    super.key,
    required this.length,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (index) {
        final filled = index < length;
        final color = hasError
            ? VsCodeColors.errorRed
            : filled
                ? VsCodeColors.accentBlue
                : p.border;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          width: filled ? 20 : 15,
          height: filled ? 20 : 15,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? color : Colors.transparent,
            border: Border.all(color: color, width: 2),
            boxShadow: filled
                ? [BoxShadow(color: color.withAlpha(140), blurRadius: 12, spreadRadius: 2)]
                : null,
          ),
        );
      }),
    );
  }
}

class SleekPinKeypad extends StatelessWidget {
  final void Function(String) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onReset;

  const SleekPinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    final p = VsCodeColors.of(context);

    return Column(
      children: [
        ...rows.map(
          (row) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row
                  .map((d) => _KeyButton(label: d, onTap: () => onDigit(d)))
                  .toList(),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Tooltip(
              message: 'Reset Account',
              child: InkWell(
                onTap: onReset,
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  width: 74,
                  height: 56,
                  child: Icon(Icons.restart_alt_rounded,
                      color: p.textSecondary, size: 24),
                ),
              ),
            ),
            _KeyButton(label: '0', onTap: () => onDigit('0')),
            Tooltip(
              message: 'Delete',
              child: InkWell(
                onTap: onBackspace,
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  width: 74,
                  height: 56,
                  child: Icon(Icons.backspace_outlined,
                      color: p.textSecondary, size: 24),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _KeyButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = VsCodeColors.of(context);
    return Material(
      color: p.inputBg.withAlpha(p.isDark ? 160 : 190),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: VsCodeColors.accentBlue.withAlpha(70),
        child: SizedBox(
          width: 74,
          height: 56,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: p.textBright,
              ),
            ),
          ),
        ),
      ),
    );
  }
}