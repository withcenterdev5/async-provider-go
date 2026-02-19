import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Raw Supabase calls for the profile feature.
///
/// This is the only file in the profile feature that touches the Supabase SDK
/// directly. Each method does exactly one thing — no error handling, no domain
/// mapping. That responsibility belongs to [ProfileRepositoryImpl].
class ProfileService {
  final SupabaseClient _client;

  ProfileService(this._client);

  // ── profiles table ──────────────────────────────────────────────────────────

  /// Returns the raw `profiles` row for [userId] as a JSON map.
  Future<Map<String, dynamic>> fetchProfile(String userId) async =>
      await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();

  /// Updates the `display_name` column for [userId].
  Future<void> updateDisplayName(String userId, String name) async =>
      await _client
          .from('profiles')
          .update({'display_name': name})
          .eq('id', userId);

  /// Sets `avatar_url` to [url] and increments `avatar_version` by 1.
  ///
  /// Pass `null` for [url] to clear the avatar (remove flow).
  Future<void> updateAvatarUrl(String userId, String? url) async =>
      await _client.from('profiles').update({
        'avatar_url': url,
        // Increment server-side so concurrent updates don't race.
        'avatar_version': _client.rpc('increment_avatar_version',
            params: {'row_id': userId}),
      }).eq('id', userId);

  /// Simpler variant used when only clearing the avatar URL (remove flow).
  ///
  /// Does NOT increment [avatar_version] — the avatar is gone, so no
  /// cache-busting is needed.
  Future<void> clearAvatarUrl(String userId) async =>
      await _client
          .from('profiles')
          .update({'avatar_url': null})
          .eq('id', userId);

  // ── avatars storage bucket ─────────────────────────────────────────────────

  /// Uploads [bytes] to `avatars/{userId}/avatar.{ext}`.
  ///
  /// Uses `upsert: true` so re-uploading overwrites the existing file
  /// instead of returning a 409 conflict error.
  Future<void> uploadAvatarBinary(
    String userId,
    String ext,
    Uint8List bytes,
  ) async =>
      await _client.storage.from('avatars').uploadBinary(
            '$userId/avatar.$ext',
            bytes,
            fileOptions: FileOptions(
              contentType: _mimeType(ext),
              upsert: true,
            ),
          );

  /// Returns the permanent public URL for `avatars/{userId}/avatar.{ext}`.
  ///
  /// This is a synchronous construction — no network call needed for
  /// public buckets. Cache-busting (`?v=N`) is applied by the domain model.
  String getPublicAvatarUrl(String userId, String ext) =>
      _client.storage.from('avatars').getPublicUrl('$userId/avatar.$ext');

  /// Lists all objects under `avatars/{userId}/` and deletes them.
  ///
  /// Listing first (rather than deleting a hardcoded path) ensures cleanup
  /// works even if the extension changes between uploads.
  Future<void> deleteAvatarFiles(String userId) async {
  final files = await _client.storage
      .from('avatars')
      .list(path: userId); // ← named parameter
  if (files.isEmpty) return;
  final paths = files.map((f) => '$userId/${f.name}').toList();
  await _client.storage.from('avatars').remove(paths);
}

  // ── Edge Function ──────────────────────────────────────────────────────────

  /// Invokes the `delete_account` Edge Function.
  ///
  /// The function deletes all storage files then deletes the auth user.
  /// The profiles row is cleaned up automatically via ON DELETE CASCADE.
  Future<void> callDeleteAccount() async =>
      await _client.functions.invoke('delete_account');

  // ── helpers ────────────────────────────────────────────────────────────────

  static String _mimeType(String ext) => switch (ext.toLowerCase()) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'application/octet-stream',
      };
}