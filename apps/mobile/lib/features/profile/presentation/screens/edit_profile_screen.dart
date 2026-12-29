import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_avatar.dart';
import '../../../../core/widgets/ios_button.dart';
import '../../../../core/widgets/ios_text_field.dart';
import '../../domain/entities/user_profile.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';
import '../bloc/profile_state.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _imagePicker = ImagePicker();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(
      text: widget.profile.firstName,
    );
    _lastNameController = TextEditingController(text: widget.profile.lastName);
    _usernameController = TextEditingController(text: widget.profile.username);
    _bioController = TextEditingController(text: widget.profile.bio);
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _save() {
    context.read<ProfileBloc>().add(
      ProfileUpdateSubmitted(
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        username: _usernameController.text,
        bio: _bioController.text,
        avatarUrl: widget.profile.avatarUrl,
      ),
    );
  }

  void _showAvatarOptions() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: const Text(AppStrings.changeAvatar),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              _pickAvatar(ImageSource.gallery);
            },
            child: const Text('Galereyadan tanlash'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              _pickAvatar(ImageSource.camera);
            },
            child: const Text('Kamera bilan suratga olish'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: const Text(AppStrings.cancel),
        ),
      ),
    );
  }

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final profileBloc = context.read<ProfileBloc>();
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      final avatarUrl = await profileBloc.uploadAvatar(
        bytes: bytes,
        fileName: image.name,
      );
      if (!mounted || avatarUrl == null) return;
      profileBloc.add(
        ProfileUpdateSubmitted(
          firstName: _firstNameController.text,
          lastName: _lastNameController.text,
          username: _usernameController.text,
          bio: _bioController.text,
          avatarUrl: avatarUrl,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _showNotSupportedDialog(
        AppStrings.errorTitle,
        'Rasmni yuklab bo‘lmadi. Qayta urinib ko‘ring.',
      );
    }
  }

  void _showNotSupportedDialog(String title, String message) {
    showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.ok),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final background = CupertinoDynamicColor.resolve(
      AppColors.background,
      context,
    );
    final destructive = CupertinoDynamicColor.resolve(
      AppColors.destructive,
      context,
    );
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: const CupertinoNavigationBar(
        middle: Text(AppStrings.editProfile),
        previousPageTitle: AppStrings.back,
      ),
      child: SafeArea(
        child: BlocConsumer<ProfileBloc, ProfileState>(
          listener: (context, state) {
            if (state.saveSuccess && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          },
          builder: (context, state) {
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Center(
                  child: Column(
                    children: [
                      IosAvatar(
                        name: widget.profile.fullName,
                        imageUrl: widget.profile.avatarUrl,
                        size: 84,
                      ),
                      CupertinoButton(
                        onPressed: state.isSaving ? null : _showAvatarOptions,
                        child: Text(
                          AppStrings.changeAvatar,
                          style: AppTypography.subheadline.copyWith(
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: destructive.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: AppTypography.subheadline.copyWith(
                        color: destructive,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                IosTextField(
                  controller: _firstNameController,
                  label: AppStrings.firstNameLabel,
                  placeholder: AppStrings.firstNamePlaceholder,
                  enabled: !state.isSaving,
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _lastNameController,
                  label: AppStrings.lastNameLabel,
                  placeholder: AppStrings.lastNamePlaceholder,
                  enabled: !state.isSaving,
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _usernameController,
                  label: AppStrings.usernameLabel,
                  placeholder: AppStrings.usernamePlaceholder,
                  prefixIcon: CupertinoIcons.at,
                  enabled: !state.isSaving,
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _bioController,
                  label: AppStrings.bioLabel,
                  placeholder: AppStrings.bioPlaceholder,
                  maxLines: 3,
                  enabled: !state.isSaving,
                ),
                const SizedBox(height: AppSpacing.lg),
                IosButton(
                  label: AppStrings.save,
                  isLoading: state.isSaving,
                  onPressed: state.isSaving ? null : _save,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
