import 'package:cupertino_ui/cupertino_ui.dart';

import 'app_colors.dart';

/// Central Cupertino theme builder.
class AppTheme {
  const AppTheme._();

  static CupertinoThemeData build({Brightness? brightness}) {
    return CupertinoThemeData(
      brightness: brightness,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.background,
      barBackgroundColor: AppColors.surface,
      textTheme: const CupertinoTextThemeData(
        primaryColor: AppColors.primary,
      ),
    );
  }
}
