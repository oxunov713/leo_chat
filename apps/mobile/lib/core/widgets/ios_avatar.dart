import 'package:cupertino_ui/cupertino_ui.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';

/// iOS-style circular avatar with initials fallback and optional online badge.
class IosAvatar extends StatelessWidget {
  const IosAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 48,
    this.isOnline = false,
    this.isGroup = false,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final bool isOnline;
  final bool isGroup;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String? get _resolvedImageUrl {
    final value = imageUrl?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('/')) return '${AppConfig.normalizedApiBaseUrl}$value';
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final secondary = CupertinoDynamicColor.resolve(
      AppColors.secondary,
      context,
    );
    final success = CupertinoDynamicColor.resolve(AppColors.success, context);
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isGroup
                    ? [secondary, primary]
                    : [primary.withValues(alpha: 0.85), primary],
              ),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: !isGroup && _resolvedImageUrl != null
                ? Image.network(
                    _resolvedImageUrl!,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Text(
                      _initials,
                      style: TextStyle(
                        color: CupertinoColors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: size * 0.36,
                      ),
                    ),
                  )
                : isGroup
                ? Icon(
                    CupertinoIcons.group_solid,
                    color: CupertinoColors.white,
                    size: size * 0.48,
                  )
                : Text(
                    _initials,
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: size * 0.36,
                    ),
                  ),
          ),
          if (isOnline && !isGroup)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.28,
                height: size * 0.28,
                decoration: BoxDecoration(
                  color: success,
                  shape: BoxShape.circle,
                  border: Border.all(color: surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
