import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthAccount {
  final String username;
  final String token;

  const AuthAccount({required this.username, required this.token});

  Map<String, dynamic> toJson() => {'username': username, 'token': token};

  factory AuthAccount.fromJson(Map<String, dynamic> json) => AuthAccount(
        username: (json['username'] ?? '').toString(),
        token: (json['token'] ?? '').toString(),
      );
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

  Future<String?> getToken() => _storage.read(key: _tokenKey);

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
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _usernameKey, value: username);

    final accounts = await getAccounts();
    accounts.removeWhere((a) => a.username == username);
    accounts.insert(0, AuthAccount(username: username, token: token));
    await _storage.write(
      key: _accountsKey,
      value: jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
  }

  Future<void> switchAccount(AuthAccount account) async {
    await _storage.write(key: _tokenKey, value: account.token);
    await _storage.write(key: _usernameKey, value: account.username);
  }

  /// GitHub OAuth Device Flow: Step 1 - Request device & user verification code.
  Future<Map<String, dynamic>> requestDeviceCode(String clientId) async {
    final res = await _oauthDio.post(
      'https://github.com/login/device/code',
      data: {'client_id': clientId, 'scope': 'repo notifications read:user gist'},
    );
    return Map<String, dynamic>.from(res.data);
  }

  /// GitHub OAuth Device Flow: Step 2 - Poll for access token.
  Future<String?> pollDeviceToken(String clientId, String deviceCode) async {
    final res = await _oauthDio.post(
      'https://github.com/login/oauth/access_token',
      data: {
        'client_id': clientId,
        'device_code': deviceCode,
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
      },
    );
    return res.data['access_token']?.toString();
  }

  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _usernameKey);
  }
}
