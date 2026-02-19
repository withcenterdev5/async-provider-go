import 'dart:typed_data';

import 'package:async_provider_go/core/exceptions/app.exception.dart';
import 'package:async_provider_go/features/auth/data/data_sources/profile.service.dart';
import 'package:async_provider_go/features/auth/data/mappers/profile_error.mapper.dart';
import 'package:async_provider_go/features/auth/domain/models/user_profile.model.dart';
import 'package:async_provider_go/features/auth/domain/repositories/profile.repository.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';


/// Implements [ProfileRepository].
///
/// All Supabase → domain mapping and error handling lives here.
/// Nothing above this layer knows about [ProfileService] or any Supabase types.
class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileService _service;

  ProfileRepositoryImpl(this._service);

  @override
  Future<UserProfile> getProfile(String userId) async {
    try {
      final json = await _service.fetchProfile(userId);
      return UserProfile.fromJson(json);
    } catch (e) {
      throw AppException(ProfileErrorMapper.map(e));
    }
  }

  @override
  Future<void> updateDisplayName(String userId, String name) async {
    try {
      await _service.updateDisplayName(userId, name);
    } catch (e) {
      throw AppException(ProfileErrorMapper.map(e));
    }
  }

  /// Uploads [bytes] to storage then updates the DB.
  ///
  /// If the DB update fails after a successful storage upload, the just-
  /// uploaded file is deleted as a rollback to prevent orphaned objects.
  @override
  Future<String> uploadAvatar(
    String userId,
    String ext,
    Uint8List bytes,
  ) async {
    // ── Step 0: Compress before upload ────────────────────────────────────
    Uint8List compressed = bytes; // default to original
    try {
      final result = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 512,
        minHeight: 512,
        quality: 85,
        format: ext.toLowerCase() == 'png'
            ? CompressFormat.png
            : CompressFormat.jpeg,
      );
      compressed = result; // overwrite only on success
    } catch (_) {
      // Compression is best-effort — original bytes already assigned above.
    }

    // ── Step 1: Upload to storage ──────────────────────────────────────────
    try {
      await _service.uploadAvatarBinary(userId, ext, compressed);
    } catch (e) {
      throw AppException(ProfileErrorMapper.map(e));
    }

    // ── Step 2: Persist URL in DB ──────────────────────────────────────────
    final publicUrl = _service.getPublicAvatarUrl(userId, ext);
    try {
      await _service.updateAvatarUrl(userId, publicUrl);
    } catch (e) {
      try {
        await _service.deleteAvatarFiles(userId);
      } catch (_) {}
      throw AppException(ProfileErrorMapper.map(e));
    }

    return publicUrl;
  }
  /// Deletes the avatar from storage then clears the DB field.
  ///
  /// Storage deletion is attempted first. If it fails, the DB is not updated
  /// so the state remains consistent — the UI will still show the existing
  /// avatar rather than a broken state.
  @override
  Future<void> removeAvatar(String userId) async {
    // ── Step 1: Delete from storage ────────────────────────────────────────
    try {
      await _service.deleteAvatarFiles(userId);
    } catch (e) {
      throw AppException(ProfileErrorMapper.map(e));
    }

    // ── Step 2: Clear URL in DB ────────────────────────────────────────────
    try {
      await _service.clearAvatarUrl(userId);
    } catch (e) {
      // Storage is already clean — the orphan risk here is a stale DB pointer
      // rather than a stale storage file. Surface the error so the UI retries.
      throw AppException(ProfileErrorMapper.map(e));
    }
  }

  @override
  Future<void> deleteAccount(String userId) async {
    try {
      await _service.callDeleteAccount();
    } catch (e) {
      throw AppException(ProfileErrorMapper.map(e));
    }
  }
}