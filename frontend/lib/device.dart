import 'dart:io';

import 'package:bank_core/bank_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';

/// Keychain on iPhone, Keystore on Android. Holds the tokens, a few settings, and the name and
/// account number for the sign-in screen. Never the PIN.
class PhoneStore implements SecureStore {
  PhoneStore._(this._box);
  final FlutterSecureStorage _box;

  static Future<PhoneStore> open() async {
    const box = FlutterSecureStorage(iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device));
    // The iPhone keychain outlives the app: start clean after a new install.
    final mark = File('${(await getApplicationSupportDirectory()).path}/installed');
    if (!await mark.exists()) {
      await box.deleteAll();
      await mark.create(recursive: true);
    }
    return PhoneStore._(box);
  }

  @override
  Future<String?> read(String key) => _box.read(key: key);
  @override
  Future<void> write(String key, String value) => _box.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _box.delete(key: key);
}

/// Face ID or a fingerprint. It opens the app and nothing else.
class PhoneBiometrics implements Biometrics {
  PhoneBiometrics(this.words);

  /// Turns the reason key into a sentence in the chosen language.
  final String Function(String key) words;
  final _auth = LocalAuthentication();

  @override
  Future<bool> available() async {
    try {
      return await _auth.canCheckBiometrics && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: words(reason),
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on Exception {
      return false; // cancelled, not recognised, or locked by the phone: the PIN still works
    }
  }
}

/// Photos of the card are deleted as soon as they are read, and the face scan writes no file at all. This clears what a
/// crash left behind, and the copies of photos chosen for a QR code. It only looks in the temporary folder of the app, never in the gallery.
Future<void> sweepScans() async {
  try {
    final dir = await getTemporaryDirectory();
    await for (final f in dir.list(recursive: true, followLinks: false)) {
      final kind = f.path.split('.').last.toLowerCase();
      if (f is File && const {'mp4', 'jpg', 'jpeg', 'png', 'webp', 'heic'}.contains(kind)) await f.delete();
    }
  } on FileSystemException {
    return; // tried again on the next start
  }
}

Future<void> deleteQuietly(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException {
    return;
  }
}
