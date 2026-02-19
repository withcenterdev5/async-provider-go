import 'package:async_provider_go/features/auth/domain/models/user_profile.model.dart';
import 'package:async_provider_go/features/auth/domain/repositories/profile.repository.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

// ── Profile states ────────────────────────────────────────────────────────────
sealed class ProfileState {}

class ProfileInitial extends ProfileState {}

class ProfileLoading extends ProfileState {}

class ProfileError extends ProfileState {
  final String message;
  ProfileError(this.message);
}

/// Loaded state carries per-action loading flags so only the relevant
/// UI section is blocked during each async operation.
class ProfileLoaded extends ProfileState {
  final UserProfile profile;
  final bool isUploadingAvatar;
  final bool isSavingName;
  final bool isDeletingAccount;

  ProfileLoaded({
    required this.profile,
    this.isUploadingAvatar = false,
    this.isSavingName = false,
    this.isDeletingAccount = false,
  });

  ProfileLoaded copyWith({
    UserProfile? profile,
    bool? isUploadingAvatar,
    bool? isSavingName,
    bool? isDeletingAccount,
  }) =>
      ProfileLoaded(
        profile: profile ?? this.profile,
        isUploadingAvatar: isUploadingAvatar ?? this.isUploadingAvatar,
        isSavingName: isSavingName ?? this.isSavingName,
        isDeletingAccount: isDeletingAccount ?? this.isDeletingAccount,
      );
}

/// ViewModel for the Profile feature.
///
/// Action methods return `String?` — `null` means success, a non-null
/// string is a user-friendly error message for the screen to surface.
/// This avoids storing transient, field-specific errors in the state tree.
class ProfileProvider extends ChangeNotifier {
  final ProfileRepository _repository;
  ProfileProvider(this._repository);

  static const List<String> _allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];
  static const int _maxBytes = 2 * 1024 * 1024; // 2 MB

  ProfileState _state = ProfileInitial();
  ProfileState get state => _state;

  /// Safe cast — returns null if state is not [ProfileLoaded].
  /// Guards all action methods against being called in the wrong state.
  ProfileLoaded? get _loaded =>
      _state is ProfileLoaded ? _state as ProfileLoaded : null;

  // ── Load ──────────────────────────────────────────────────────────────────

  Future<void> loadProfile(String userId) async {
    _state = ProfileLoading();
    notifyListeners();
    try {
      final profile = await _repository.getProfile(userId);
      _state = ProfileLoaded(profile: profile);
    } catch (e) {
      _state = ProfileError(e.toString());
    } finally {
      notifyListeners();
    }
  }

  // ── Display name ──────────────────────────────────────────────────────────

  /// Returns null on success, error message on failure.
  Future<String?> updateDisplayName(String userId, String name) async {
    final loaded = _loaded;
    if (loaded == null) return null;

    final trimmed = name.trim();

    if (trimmed.length < 2 || trimmed.length > 50) {
      return 'Display name must be between 2 and 50 characters.';
    }
    if (trimmed == loaded.profile.displayName) {
      return 'Display name is unchanged.';
    }

    _state = loaded.copyWith(isSavingName: true);
    notifyListeners();

    try {
      await _repository.updateDisplayName(userId, trimmed);
      _state = (_loaded ?? loaded).copyWith(
        isSavingName: false,
        profile: (_loaded ?? loaded).profile.copyWith(displayName: trimmed),
      );
      notifyListeners();
      return null;
    } catch (e) {
      _state = (_loaded ?? loaded).copyWith(isSavingName: false);
      notifyListeners();
      return e.toString();
    }
  }

  // ── Avatar ────────────────────────────────────────────────────────────────

  /// Validates, then uploads. Returns null on success, error string on failure.
  Future<String?> uploadAvatar(String userId, XFile file) async {
    final loaded = _loaded;
    if (loaded == null) return null;

    final ext = file.path.split('.').last.toLowerCase();
    if (!_allowedExtensions.contains(ext)) {
      return 'Unsupported file type. Please use JPG, PNG, or WebP.';
    }

    final bytes = await file.readAsBytes();
    if (bytes.length > _maxBytes) {
      return 'Image is too large. Please choose a file under 2 MB.';
    }

    _state = loaded.copyWith(isUploadingAvatar: true);
    notifyListeners();

    try {
      final publicUrl = await _repository.uploadAvatar(userId, ext, bytes);
      _state = (_loaded ?? loaded).copyWith(
        isUploadingAvatar: false,
        profile: (_loaded ?? loaded).profile.copyWith(
          avatarUrl: publicUrl,
          avatarVersion: (_loaded ?? loaded).profile.avatarVersion + 1,
        ),
      );
      notifyListeners();
      return null;
    } catch (e) {
      _state = (_loaded ?? loaded).copyWith(isUploadingAvatar: false);
      notifyListeners();
      return e.toString();
    }
  }

  /// Removes avatar from storage and clears the DB field.
  Future<String?> removeAvatar(String userId) async {
    final loaded = _loaded;
    if (loaded == null) return null;

    _state = loaded.copyWith(isUploadingAvatar: true);
    notifyListeners();

    try {
      await _repository.removeAvatar(userId);
      _state = (_loaded ?? loaded).copyWith(
        isUploadingAvatar: false,
        profile: (_loaded ?? loaded).profile.copyWith(clearAvatar: true),
      );
      notifyListeners();
      return null;
    } catch (e) {
      _state = (_loaded ?? loaded).copyWith(isUploadingAvatar: false);
      notifyListeners();
      return e.toString();
    }
  }

  // ── Delete account ────────────────────────────────────────────────────────

  /// Calls the Edge Function. On success, Supabase fires SIGNED_OUT which
  /// the AuthProvider stream picks up — no explicit logout call needed.
  Future<String?> deleteAccount(String userId) async {
    final loaded = _loaded;
    if (loaded == null) return null;

    _state = loaded.copyWith(isDeletingAccount: true);
    notifyListeners();

    try {
      await _repository.deleteAccount(userId);
      notifyListeners();
      return null;
    } catch (e) {
      _state = (_loaded ?? loaded).copyWith(isDeletingAccount: false);
      notifyListeners();
      return e.toString();
    }
  }
}