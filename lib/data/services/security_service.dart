import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import '../../domain/models/finance_models.dart';

class SecurityService {
  SecurityService._();
  static final SecurityService instance = SecurityService._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final LocalAuthentication _auth = LocalAuthentication();

  static const _pinKey = 'munim_app_pin';

  String _providerKeyName(AiProviderType provider) => 'munim_key_${provider.name}';

  Future<void> saveApiKey(AiProviderType provider, String apiKey) async {
    if (apiKey.trim().isEmpty) {
      await _storage.delete(key: _providerKeyName(provider));
    } else {
      await _storage.write(key: _providerKeyName(provider), value: apiKey.trim());
    }
  }

  Future<String?> getApiKey(AiProviderType provider) =>
      _storage.read(key: _providerKeyName(provider));

  Future<void> savePin(String pin) => _storage.write(key: _pinKey, value: pin);

  Future<String?> getPin() => _storage.read(key: _pinKey);

  Future<void> clearPin() => _storage.delete(key: _pinKey);

  Future<bool> verifyPin(String input) async {
    final stored = await getPin();
    return stored != null && stored == input;
  }

  Future<bool> canUseBiometrics() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateBiometric() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock MunimAI to access your financial ledger',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
