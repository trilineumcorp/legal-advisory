import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Holds session tokens.
///
/// The short-lived access token lives only in memory. The refresh token is
/// persisted in platform secure storage (iOS Keychain / Android Keystore),
/// never in SharedPreferences or logs. See docs/SECURITY.md §2.3.
abstract interface class TokenStorage {
  String? get accessToken;
  set accessToken(String? value);

  Future<String?> readRefreshToken();
  Future<void> writeRefreshToken(String token);

  /// Removes every session token (logout, expiry, revocation). The device
  /// ID is kept.
  Future<void> clear();

  /// A random ID for this installation, sent with sign-in so the user can
  /// recognise the device in their session list. Not a secret.
  Future<String> deviceId();
}

/// Production implementation backed by flutter_secure_storage.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
          );

  final FlutterSecureStorage _storage;
  String? _deviceId;

  @override
  String? accessToken;

  @override
  Future<String?> readRefreshToken() => _storage.read(key: StorageKeys.refreshToken);

  @override
  Future<void> writeRefreshToken(String token) =>
      _storage.write(key: StorageKeys.refreshToken, value: token);

  @override
  Future<void> clear() async {
    accessToken = null;
    await _storage.delete(key: StorageKeys.refreshToken);
  }

  @override
  Future<String> deviceId() async {
    if (_deviceId != null) return _deviceId!;
    var id = await _storage.read(key: StorageKeys.deviceId);
    if (id == null || id.isEmpty) {
      id = newDeviceId();
      await _storage.write(key: StorageKeys.deviceId, value: id);
    }
    return _deviceId = id;
  }
}

/// In-memory implementation for tests.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage({this.accessToken, String? refreshToken}) : _refreshToken = refreshToken;

  String? _refreshToken;

  @override
  String? accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> writeRefreshToken(String token) async => _refreshToken = token;

  @override
  Future<void> clear() async {
    accessToken = null;
    _refreshToken = null;
  }

  @override
  Future<String> deviceId() async => 'test-device';
}

/// 32 random hex characters from a secure source.
String newDeviceId() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => SecureTokenStorage());
