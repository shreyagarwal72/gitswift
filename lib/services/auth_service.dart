import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:app_links/app_links.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

class AuthAccount {
  /// The GitHub login.
  final String username;
  final String token;
  final String avatarUrl;

  /// REST base URL this token belongs to. A token is only ever sent here.
  final String apiBase;

  /// Optional OAuth refresh token for expiring GitHub App / user tokens.
  final String? refreshToken;

  /// Optional UTC expiry timestamp for [token]. Null means non-expiring (e.g.
  /// classic OAuth App `gho_` tokens or classic PATs without expiration).
  final DateTime? expiresAt;

  const AuthAccount({
    required this.username,
    required this.token,
    this.avatarUrl = '',
    this.apiBase = 'https://api.github.com',
    this.refreshToken,
    this.expiresAt,
  });

  /// True when [expiresAt] is set and has already passed.
  bool get isExpired =>
      expiresAt != null && DateTime.now().toUtc().isAfter(expiresAt!);

  /// True when [expiresAt] is within 5 minutes and a [refreshToken] is available.
  bool get needsRefresh =>
      refreshToken != null &&
      refreshToken!.isNotEmpty &&
      expiresAt != null &&
      DateTime.now().toUtc().isAfter(
            expiresAt!.subtract(const Duration(minutes: 5)),
          );

  /// The same login on two servers is two accounts.
  String get id => '$apiBase|${username.toLowerCase()}';

  /// [ref] is an [id], or a bare login as older app versions stored it.
  bool matches(String ref) => ref.contains('|')
      ? ref == id
      : ref.toLowerCase() == username.toLowerCase();

  /// Short name that stays unique across servers. Plain login on github.com,
  /// so data saved by older versions is still found.
  String get label => apiBase == 'https://api.github.com'
      ? username
      : '$username@${Uri.parse(apiBase).host}';

  AuthAccount copyWith({
    String? username,
    String? token,
    String? avatarUrl,
    String? refreshToken,
    DateTime? expiresAt,
  }) =>
      AuthAccount(
        username: username ?? this.username,
        token: token ?? this.token,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        apiBase: apiBase,
        refreshToken: refreshToken ?? this.refreshToken,
        expiresAt: expiresAt ?? this.expiresAt,
      );

  Map<String, dynamic> toJson() => {
        'username': username,
        'token': token,
        'avatar': avatarUrl,
        'api': apiBase,
        if (refreshToken != null && refreshToken!.isNotEmpty)
          'refresh_token': refreshToken,
        if (expiresAt != null) 'expires_at': expiresAt!.toUtc().toIso8601String(),
      };

  factory AuthAccount.fromJson(Map<String, dynamic> json) => AuthAccount(
        username: (json['username'] ?? '').toString(),
        token: (json['token'] ?? '').toString(),
        avatarUrl: (json['avatar'] ?? '').toString(),
        apiBase: (json['api'] ?? 'https://api.github.com').toString(),
        refreshToken: json['refresh_token']?.toString(),
        expiresAt: json['expires_at'] != null
            ? DateTime.tryParse(json['expires_at'].toString())?.toUtc()
            : null,
      );
}

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class DeviceCode {
  final String deviceCode;
  final String userCode;
  final String verificationUri;
  final int expiresIn;
  final int interval;

  const DeviceCode({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUri,
    required this.expiresIn,
    required this.interval,
  });
}

class AuthService {
  // Single-session keys of older versions, read once by [_migrate].
  static const _tokenKey = 'gitswift_pat_token';
  static const _usernameKey = 'gitswift_username';
  static const _apiKey = 'gitswift_api';

  static const _accountsKey = 'gitswift_accounts';
  static const _activeKey = 'gitswift_active';

  static const _savedKey = 'gitswift_saved';

  /// Where [account]'s saved notifications are kept.
  static String savedKey(AuthAccount? account) =>
      '${_savedKey}_${account?.label}';

  final FlutterSecureStorage _storage;
  final Dio _oauthDio = Dio(
    BaseOptions(
      headers: {'Accept': 'application/json'},
      connectTimeout: const Duration(seconds: 10),
    ),
  );

  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<List<AuthAccount>> _readAccounts() async {
    final raw = await _storage.read(key: _accountsKey);
    if (raw == null || raw.isEmpty) return [];
    return [
      for (final e in jsonDecode(raw) as List)
        AuthAccount.fromJson(Map<String, dynamic>.from(e as Map)),
    ];
  }

  Future<void> _writeAccounts(List<AuthAccount> accounts) => _storage.write(
        key: _accountsKey,
        value: jsonEncode([for (final a in accounts) a.toJson()]),
      );

  /// Moves the single stored token into the account list. The old keys go
  /// last, so an interrupted run is simply repeated.
  Future<void> _migrate() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return;
    final account = AuthAccount(
      username: await _storage.read(key: _usernameKey) ?? '',
      token: token,
      apiBase:
          await _storage.read(key: _apiKey) ?? 'https://api.github.com',
    );
    await _upsert(account);
    final saved = await _storage.read(key: _savedKey);
    if (saved != null) {
      await _storage.write(key: savedKey(account), value: saved);
      await _storage.delete(key: _savedKey);
    }
    await _storage.delete(key: _usernameKey);
    await _storage.delete(key: _apiKey);
    await _storage.delete(key: _tokenKey);
  }

  /// Adds or updates [account] and makes it the active one.
  Future<void> _upsert(AuthAccount account) async {
    final accounts = await _readAccounts();
    final at = accounts.indexWhere((a) => a.id == account.id);
    if (at < 0) {
      accounts.add(account);
    } else {
      accounts[at] = account.avatarUrl.isEmpty
          ? account.copyWith(avatarUrl: accounts[at].avatarUrl)
          : account;
    }
    await _writeAccounts(accounts);
    await _storage.write(key: _activeKey, value: account.id);
  }

  Future<List<AuthAccount>> getAccounts() async {
    await _migrate();
    return _readAccounts();
  }

  /// Null when signed out.
  Future<AuthAccount?> activeAccount() async {
    // A failed read must never erase anything: this also runs in background
    // tasks, where one bad read would sign out every account.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final accounts = await getAccounts();
        if (accounts.isEmpty) return null;
        final id = await _storage.read(key: _activeKey);
        return accounts.firstWhere((a) => a.id == id,
            orElse: () => accounts.first);
      } catch (_) {
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
    }
    return null;
  }

  Future<void> saveSession({
    required String token,
    required String username,
    String avatarUrl = '',
    String apiBase = 'https://api.github.com',
  }) async {
    // Only a deliberate sign-in may reset storage that cannot be read at all
    // (e.g. a restored backup).
    try {
      await getAccounts();
    } catch (_) {
      try {
        await getAccounts();
      } catch (_) {
        await _storage.deleteAll();
      }
    }
    await _migrate();
    await _upsert(AuthAccount(
        username: username,
        token: token,
        avatarUrl: avatarUrl,
        apiBase: apiBase));
  }

  Future<void> switchAccount(AuthAccount account) =>
      _storage.write(key: _activeKey, value: account.id);

  /// Fills in what a migrated account lacks. Returns the updated account, or
  /// null if it has been removed meanwhile.
  Future<AuthAccount?> updateProfile(String id,
      {required String username, required String avatarUrl}) async {
    final accounts = await getAccounts();
    final at = accounts.indexWhere((a) => a.id == id);
    if (at < 0) return null;
    final wasActive = await _storage.read(key: _activeKey) == id;
    final next =
        accounts[at].copyWith(username: username, avatarUrl: avatarUrl);
    accounts[at] = next;
    await _writeAccounts(accounts);
    if (wasActive) await _storage.write(key: _activeKey, value: next.id);
    return next;
  }

  /// Set at build time: --dart-define=OAUTH_CLIENT_ID=xxx
  static const clientId = String.fromEnvironment('OAUTH_CLIENT_ID');

  /// Set at build time: --dart-define=OAUTH_CLIENT_SECRET=xxx
  static const clientSecret = String.fromEnvironment('OAUTH_CLIENT_SECRET');

  static const redirectUri = 'gitswift://login-callback';

  /// Asked for at every browser sign-in.
  static const baseScopes = 'repo workflow notifications user '
      'user:email user:follow read:org gist project read:packages';

  /// Asked for only when the person switches them on. Label to scopes.
  static const extraScopes = <String, String>{
    'Manage organizations': 'admin:org',
    'Edit Projects': 'project',
    'Manage Codespaces': 'codespace',
    'Delete repositories': 'delete_repo',
    'Manage SSH and GPG keys': 'admin:public_key admin:gpg_key',
    'Read packages': 'read:packages',
  };

  /// Labels whose scopes are all in the `x-oauth-scopes` header [granted].
  static Set<String> grantedExtras(String? granted) {
    final have = (granted ?? '').split(',').map((s) => s.trim()).toSet();
    return {
      for (final e in extraScopes.entries)
        if (e.value.split(' ').every(have.contains)) e.key,
    };
  }

  /// The scope string for a sign-in with the [extras] labels switched on.
  static String scopesFor(Set<String> extras) => [
        baseScopes,
        for (final e in extraScopes.entries)
          if (extras.contains(e.key)) e.value,
      ].join(' ');

  Future<DeviceCode> requestDeviceCode({Set<String> extras = const {}}) async {
    final res = await _oauthDio.post(
      'https://github.com/login/device/code',
      data: {'client_id': clientId, 'scope': scopesFor(extras)},
    );
    final data = Map<String, dynamic>.from(res.data);
    if (data['error'] != null) {
      throw AuthException(
          (data['error_description'] ?? data['error']).toString());
    }
    return DeviceCode(
      deviceCode: data['device_code'] as String,
      userCode: data['user_code'] as String,
      verificationUri: data['verification_uri'] as String,
      expiresIn: data['expires_in'] as int,
      interval: (data['interval'] ?? 5) as int,
    );
  }

  /// Polls until the user approves. Returns null if [isCancelled] turns true.
  Future<String?> waitForToken(
    DeviceCode code, {
    required bool Function() isCancelled,
  }) async {
    var interval = code.interval;
    final deadline = DateTime.now().add(Duration(seconds: code.expiresIn));
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(Duration(seconds: interval));
      if (isCancelled()) return null;
      final Map<String, dynamic> data;
      try {
        final res = await _oauthDio.post(
          'https://github.com/login/oauth/access_token',
          data: {
            'client_id': clientId,
            'device_code': code.deviceCode,
            'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
          },
        );
        data = Map<String, dynamic>.from(res.data);
      } on DioException {
        // Network often drops while the app is in the background.
        continue;
      }
      if (isCancelled()) return null;
      final token = data['access_token'];
      if (token != null) return token.toString();
      switch (data['error']) {
        case 'authorization_pending':
          break;
        case 'slow_down':
          interval += 5;
          break;
        case 'access_denied':
          throw const AuthException('Sign-in was cancelled on GitHub.');
        case 'expired_token':
          throw const AuthException('The code expired. Try again.');
        default:
          throw AuthException(
              (data['error_description'] ?? 'Sign-in failed.').toString());
      }
    }
    throw const AuthException('The code expired. Try again.');
  }

  /// Browser OAuth2 Authorization Code Flow (modeled on diohub).
  Future<String?> signInWithOAuth2({
    Set<String> extras = const {},
    required bool Function() isCancelled,
  }) async {
    if (clientId.isEmpty) {
      throw const AuthException('OAUTH_CLIENT_ID is not configured.');
    }
    // GitHub's code-for-token exchange needs the secret. Without it GitHub
    // only says "client_id and/or client_secret ... are incorrect", which
    // hides that the build itself is missing it.
    if (clientSecret.isEmpty) {
      throw const AuthException(
          'This build has no OAuth client secret. Rebuild with '
          'OAUTH_CLIENT_SECRET set, or use a token instead.');
    }
    final state = List.generate(
      24,
      (_) => Random.secure().nextInt(36).toRadixString(36),
    ).join();
    final authUri = Uri.https('github.com', '/login/oauth/authorize', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'scope': scopesFor(extras),
      'state': state,
    });

    final completer = Completer<Uri?>();
    late final StreamSubscription<Uri> sub;
    sub = AppLinks().uriLinkStream.listen((uri) {
      if (uri.scheme == 'gitswift' && uri.host == 'login-callback') {
        if (!completer.isCompleted) completer.complete(uri);
      }
    });

    try {
      final opened = await launchUrl(
        authUri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const AuthException('Could not open browser for OAuth.');
      }
      final callback = await completer.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () => null,
      );
      if (isCancelled() || callback == null) return null;
      if (callback.queryParameters['state'] != state) {
        throw const AuthException('OAuth state mismatch. Try again.');
      }
      final error = callback.queryParameters['error'];
      if (error != null) {
        throw AuthException(
          callback.queryParameters['error_description'] ?? error,
        );
      }
      final code = callback.queryParameters['code'];
      if (code == null || code.isEmpty) {
        throw const AuthException('Missing authorization code.');
      }
      final res = await _oauthDio.post(
        'https://github.com/login/oauth/access_token',
        data: {
          'client_id': clientId,
          if (clientSecret.isNotEmpty) 'client_secret': clientSecret,
          'code': code,
          'redirect_uri': redirectUri,
        },
      );
      final data = Map<String, dynamic>.from(res.data);
      final token = data['access_token']?.toString();
      if (token == null || token.isEmpty) {
        if (data['error'] == 'incorrect_client_credentials') {
          throw const AuthException(
              'GitHub rejected the OAuth client ID/secret. The secret baked '
              'into this build does not belong to this client ID. Check the '
              'OAUTH_CLIENT_ID variable and OAUTH_CLIENT_SECRET secret, then '
              'rebuild.');
        }
        throw AuthException(
          (data['error_description'] ?? data['error'] ?? 'OAuth sign-in failed.')
              .toString(),
        );
      }
      return token;
    } finally {
      await sub.cancel();
    }
  }

  /// Deletes what was saved on the device for [account].
  Future<void> forgetData(AuthAccount account) =>
      _storage.delete(key: savedKey(account));

  /// Removes the account and its token. Returns the account that is active
  /// afterwards, or null when none is left.
  Future<AuthAccount?> removeAccount(String id) async {
    final active = await activeAccount();
    final accounts = await getAccounts();
    accounts.removeWhere((a) => a.id == id);
    await _writeAccounts(accounts);
    if (accounts.isEmpty) {
      await _storage.delete(key: _activeKey);
      return null;
    }
    final next = accounts.firstWhere((a) => a.id == active?.id,
        orElse: () => accounts.first);
    await switchAccount(next);
    return next;
  }
}
