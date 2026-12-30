import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase client identifiers are public app configuration, not API secrets.
/// Restrict the project's API key and enforce App Check in Firebase Console.
class FirebaseRuntimeConfig {
  FirebaseRuntimeConfig._();

  static const _apiKey = String.fromEnvironment('LOOPLOOM_FIREBASE_API_KEY');
  static const _projectId = String.fromEnvironment(
    'LOOPLOOM_FIREBASE_PROJECT_ID',
  );
  static const _senderId = String.fromEnvironment(
    'LOOPLOOM_FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _androidAppId = String.fromEnvironment(
    'LOOPLOOM_FIREBASE_ANDROID_APP_ID',
  );
  static const _webAppId = String.fromEnvironment(
    'LOOPLOOM_FIREBASE_WEB_APP_ID',
  );
  static const _webAuthDomain = String.fromEnvironment(
    'LOOPLOOM_FIREBASE_WEB_AUTH_DOMAIN',
  );
  static const _webRecaptchaSiteKey = String.fromEnvironment(
    'LOOPLOOM_FIREBASE_WEB_RECAPTCHA_SITE_KEY',
  );
  static const _debugAppCheck = bool.fromEnvironment('LOOPLOOM_APPCHECK_DEBUG');

  /// Account checks run against Firebase emulators on this computer, with a
  /// made-up project. Release builds always ignore this setting.
  static const usesLocalFirebase =
      !kReleaseMode && bool.fromEnvironment('REASONMINT_LOCAL_FIREBASE');

  static FirebaseOptions? get currentPlatformOptions {
    if (usesLocalFirebase) {
      return const FirebaseOptions(
        apiKey: 'local-only',
        appId: '1:1:web:1',
        messagingSenderId: '1',
        projectId: 'demo-reasonmint',
      );
    }
    if (_apiKey.isEmpty || _projectId.isEmpty || _senderId.isEmpty) {
      return null;
    }
    final appId = switch ((kIsWeb, defaultTargetPlatform)) {
      (true, _) => _webAppId,
      (false, TargetPlatform.android) => _androidAppId,
      _ => '',
    };
    final needsWebSiteKey =
        kIsWeb &&
        !kDebugMode &&
        !_debugAppCheck &&
        _webRecaptchaSiteKey.isEmpty;
    if (appId.isEmpty || needsWebSiteKey) {
      return null;
    }
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain: kIsWeb && _webAuthDomain.isNotEmpty ? _webAuthDomain : null,
    );
  }

  static bool get isConfigured => currentPlatformOptions != null;

  static Future<void>? _starting;

  /// The catalog and an account can both ask at once; only one connects.
  static Future<void> initialize() =>
      _starting ??= _initialize().onError((Object error, StackTrace trace) {
        _starting = null; // A later attempt starts again.
        Error.throwWithStackTrace(error, trace);
      });

  static Future<void> _initialize() async {
    final options = currentPlatformOptions;
    if (options == null) {
      throw StateError('Firebase configuration is missing for this app.');
    }
    if (Firebase.apps.isEmpty) {
      // Otherwise a reload would check the remembered user with live Firebase.
      if (usesLocalFirebase) FirebaseAuth.persistWebEmulatorOrigin = true;
      await Firebase.initializeApp(options: options);
      if (usesLocalFirebase) {
        await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9187);
      }
    }
    if (usesLocalFirebase) return;
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode || _debugAppCheck
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerWeb: kIsWeb
          ? kDebugMode || _debugAppCheck
                ? WebDebugProvider()
                : ReCaptchaEnterpriseProvider(_webRecaptchaSiteKey)
          : null,
    );
  }
}
