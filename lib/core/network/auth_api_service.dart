import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../security/secure_storage_service.dart';
import 'sync_service.dart';

class PkcePair {
  final String verifier;
  final String challenge;
  final String method;

  const PkcePair({
    required this.verifier,
    required this.challenge,
    this.method = 'S256',
  });
}

class QuickLoginPayload {
  final String serverUrl;
  final String token;

  const QuickLoginPayload({
    required this.serverUrl,
    required this.token,
  });
}

class OAuthStartResult {
  final String provider;
  final String authorizationUrl;
  final String state;
  final PkcePair pkce;
  final String redirectUri;

  const OAuthStartResult({
    required this.provider,
    required this.authorizationUrl,
    required this.state,
    required this.pkce,
    required this.redirectUri,
  });
}

class ApiTokenItem {
  final String id;
  final String name;
  final String tokenPrefix;
  final List<String> scopes;
  final int? lastUsedAt;
  final int? expiresAt;
  final bool isRevoked;
  final int createdAt;

  const ApiTokenItem({
    required this.id,
    required this.name,
    required this.tokenPrefix,
    required this.scopes,
    this.lastUsedAt,
    this.expiresAt,
    required this.isRevoked,
    required this.createdAt,
  });

  factory ApiTokenItem.fromJson(Map<String, dynamic> json) {
    return ApiTokenItem(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      tokenPrefix: (json['token_prefix'] as String?) ?? '',
      scopes: ((json['scopes'] as List<dynamic>?) ?? [])
          .map((s) => s.toString())
          .toList(),
      lastUsedAt: (json['last_used_at'] as num?)?.toInt(),
      expiresAt: (json['expires_at'] as num?)?.toInt(),
      isRevoked: json['is_revoked'] == true,
      createdAt: (json['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class CreatedApiToken {
  final ApiTokenItem info;
  final String rawToken;

  const CreatedApiToken({required this.info, required this.rawToken});

  factory CreatedApiToken.fromJson(Map<String, dynamic> json) {
    return CreatedApiToken(
      info: ApiTokenItem.fromJson(json),
      rawToken: (json['raw_token'] as String?) ?? '',
    );
  }
}

class ActiveSessionItem {
  final String id;
  final String jti;
  final String? clientId;
  final String tokenClass;
  final List<String> scopes;
  final int createdAt;
  final int expiresAt;

  const ActiveSessionItem({
    required this.id,
    required this.jti,
    this.clientId,
    required this.tokenClass,
    required this.scopes,
    required this.createdAt,
    required this.expiresAt,
  });

  factory ActiveSessionItem.fromJson(Map<String, dynamic> json) {
    return ActiveSessionItem(
      id: (json['id'] as String?) ?? '',
      jti: (json['jti'] as String?) ?? '',
      clientId: json['client_id'] as String?,
      tokenClass: (json['token_class'] as String?) ?? 'interactive',
      scopes: ((json['scopes'] as List<dynamic>?) ?? [])
          .map((s) => s.toString())
          .toList(),
      createdAt: (json['created_at'] as num?)?.toInt() ?? 0,
      expiresAt: (json['expires_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class AuthApiService {
  static final AuthApiService instance = AuthApiService._internal();
  AuthApiService._internal();

  static const String defaultMobileRedirectUri = 'pawsitive://oauth/callback';
  static const String _refreshTokenKey = 'auth_refresh_token';
  static const MethodChannel _securityChannel =
      MethodChannel('com.enzomtp.pawsitive/security');
  static final Random _rng = Random.secure();

  static const List<({String id, String label, String description})> availableScopes = [
    (
      id: 'diary:sync',
      label: 'Diary Sync',
      description: 'Full two-way sync for entries, photos, tags, settings & E2EE slots',
    ),
    (
      id: 'diary:read',
      label: 'Diary Read-Only',
      description: 'Read-only access to entries, tags, photos & E2EE slots',
    ),
    (
      id: 'telemetry:write',
      label: 'Telemetry Write',
      description: 'Ingest live wearable heart rate & sensor telemetry',
    ),
    (
      id: 'telemetry:read',
      label: 'Telemetry Read',
      description: 'Read live & historical heart rate data',
    ),
    (
      id: 'backup:export',
      label: 'Backup Export',
      description: 'Export encrypted account backup snapshots',
    ),
    (
      id: '*',
      label: 'Full Access (*)',
      description: 'Full administrative account access including token management',
    ),
  ];

  /// Generates a cryptographic RFC 7636 PKCE verifier + SHA-256 S256 challenge.
  static Future<PkcePair> generatePkcePair() async {
    final raw = List<int>.generate(32, (_) => _rng.nextInt(256));
    final verifier = base64UrlEncode(raw).replaceAll('=', '');
    final digest = await Sha256().hash(utf8.encode(verifier));
    final challenge = base64UrlEncode(digest.bytes).replaceAll('=', '');
    return PkcePair(verifier: verifier, challenge: challenge);
  }

  /// Parses a QR-code or quick-login URI/JSON payload:
  /// - `pawsitive://login?server=https://...&token=paw_pat_...`
  /// - `{"server_url": "https://...", "token": "paw_pat_..."}`
  static QuickLoginPayload? parseQuickLoginPayload(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          final server = (decoded['server_url'] ??
                  decoded['server'] ??
                  decoded['base_url'] ??
                  decoded['url'] ??
                  '')
              .toString()
              .trim();
          final token = (decoded['token'] ??
                  decoded['access_token'] ??
                  decoded['pat'] ??
                  '')
              .toString()
              .trim();
          if (SyncService.isValidServerUrl(server) && token.isNotEmpty) {
            return QuickLoginPayload(serverUrl: server, token: token);
          }
        }
      } catch (_) {
        return null;
      }
      return null;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.scheme.toLowerCase() == 'pawsitive') {
      final server = (uri.queryParameters['server'] ??
              uri.queryParameters['server_url'] ??
              uri.queryParameters['url'] ??
              '')
          .trim();
      final token = (uri.queryParameters['token'] ??
              uri.queryParameters['pat'] ??
              uri.queryParameters['access_token'] ??
              '')
          .trim();
      if (SyncService.isValidServerUrl(server) && token.isNotEmpty) {
        return QuickLoginPayload(serverUrl: server, token: token);
      }
    }
    return null;
  }

  static String _rootUrl(String rawBaseUrl) {
    var trimmed = rawBaseUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.endsWith('/api/v1')) {
      return trimmed.substring(0, trimmed.length - 7);
    }
    return trimmed;
  }

  /// Opens an external `https?://` URL in the system browser via native MethodChannel.
  Future<bool> openExternalBrowser(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    try {
      final ok = await _securityChannel.invokeMethod<bool>('openBrowserUrl', {'url': url});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Starts an OAuth2 PKCE authorization flow for `voidauth`, `google`, or `discord`.
  Future<OAuthStartResult> startOAuthFlow({
    required String baseUrl,
    required String provider,
    String redirectUri = defaultMobileRedirectUri,
    http.Client? client,
  }) async {
    if (!(await SyncService.instance.isBaseUrlAllowed(baseUrl))) {
      throw Exception('HTTPS is required unless insecure LAN HTTP is enabled');
    }
    final pkce = await generatePkcePair();
    final root = _rootUrl(baseUrl);
    final uri = Uri.parse('$root/api/v1/auth/oauth/$provider/authorize').replace(
      queryParameters: {
        'redirect_uri': redirectUri,
        'code_challenge': pkce.challenge,
        'code_challenge_method': pkce.method,
      },
    );

    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        throw Exception('OAuth provider unavailable (HTTP ${res.statusCode})');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final authUrl = (data['authorization_url'] as String?)?.trim() ?? '';
      final state = (data['state'] as String?)?.trim() ?? '';
      final parsedAuth = Uri.tryParse(authUrl);
      if (parsedAuth == null ||
          (parsedAuth.scheme != 'https' && parsedAuth.scheme != 'http')) {
        throw Exception('Server returned an invalid authorization URL');
      }
      return OAuthStartResult(
        provider: provider,
        authorizationUrl: authUrl,
        state: state,
        pkce: pkce,
        redirectUri: redirectUri,
      );
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Completes an OAuth2 PKCE login using the pasted callback URL or authorization code.
  Future<bool> completeOAuthCallback({
    required String baseUrl,
    required OAuthStartResult session,
    required String codeOrCallbackUrl,
    http.Client? client,
  }) async {
    String code = codeOrCallbackUrl.trim();
    String state = session.state;

    if (code.contains('://') || code.contains('code=')) {
      final parsed = Uri.tryParse(code);
      if (parsed != null && parsed.queryParameters['code'] != null) {
        code = parsed.queryParameters['code']!.trim();
        final returnedState = parsed.queryParameters['state']?.trim();
        if (returnedState != null && returnedState.isNotEmpty) {
          state = returnedState;
        }
      }
    }
    if (code.isEmpty) return false;

    final root = _rootUrl(baseUrl);
    final uri = Uri.parse('$root/api/v1/auth/oauth/${session.provider}/callback');
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'code': code,
              'redirect_uri': session.redirectUri,
              'code_verifier': session.pkce.verifier,
              'state': state,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) return false;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final accessToken = (data['access_token'] as String?)?.trim() ?? '';
      final refreshToken = (data['refresh_token'] as String?)?.trim() ?? '';
      if (accessToken.isEmpty) return false;

      await SyncService.instance.setBaseUrl(baseUrl);
      await SyncService.instance.setToken(accessToken);
      if (refreshToken.isNotEmpty) {
        await SecureStorageService.instance.write(_refreshTokenKey, refreshToken);
      }
      return true;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  Future<(String root, String token)> _requireAuth() async {
    final baseUrl = await SyncService.instance.getBaseUrl();
    final token = (await SyncService.instance.getToken())?.trim() ?? '';
    if (baseUrl.trim().isEmpty || token.isEmpty) {
      throw Exception('Configure Cloud Sync server URL and token first');
    }
    if (!(await SyncService.instance.isBaseUrlAllowed(baseUrl))) {
      throw Exception('HTTPS is required unless insecure LAN HTTP is enabled');
    }
    return (_rootUrl(baseUrl), token);
  }

  /// Lists all Personal Access Tokens (`GET /api/v1/auth/tokens`).
  Future<List<ApiTokenItem>> listTokens({http.Client? client}) async {
    final (root, token) = await _requireAuth();
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient.get(
        Uri.parse('$root/api/v1/auth/tokens'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        throw Exception('Unable to load API tokens (HTTP ${res.statusCode})');
      }
      final list = jsonDecode(res.body) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ApiTokenItem.fromJson)
          .toList();
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Creates a new Scoped Personal Access Token (`POST /api/v1/auth/tokens`).
  Future<CreatedApiToken> createToken({
    required String name,
    required List<String> scopes,
    int? expiresInDays,
    http.Client? client,
  }) async {
    final (root, token) = await _requireAuth();
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient
          .post(
            Uri.parse('$root/api/v1/auth/tokens'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'name': name.trim(),
              'scopes': scopes,
              if (expiresInDays != null) 'expires_in_days': expiresInDays,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 201 && res.statusCode != 200) {
        throw Exception('Failed to create API token (HTTP ${res.statusCode})');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return CreatedApiToken.fromJson(data);
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Revokes a Personal Access Token (`DELETE /api/v1/auth/tokens/{token_id}`).
  Future<bool> revokeToken(String tokenId, {http.Client? client}) async {
    final (root, token) = await _requireAuth();
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient.delete(
        Uri.parse('$root/api/v1/auth/tokens/${Uri.encodeComponent(tokenId)}'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      return res.statusCode == 204 || res.statusCode == 200;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Lists active refresh sessions (`GET /api/v1/auth/sessions`).
  Future<List<ActiveSessionItem>> listSessions({http.Client? client}) async {
    final (root, token) = await _requireAuth();
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient.get(
        Uri.parse('$root/api/v1/auth/sessions'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        throw Exception('Unable to load active sessions (HTTP ${res.statusCode})');
      }
      final decoded = jsonDecode(res.body);
      final rawList = decoded is Map<String, dynamic>
          ? (decoded['sessions'] as List<dynamic>? ?? [])
          : (decoded is List<dynamic> ? decoded : const []);
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(ActiveSessionItem.fromJson)
          .toList();
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Revokes all active sessions (`POST /api/v1/auth/sessions/revoke-all`).
  Future<int> revokeAllSessions({http.Client? client}) async {
    final (root, token) = await _requireAuth();
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient.post(
        Uri.parse('$root/api/v1/auth/sessions/revoke-all'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        throw Exception('Unable to revoke sessions (HTTP ${res.statusCode})');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['revoked_count'] as num?)?.toInt() ?? 0;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
