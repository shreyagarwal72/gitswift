import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthAccount {
  final String username;
  final String token;

  /// REST base URL this token belongs to. A token is only ever sent here.
  final String apiBase;

  const AuthAccount(
      {required this.username,
      required this.token,
      this.apiBase = 'https://api.github.com'});

  Map<String, dynamic> toJson() =>
      {'username': username, 'token': token, 'api': apiBase};

  factory AuthAccount.fromJson(Map<String, dynamic> json) => AuthAccount(
        username: (json['username'] ?? '').toString(),
        token: (json['token'] ?? '').toString(),
        apiBase: (json['api'] ?? 'https://api.github.com').toString(),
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
  static const _tokenKey = 'gitswift_pat_token';
  static const _usernameKey = 'gitswift_username';
  static const _accountsKey = 'gitswift_accounts';

  final FlutterSecureStorage _storage;
  final Dio _oauthDio = Dio(
    BaseOptions(
      headers: {'Accept': 'application/json'},
      connectTimeout: const Duration(seconds: 10),
    ),
  );

  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<String?> getToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      // Unreadable encrypted storage (e.g. restored backup): start fresh.
      await _storage.deleteAll();
      return null;
    }
  }

  Future<String> getApiBase() async =>
      await _storage.read(key: 'gitswift_api') ?? 'https://api.github.com';

  Future<String?> getUsername() => _storage.read(key: _usernameKey);

  Future<List<AuthAccount>> getAccounts() async {
    final raw = await _storage.read(key: _accountsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => AuthAccount.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveSession({
    required String token,
    required String username,
    String apiBase = 'https://api.github.com',
  }) async {
    await _storage.write(key: 'gitswift_api', value: apiBase);
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _usernameKey, value: username);

    final accounts = await getAccounts();
    accounts.removeWhere(
        (a) => a.username == username && a.apiBase == apiBase);
    accounts.insert(0,
        AuthAccount(username: username, token: token, apiBase: apiBase));
    await _storage.write(
      key: _accountsKey,
      value: jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
  }

  Future<void> switchAccount(AuthAccount account) async {
    await _storage.write(key: 'gitswift_api', value: account.apiBase);
    await _storage.write(key: _tokenKey, value: account.token);
    await _storage.write(key: _usernameKey, value: account.username);
  }

  /// Set at build time: --dart-define=OAUTH_CLIENT_ID=xxx
  static const clientId = String.fromEnvironment('OAUTH_CLIENT_ID');

  static const scopes = 'repo workflow notifications read:user user:email '
      'read:org gist project security_events codespace delete_repo '
      'admin:public_key admin:gpg_key read:packages';

  Future<DeviceCode> requestDeviceCode() async {
    final res = await _oauthDio.post(
      'https://github.com/login/device/code',
      data: {'client_id': clientId, 'scope': scopes},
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

  /// Removes the account and its token. Returns the next account, if any.
  Future<AuthAccount?> removeAccount(String username) async {
    final accounts = await getAccounts();
    accounts.removeWhere((a) => a.username == username);
    await _storage.write(
      key: _accountsKey,
      value: jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
    if (await getUsername() != username) return null;
    if (accounts.isEmpty) {
      await signOut();
      return null;
    }
    await switchAccount(accounts.first);
    return accounts.first;
  }

  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _usernameKey);
    await _storage.delete(key: 'gitswift_api');
  }
}
