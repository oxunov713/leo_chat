import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/auth_provider_type.dart';
import 'google_web_button.dart';

/// Social authentication buttons (Apple, Google, Facebook, Telegram) with
/// recognizable brand logos.
///
/// Ready for OAuth configuration via build-time `--dart-define` keys.
class SocialAuthButtons extends StatelessWidget {
  const SocialAuthButtons({
    super.key,
    required this.onProviderTap,
    this.isDisabled = false,
  });

  final ValueChanged<AuthProviderType> onProviderTap;
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final separator =
        CupertinoDynamicColor.resolve(AppColors.separator, context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Container(height: 0.5, color: separator)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                AppStrings.orContinueWith,
                style: AppTypography.footnote.copyWith(color: secondaryLabel),
              ),
            ),
            Expanded(child: Container(height: 0.5, color: separator)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _ProviderButton(
          provider: AuthProviderType.apple,
          logo: const _AppleLogo(),
          onTap: isDisabled ? null : () => onProviderTap(AuthProviderType.apple),
        ),
        const SizedBox(height: AppSpacing.xs),
        _buildGoogleButton(context),
        const SizedBox(height: AppSpacing.xs),
        _ProviderButton(
          provider: AuthProviderType.facebook,
          logo: const _FacebookLogo(),
          onTap: isDisabled
              ? null
              : () => onProviderTap(AuthProviderType.facebook),
        ),
        const SizedBox(height: AppSpacing.xs),
        _ProviderButton(
          provider: AuthProviderType.telegram,
          logo: const _TelegramLogo(),
          onTap: isDisabled
              ? null
              : () => onProviderTap(AuthProviderType.telegram),
        ),
      ],
    );
  }

  Widget _buildGoogleButton(BuildContext context) {
    if (kIsWeb && !AppConfig.useMockData && AppConfig.googleClientId.isNotEmpty) {
      final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
      final webButton = buildGoogleWebButton(isDark: isDark);
      if (webButton != null) {
        return SizedBox(
          height: 46,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Center(child: webButton),
          ),
        );
      }
    }
    return _ProviderButton(
      provider: AuthProviderType.google,
      logo: const _GoogleLogo(),
      onTap: isDisabled ? null : () => onProviderTap(AuthProviderType.google),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    required this.provider,
    required this.logo,
    required this.onTap,
  });

  final AuthProviderType provider;
  final Widget logo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final separator =
        CupertinoDynamicColor.resolve(AppColors.separator, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final isConfigured = AppConfig.isBackendConfigured &&
        AppConfig.isSocialProviderConfigured(provider.configKey);

    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: separator, width: 0.7),
        ),
        child: Row(
          children: [
            SizedBox(width: 22, height: 22, child: Center(child: logo)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                provider.buttonLabel,
                style: AppTypography.callout.copyWith(
                  color: label,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (!isConfigured)
              Icon(
                CupertinoIcons.info_circle,
                size: 16,
                color: secondaryLabel,
              ),
          ],
        ),
      ),
    );
  }
}

class _AppleLogo extends StatelessWidget {
  const _AppleLogo();

  @override
  Widget build(BuildContext context) {
    final color = CupertinoDynamicColor.resolve(AppColors.label, context);
    return CustomPaint(
      size: const Size(20, 20),
      painter: _ApplePainter(color),
    );
  }
}

class _ApplePainter extends CustomPainter {
  const _ApplePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    // Leaf
    final leaf = Path()
      ..moveTo(w * 0.52, h * 0.22)
      ..quadraticBezierTo(w * 0.54, h * 0.06, w * 0.68, h * 0.04)
      ..quadraticBezierTo(w * 0.67, h * 0.20, w * 0.52, h * 0.22);
    canvas.drawPath(leaf, paint);

    // Apple body
    final body = Path()
      ..moveTo(w * 0.50, h * 0.28)
      ..cubicTo(w * 0.64, h * 0.22, w * 0.84, h * 0.28, w * 0.86, h * 0.44)
      ..cubicTo(w * 0.74, h * 0.48, w * 0.73, h * 0.64, w * 0.87, h * 0.70)
      ..cubicTo(w * 0.82, h * 0.84, w * 0.72, h * 0.94, w * 0.62, h * 0.94)
      ..cubicTo(w * 0.56, h * 0.94, w * 0.54, h * 0.90, w * 0.50, h * 0.90)
      ..cubicTo(w * 0.46, h * 0.90, w * 0.44, h * 0.94, w * 0.38, h * 0.94)
      ..cubicTo(w * 0.26, h * 0.94, w * 0.14, h * 0.76, w * 0.14, h * 0.54)
      ..cubicTo(w * 0.14, h * 0.34, w * 0.28, h * 0.24, w * 0.40, h * 0.25)
      ..cubicTo(w * 0.45, h * 0.25, w * 0.48, h * 0.28, w * 0.50, h * 0.28)
      ..close();
    canvas.drawPath(body, paint);
  }

  @override
  bool shouldRepaint(covariant _ApplePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(20, 20),
      painter: _GooglePainter(),
    );
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.22;
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red top-left to top-right
    canvas.drawArc(rect, -2.55, 1.95, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left
    canvas.drawArc(rect, 2.55, 1.18, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom
    canvas.drawArc(rect, 0.75, 1.80, false, arcPaint(const Color(0xFF34A853)));
    // Blue right
    canvas.drawArc(rect, -0.05, 0.85, false, arcPaint(const Color(0xFF4285F4)));

    // Blue horizontal bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.50,
        size.height * 0.42,
        size.width * 0.46,
        strokeWidth * 0.92,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FacebookLogo extends StatelessWidget {
  const _FacebookLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(
        color: Color(0xFF1877F2),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.bottomCenter,
      child: const Text(
        'f',
        style: TextStyle(
          color: CupertinoColors.white,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          height: 1.05,
        ),
      ),
    );
  }
}

class _TelegramLogo extends StatelessWidget {
  const _TelegramLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(
        color: Color(0xFF26A5E4),
        shape: BoxShape.circle,
      ),
      child: CustomPaint(
        painter: _TelegramPlanePainter(),
      ),
    );
  }
}

class _TelegramPlanePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = CupertinoColors.white
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(w * 0.76, h * 0.28)
      ..lineTo(w * 0.20, h * 0.50)
      ..lineTo(w * 0.39, h * 0.57)
      ..lineTo(w * 0.65, h * 0.39)
      ..lineTo(w * 0.45, h * 0.60)
      ..lineTo(w * 0.45, h * 0.76)
      ..lineTo(w * 0.54, h * 0.66)
      ..lineTo(w * 0.67, h * 0.75)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
