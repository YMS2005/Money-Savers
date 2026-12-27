import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal async key/value contract so the app can talk to either
/// [SharedPreferences] or the OS keystore-backed secure storage, and so tests
/// can swap in memory instead of real platform channels.
abstract class KeyValueStore {
  Future<String?> getString(String key);
  Future<double?> getDouble(String key);
  Future<bool?> getBool(String key);
  Future<void> setString(String key, String value);
  Future<void> setDouble(String key, double value);
  Future<void> setBool(String key, bool value);
  Future<void> remove(String key);
  Future<bool> containsKey(String key);
}

/// Plain preferences: profile text, photos, and UI settings.
class PrefsStore implements KeyValueStore {
  @override
  Future<String?> getString(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<double?> getDouble(String key) async =>
      (await SharedPreferences.getInstance()).getDouble(key);

  @override
  Future<bool?> getBool(String key) async =>
      (await SharedPreferences.getInstance()).getBool(key);

  @override
  Future<void> setString(String key, String value) async =>
      (await SharedPreferences.getInstance()).setString(key, value);

  @override
  Future<void> setDouble(String key, double value) async =>
      (await SharedPreferences.getInstance()).setDouble(key, value);

  @override
  Future<void> setBool(String key, bool value) async =>
      (await SharedPreferences.getInstance()).setBool(key, value);

  @override
  Future<void> remove(String key) async =>
      (await SharedPreferences.getInstance()).remove(key);

  @override
  Future<bool> containsKey(String key) async =>
      (await SharedPreferences.getInstance()).containsKey(key);
}

/// Encrypted storage for money data and the app PIN.
///
/// On Android this is backed by EncryptedSharedPreferences (AES keys held in
/// the hardware-backed keystore), so the values are not readable from a plain
/// `shared_prefs` dump.
class SecureStore implements KeyValueStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<String?> getString(String key) => _storage.read(key: key);

  @override
  Future<double?> getDouble(String key) async {
    final raw = await _storage.read(key: key);
    return raw == null ? null : double.tryParse(raw);
  }

  @override
  Future<bool?> getBool(String key) async {
    final raw = await _storage.read(key: key);
    return raw == null ? null : raw == 'true';
  }

  @override
  Future<void> setString(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> setDouble(String key, double value) =>
      _storage.write(key: key, value: value.toString());

  @override
  Future<void> setBool(String key, bool value) =>
      _storage.write(key: key, value: value.toString());

  @override
  Future<void> remove(String key) => _storage.delete(key: key);

  @override
  Future<bool> containsKey(String key) async =>
      await _storage.read(key: key) != null;
}

/// In-memory store used by tests.
class MemoryStore implements KeyValueStore {
  final Map<String, Object?> _values = {};

  @override
  Future<String?> getString(String key) async {
    final value = _values[key];
    return value is String ? value : null;
  }

  @override
  Future<double?> getDouble(String key) async {
    final value = _values[key];
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  @override
  Future<bool?> getBool(String key) async {
    final value = _values[key];
    if (value is bool) return value;
    if (value is String) return value == 'true';
    return null;
  }

  @override
  Future<void> setString(String key, String value) async =>
      _values[key] = value;

  @override
  Future<void> setDouble(String key, double value) async =>
      _values[key] = value;

  @override
  Future<void> setBool(String key, bool value) async => _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);

  @override
  Future<bool> containsKey(String key) async => _values.containsKey(key);
}
