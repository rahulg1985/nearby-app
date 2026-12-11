import 'package:flutter/material.dart';

import 'app.dart';
import 'services/app_config.dart';
import 'services/backend.dart';
import 'services/demo_backend.dart';
import 'services/firebase_backend.dart';
import 'services/sensors.dart';
import 'state/app_state.dart';

/// Entry point. Demo mode is the default until Firebase config is supplied
/// (see AppConfig) — zero-cost, every flow testable on-device. With config,
/// the same UI runs on Firebase Auth/Firestore/FCM + real GPS/BLE.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final NearbyBackend backend;
  final LocationService location;
  final BleService ble;

  if (AppConfig.firebaseConfigured) {
    backend = FirebaseBackend();
    location = DeviceLocationService();
    ble = DeviceBleService();
  } else {
    backend = DemoBackend();
    location = DemoLocationService();
    ble = DemoBleService();
  }
  await backend.init();

  runApp(NearbyApp(
    state: AppState(backend: backend, location: location, ble: ble),
  ));
}
