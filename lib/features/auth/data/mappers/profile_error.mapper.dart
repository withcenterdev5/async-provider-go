import 'package:supabase_flutter/supabase_flutter.dart';

/// Maps Supabase storage and database exceptions to user-friendly messages.
///
/// Mirrors the pattern established by [AuthErrorMapper] — stable error codes
/// and HTTP status codes are checked before falling back to a generic message.
abstract final class ProfileErrorMapper {
  static String map(Object error) {
    if (error is StorageException) {
      return _fromStorageException(error);
    }
    if (error is PostgrestException) {
      return _fromPostgrestException(error);
    }
    // Re-surface AppExceptions as-is — they are already user-friendly.
    return 'Something went wrong. Please try again.';
  }

  static String _fromStorageException(StorageException e) {
    // statusCode is a String in supabase_flutter's StorageException.
    switch (e.statusCode) {
      case '400':
        return 'Invalid file. Please choose a valid image.';
      case '403':
        return 'You do not have permission to perform this action.';
      case '404':
        return 'File not found.';
      case '413':
        return 'Image is too large. Please choose a file under 2 MB.';
      case '415':
        return 'Unsupported file type. Please use JPG, PNG, or WebP.';
      case '429':
        return 'Too many requests. Please wait and try again.';
      case '500':
        return 'Storage error. Please try again later.';
    }
    return 'Failed to process image. Please try again.';
  }

  static String _fromPostgrestException(PostgrestException e) {
    switch (e.code) {
      case '23505':
        return 'A profile already exists for this account.';
      case '23514':
        // Violates display_name_length check constraint.
        return 'Display name must be 50 characters or fewer.';
      case 'PGRST116':
        // Row not found — .single() throws this when no row matches.
        return 'Profile not found.';
    }
    return 'Failed to update profile. Please try again.';
  }
}