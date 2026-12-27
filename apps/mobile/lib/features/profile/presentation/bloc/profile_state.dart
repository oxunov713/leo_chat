import 'package:equatable/equatable.dart';

import '../../domain/entities/user_profile.dart';

enum ProfileStatus { initial, loading, loaded, failure }

class ProfileState extends Equatable {
  const ProfileState({
    this.status = ProfileStatus.initial,
    this.profile,
    this.isSaving = false,
    this.errorMessage,
    this.saveSuccess = false,
  });

  final ProfileStatus status;
  final UserProfile? profile;
  final bool isSaving;
  final String? errorMessage;
  final bool saveSuccess;

  ProfileState copyWith({
    ProfileStatus? status,
    UserProfile? profile,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
    bool? saveSuccess,
  }) {
    return ProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      saveSuccess: saveSuccess ?? false,
    );
  }

  @override
  List<Object?> get props =>
      [status, profile, isSaving, errorMessage, saveSuccess];
}
