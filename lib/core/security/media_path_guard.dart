import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Enforces strict local media path confinement (`<appDocs>/entry_images/`),
/// safe `photoId` validation, and same-origin remote photo URL checks.
class MediaPathGuard {
  static final RegExp validPhotoIdRegex = RegExp(r'^[A-Za-z0-9_-]+$');

  static bool isValidPhotoId(String id) {
    return id.isNotEmpty && validPhotoIdRegex.hasMatch(id);
  }

  static bool isRemoteImageRef(String ref) {
    final trimmed = ref.trim();
    return trimmed.startsWith('/api/') ||
        trimmed.startsWith('http://') ||
        trimmed.startsWith('https://');
  }

  /// Checks raw path portion BEFORE `Uri.parse` normalizes `..` or `.` segments.
  static bool _hasRawTraversalSegments(String rawUrl) {
    final withoutFragment = rawUrl.split('#').first;
    final withoutQuery = withoutFragment.split('?').first;
    final decoded = Uri.decodeFull(withoutQuery);
    if (withoutQuery.contains('\\') || decoded.contains('\\')) return true;

    String pathOnly = decoded;
    if (pathOnly.startsWith('http://') || pathOnly.startsWith('https://')) {
      final schemeEnd = pathOnly.indexOf('://') + 3;
      final slashIdx = pathOnly.indexOf('/', schemeEnd);
      pathOnly = slashIdx >= 0 ? pathOnly.substring(slashIdx) : '';
    }

    final rawSegments = pathOnly.split('/');
    for (final seg in rawSegments) {
      if (seg == '..' || seg == '.') return true;
    }
    return false;
  }

  /// Extracts and validates the trailing photo ID segment from a remote photo URL/path.
  /// Returns `null` if the ID contains path traversal or disallowed characters.
  static String? extractValidatedPhotoId(String remoteRef) {
    final trimmed = remoteRef.trim();
    if (trimmed.isEmpty || trimmed.contains('\u0000') || _hasRawTraversalSegments(trimmed)) {
      return null;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.pathSegments.isEmpty) return null;
    if (uri.pathSegments.any((seg) => seg == '..' || seg == '.')) return null;

    final rawLast = uri.pathSegments.lastWhere(
      (s) => s.isNotEmpty,
      orElse: () => '',
    );
    if (rawLast.isEmpty) return null;

    return isValidPhotoId(rawLast) ? rawLast : null;
  }

  /// Resolves `<appDocs>/entry_images` canonical path, returning `null` if unavailable.
  static Future<String?> resolveEntryImagesDirPath({String? overrideDirPath}) async {
    if (overrideDirPath != null && overrideDirPath.trim().isNotEmpty) {
      return p.canonicalize(overrideDirPath);
    }
    try {
      final appDir = await getApplicationDocumentsDirectory();
      return p.canonicalize(p.join(appDir.path, 'entry_images'));
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Ensures `<appDocs>/entry_images` exists and returns it.
  static Future<Directory> ensureEntryImagesDir({String? overrideDirPath}) async {
    final dirPath = await resolveEntryImagesDirPath(overrideDirPath: overrideDirPath);
    if (dirPath == null) {
      throw StateError('Unable to resolve application entry_images directory');
    }
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Returns `true` ONLY when [rawPath] canonicalizes strictly inside [entryImagesDirPath].
  static bool isPathWithinEntryImages(String rawPath, String entryImagesDirPath) {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || trimmed.contains('\u0000')) return false;
    if (trimmed.startsWith('file://')) return false;
    if (isRemoteImageRef(trimmed)) return false;

    try {
      final canonicalDir = p.canonicalize(entryImagesDirPath);
      final canonicalTarget = p.canonicalize(trimmed);
      return p.isWithin(canonicalDir, canonicalTarget);
    } catch (_) {
      return false;
    }
  }

  /// Verifies that a remote image reference is either a safe relative `/api/...` path
  /// or an absolute `http(s)://` URL matching the configured backend origin.
  static bool isAllowedRemoteImageUrl(String rawUrl, String configuredBaseUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty ||
        trimmed.contains('\u0000') ||
        trimmed.contains('\\') ||
        RegExp(r'[\r\n\s]').hasMatch(trimmed)) {
      return false;
    }
    if (_hasRawTraversalSegments(trimmed)) {
      return false;
    }

    if (trimmed.startsWith('/api/')) {
      if (trimmed.startsWith('//')) return false;
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.hasScheme || uri.host.isNotEmpty) return false;
      if (uri.pathSegments.any((seg) => seg == '..' || seg == '.')) return false;
      if (uri.path.contains('/media/photos/')) {
        return extractValidatedPhotoId(trimmed) != null;
      }
      return true;
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      final baseUri = Uri.tryParse(configuredBaseUrl.trim());
      if (uri == null || baseUri == null) return false;
      if ((uri.scheme != 'http' && uri.scheme != 'https') ||
          (baseUri.scheme != 'http' && baseUri.scheme != 'https')) {
        return false;
      }
      if (uri.host.isEmpty || baseUri.host.isEmpty) return false;
      if (uri.scheme != baseUri.scheme ||
          uri.host.toLowerCase() != baseUri.host.toLowerCase() ||
          uri.port != baseUri.port) {
        return false;
      }
      if (uri.pathSegments.any((seg) => seg == '..' || seg == '.')) return false;
      if (uri.path.contains('/media/photos/')) {
        return extractValidatedPhotoId(uri.path) != null;
      }
      return true;
    }

    return false;
  }

  /// Strips any `access_token` query parameter from a remote image reference if present.
  static String stripAccessTokenQuery(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasQuery) return trimmed;
    if (!uri.queryParameters.containsKey('access_token')) return trimmed;

    final filtered = Map<String, String>.from(uri.queryParameters)
      ..remove('access_token');

    if (filtered.isEmpty) {
      if (uri.hasScheme) {
        return Uri(
          scheme: uri.scheme,
          userInfo: uri.userInfo.isEmpty ? null : uri.userInfo,
          host: uri.host,
          port: uri.hasPort ? uri.port : null,
          path: uri.path,
          fragment: uri.hasFragment ? uri.fragment : null,
        ).toString();
      }
      return uri.hasFragment ? '${uri.path}#${uri.fragment}' : uri.path;
    }

    return uri.replace(queryParameters: filtered).toString();
  }

  /// Resolves `<appDocs>/entry_audio` canonical path, returning `null` if unavailable.
  static Future<String?> resolveEntryAudioDirPath({String? overrideDirPath}) async {
    if (overrideDirPath != null && overrideDirPath.trim().isNotEmpty) {
      return p.canonicalize(overrideDirPath);
    }
    try {
      final appDir = await getApplicationDocumentsDirectory();
      return p.canonicalize(p.join(appDir.path, 'entry_audio'));
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Ensures `<appDocs>/entry_audio` exists and returns it.
  static Future<Directory> ensureEntryAudioDir({String? overrideDirPath}) async {
    final dirPath = await resolveEntryAudioDirPath(overrideDirPath: overrideDirPath);
    if (dirPath == null) {
      throw StateError('Unable to resolve application entry_audio directory');
    }
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Returns `true` ONLY when [rawPath] canonicalizes strictly inside [entryAudioDirPath].
  static bool isPathWithinEntryAudio(String rawPath, String entryAudioDirPath) {
    return isPathWithinEntryImages(rawPath, entryAudioDirPath);
  }

  /// Validates that an audio download URL/path is either `/api/v1/media/audio/<valid_id>`
  /// or a same-origin `http(s)://` URL pointing to `/api/v1/media/audio/<valid_id>`.
  static bool isAllowedRemoteAudioUrl(String rawUrl, String configuredBaseUrl) {
    if (!isAllowedRemoteImageUrl(rawUrl, configuredBaseUrl)) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.path.contains('/media/audio/')) return false;
    return extractValidatedPhotoId(rawUrl) != null;
  }

  /// Filters an imported/synced `images` list to retain only confined local paths
  /// inside `<appDocs>/entry_images/` and valid same-origin / relative API URLs.
  static Future<List<String>> sanitizeImageReferences(
    List<String> rawImages, {
    String? entryImagesDirOverride,
    String configuredBaseUrl = '',
  }) async {
    if (rawImages.isEmpty) return const [];
    final dirPath = await resolveEntryImagesDirPath(overrideDirPath: entryImagesDirOverride);
    final sanitized = <String>[];

    for (final raw in rawImages) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;

      if (isRemoteImageRef(trimmed)) {
        if (isAllowedRemoteImageUrl(trimmed, configuredBaseUrl)) {
          sanitized.add(stripAccessTokenQuery(trimmed));
        }
      } else if (dirPath != null && isPathWithinEntryImages(trimmed, dirPath)) {
        sanitized.add(p.canonicalize(trimmed));
      }
    }
    return sanitized;
  }
}
