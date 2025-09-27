import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Config {
  Config._();
  static final Config instance = Config._();

  late final String baseUrl;
  late final String backendUrl;

  static const String _boxName = 'config_box';
  static const String _tokenKey = 'auth_token';
  static const String _emailKey = 'user_email';
  static const String _userIdKey = 'user_id';

  // Secure storage for sensitive data
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  Future<void> load() async {
    baseUrl = dotenv.get(
      'BASE_URL',
      fallback: 'https://app.scribehealth.ai/api',
    );
    backendUrl = dotenv.get(
      'BACKEND_URL',
      fallback:
          'https://medinote-backend-staging-616605604904.us-central1.run.app/api',
    );
    await Hive.openBox<String>(_boxName);
    // Preload AUTH_TOKEN from env if none saved yet
    final box = Hive.box<String>(_boxName);
    final current = box.get(_tokenKey);
    final envToken = dotenv.get('AUTH_TOKEN', fallback: '');
    if ((current == null || current.isEmpty) && envToken.isNotEmpty) {
      await box.put(_tokenKey, envToken);
    }
  }

  Future<void> saveAuthToken(String token) async {
    // Save to secure storage
    await _secureStorage.write(key: _tokenKey, value: token);
    // Also save to Hive for backward compatibility
    final box = Hive.box<String>(_boxName);
    await box.put(_tokenKey, token);
  }

  Future<String?> get authTokenOrNull async {
    // Try secure storage first
    return await _secureStorage.read(key: _tokenKey);
  }

  Future<void> saveUserEmail(String email) async {
    final box = Hive.box<String>(_boxName);
    await box.put(_emailKey, email);
  }

  String? get userEmailOrNull {
    final box = Hive.box<String>(_boxName);
    return box.get(_emailKey);
  }

  Future<void> saveUserId(String userId) async {
    final box = Hive.box<String>(_boxName);
    await box.put(_userIdKey, userId);
  }

  String? get userIdOrNull {
    final box = Hive.box<String>(_boxName);
    return box.get(_userIdKey);
  }
}
