import 'dart:typed_data';

import '../models/user_profile.model.dart';

/// Contract for all profile operations.
///
/// The presentation layer only ever depends on this interface —
/// never on [ProfileService] or any Supabase types.
abstract class ProfileRepository {
  /// Fetches the profile row for [userId] from the `profiles` table.
  ///
  /// Throws [AppException] if the row does not exist or the request fails.
  Future<UserProfile> getProfile(String userId);

  /// Updates the `display_name` column for [userId].
  ///
  /// Callers must validate [name] (2–50 chars, trimmed, not unchanged)
  /// before invoking — the repository does not re-validate.
  Future<void> updateDisplayName(String userId, String name);

  /// Uploads [bytes] to `avatars/{userId}/avatar.{ext}` in Supabase Storage,
  /// then updates `avatar_url` and increments `avatar_version` in the DB.
  ///
  /// Returns the public URL of the uploaded file.
  ///
  /// If the DB update fails after a successful upload, the storage object
  /// is deleted as a rollback to prevent orphaned files.
  Future<String> uploadAvatar(String userId, String ext, Uint8List bytes);

  /// Deletes `avatars/{userId}/avatar.*` from storage and sets
  /// `avatar_url` to `null` in the `profiles` table.
  Future<void> removeAvatar(String userId);

  /// Calls the `delete_account` Supabase Edge Function, which:
  ///   1. Deletes all objects under `avatars/{userId}/`
  ///   2. Deletes the `auth.users` row (cascades to `profiles`)
  ///
  /// The caller (provider) is responsible for triggering logout
  /// immediately after this resolves.
  Future<void> deleteAccount(String userId);
}