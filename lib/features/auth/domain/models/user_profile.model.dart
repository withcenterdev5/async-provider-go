/// Domain entity for a user's public profile.
///
/// Pure Dart — no Flutter or Supabase SDK imports.
/// Reflects the `profiles` table in Supabase.
class UserProfile {
  final String id;
  final String displayName;

  /// `null` means the user has not uploaded an avatar yet.
  final String? avatarUrl;

  /// Incremented on every avatar upload.
  ///
  /// Appended as a query param (`?v=[avatarVersion]`) to the public avatar
  /// URL so that [CachedNetworkImage] treats each upload as a distinct
  /// resource and re-fetches instead of serving the stale cached file.
  final int avatarVersion;

  const UserProfile({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    this.avatarVersion = 0,
  });

  /// Deserialises a row from the `profiles` Supabase table.
  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String,
        displayName: json['display_name'] as String,
        avatarUrl: json['avatar_url'] as String?,
        avatarVersion: (json['avatar_version'] as int?) ?? 0,
      );

  /// Returns the avatar URL with a cache-busting query param appended.
  ///
  /// Returns `null` when no avatar has been uploaded, allowing the UI to
  /// fall back to a default icon without any special-casing.
  String? get cachedAvatarUrl =>
      avatarUrl != null ? '$avatarUrl?v=$avatarVersion' : null;

  /// Returns a copy with the given fields replaced.
  UserProfile copyWith({
    String? displayName,
    String? avatarUrl,
    int? avatarVersion,
    bool clearAvatar = false,
  }) =>
      UserProfile(
        id: id,
        displayName: displayName ?? this.displayName,
        avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
        avatarVersion: avatarVersion ?? this.avatarVersion,
      );
}