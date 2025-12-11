// lib/core/services/sb.dart
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:universal_io/io.dart' as universal_io; // safe on all platforms
import '../../core/types.dart';

/// Convenience entrypoint for Supabase across the app.
/// Call [SB.init] in `main()` before running the app.
class SB {
  static bool ready = false;

  /// Global client shortcut
  static SupabaseClient get I => Supabase.instance.client;

  /// Initialize Supabase. If it fails, we keep the app alive
  /// and just log; UI can show a friendly message.
  static Future<void> init({
    required String url,
    required String anonKey,
  }) async {
    try {
      assert(url.startsWith('https://') && url.contains('.supabase.co'));
      assert(anonKey.isNotEmpty && anonKey.length > 20);

      await Supabase.initialize(url: url, anonKey: anonKey);
      ready = true;
      debugPrint('[SB] Supabase initialized');
    } catch (e, st) {
      ready = false;
      debugPrint('[SB] Supabase init FAILED: $e');
      debugPrintStack(stackTrace: st);
      // don’t rethrow: app keeps running
    }
  }

  /// Small helper to run a query and surface a clean error.
  /// Usage:
  ///   final data = await SB.safe(() => SB.I.from('campus').select());
  static Future<T> safe<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (e, st) {
      debugPrint('[SB] query error: $e');
      debugPrintStack(stackTrace: st);
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // STORAGE HELPERS
  // ---------------------------------------------------------------------------

  /// Upload raw bytes to a Supabase Storage bucket.
  ///
  /// [bucket]  : storage bucket name (e.g. 'admissions')
  /// [path]    : path/name inside the bucket (e.g. 'docs/marksheets/abc.pdf')
  /// [bytes]   : file bytes (works on web and mobile)
  /// [upsert]  : overwrite if exists
  ///
  /// Returns public URL if the bucket is public; otherwise returns the object
  /// path you can later exchange for a signed URL.
  static Future<String> uploadBytes({
    required String bucket,
    required String path,
    required Uint8List bytes,
    bool upsert = true,
    bool returnPublicUrlIfPossible = true,
  }) async {
    final storage = I.storage.from(bucket);

    await storage.uploadBinary(
      path,
      bytes,
      fileOptions: const FileOptions(upsert: true),
    );

    if (returnPublicUrlIfPossible) {
      // Will be a valid URL only if the bucket is public
      return storage.getPublicUrl(path);
    }
    return path;
  }

  /// Upload from a local file path (mobile/desktop only).
  /// If you call this on web it will throw (because file paths don't exist on web).
  static Future<String> uploadFilePath({
    required String bucket,
    required String path,
    required String filePath,
    bool upsert = true,
    bool returnPublicUrlIfPossible = true,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('uploadFilePath is not supported on web. Use uploadBytes instead.');
    }

    final storage = I.storage.from(bucket);

    final file = universal_io.File(filePath); // universal_io is safe import
    await storage.upload(
      path,
      file,
      fileOptions: FileOptions(upsert: upsert),
    );

    if (returnPublicUrlIfPossible) {
      return storage.getPublicUrl(path);
    }
    return path;
  }

  /// Get a public URL to a file (works only if bucket/object is public).
  static String publicUrl({
    required String bucket,
    required String path,
  }) {
    return I.storage.from(bucket).getPublicUrl(path);
  }

  /// Create a signed URL (for private buckets). [expiresIn] in seconds.
  static Future<String> signedUrl({
    required String bucket,
    required String path,
    int expiresIn = 3600,
  }) async {
    return I.storage.from(bucket).createSignedUrl(path, expiresIn);
  }
}
