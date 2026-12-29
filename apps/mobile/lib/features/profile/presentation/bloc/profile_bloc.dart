import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/repositories/profile_repository.dart';
import 'profile_event.dart';
import 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({required this._profileRepository})
    : super(const ProfileState()) {
    on<ProfileLoadRequested>(_onLoadRequested);
    on<ProfileUpdateSubmitted>(_onUpdateSubmitted);
  }

  final ProfileRepository _profileRepository;

  Future<String?> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) => _profileRepository.uploadAvatar(bytes: bytes, fileName: fileName);

  Future<void> _onLoadRequested(
    ProfileLoadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.loading, clearError: true));
    try {
      final profile = await _profileRepository.getProfile();
      emit(state.copyWith(status: ProfileStatus.loaded, profile: profile));
    } on AppFailure catch (e) {
      emit(
        state.copyWith(status: ProfileStatus.failure, errorMessage: e.message),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: AppStrings.unknownError,
        ),
      );
    }
  }

  Future<void> _onUpdateSubmitted(
    ProfileUpdateSubmitted event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(isSaving: true, clearError: true));
    try {
      final updated = await _profileRepository.updateProfile(
        firstName: event.firstName,
        lastName: event.lastName,
        username: event.username,
        bio: event.bio,
        avatarUrl: event.avatarUrl,
      );
      emit(
        state.copyWith(
          status: ProfileStatus.loaded,
          profile: updated,
          isSaving: false,
          saveSuccess: true,
        ),
      );
    } on AppFailure catch (e) {
      emit(state.copyWith(isSaving: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(isSaving: false, errorMessage: AppStrings.unknownError),
      );
    }
  }
}
