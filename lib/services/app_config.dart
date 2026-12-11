/// App identity + backend configuration.
///
/// Rename-ready: the final app name is still Rahul's open decision, so the
/// display name and bundle id live in exactly one place each
/// (here, ios/Runner/Info.plist CFBundleDisplayName, and the Xcode /
/// Gradle bundle settings — see README "Renaming the app").
class AppConfig {
  static const appName = 'Nearby';
  static const bundleId = 'com.rahul.nearby';

  /// BLE service UUID advertised/scanned while visible. The rotating
  /// anonymous identifier rides in manufacturer data (Android) / local name
  /// (iOS best-effort) — see BleService.
  static const bleServiceUuid = '4e656172-6279-4000-8000-000000000001';

  /// Firebase is enabled only when real config is supplied at build time:
  ///   flutter run --dart-define=FIREBASE_API_KEY=... \
  ///               --dart-define=FIREBASE_APP_ID=... \
  ///               --dart-define=FIREBASE_PROJECT_ID=... \
  ///               --dart-define=FIREBASE_SENDER_ID=...
  /// (or by dropping in GoogleService-Info.plist / google-services.json and
  /// flipping [useNativeFirebaseConfig]). With no config the app runs in
  /// full demo mode — every flow testable on-device at zero cost.
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const useNativeFirebaseConfig =
      bool.fromEnvironment('FIREBASE_NATIVE_CONFIG');

  static bool get firebaseConfigured =>
      useNativeFirebaseConfig ||
      (_apiKey.isNotEmpty && _appId.isNotEmpty && _projectId.isNotEmpty);

  static String get firebaseApiKey => _apiKey;
  static String get firebaseAppId => _appId;
  static String get firebaseProjectId => _projectId;
  static String get firebaseSenderId => _senderId;
}
