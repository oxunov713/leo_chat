import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

Widget? buildGoogleWebButton({required bool isDark}) {
  return web.renderButton(
    configuration: web.GSIButtonConfiguration(
      theme: isDark
          ? web.GSIButtonTheme.filledBlack
          : web.GSIButtonTheme.outline,
      size: web.GSIButtonSize.large,
      shape: web.GSIButtonShape.rectangular,
      text: web.GSIButtonText.continueWith,
      logoAlignment: web.GSIButtonLogoAlignment.left,
    ),
  );
}
