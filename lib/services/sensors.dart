import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';
import 'package:geolocator/geolocator.dart';

import '../core/presence.dart';
import 'app_config.dart';

/// Location + BLE behind interfaces so Android is a port, not a rewrite,
/// and demo mode can simulate peers. Plugin choices (both platforms):
/// geolocator (GPS), flutter_blue_plus (BLE central/scan),
/// flutter_ble_peripheral (BLE advertising).
///
/// Privacy: GPS is snapped to a ~100 m grid before it leaves the phone;
/// BLE identifiers are rotating anonymous IDs (10–15 min, FR-5.1) resolved
/// server-side; RSSI only estimates a distance band (FR-5.4).

abstract class LocationService {
  Future<bool> ensurePermission();
  Future<GeoPoint?> currentPoint();
}

class DeviceLocationService implements LocationService {
  @override
  Future<bool> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  @override
  Future<GeoPoint?> currentPoint() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      return GeoPoint(pos.latitude, pos.longitude).snappedToGrid();
    } catch (_) {
      return null;
    }
  }
}

/// Demo location: downtown Chicago (Merchandise Mart area), snapped.
class DemoLocationService implements LocationService {
  @override
  Future<bool> ensurePermission() async => true;

  @override
  Future<GeoPoint?> currentPoint() async =>
      const GeoPoint(41.889, -87.635).snappedToGrid();
}

class BlePeer {
  const BlePeer({required this.ephemeralId, required this.rssi});
  final String ephemeralId;
  final int rssi;
}

abstract class BleService {
  /// Rotating anonymous identifier for this visibility session.
  String get currentEphemeralId;

  Future<void> start({required void Function(BlePeer peer) onPeer});
  Future<void> stop();
}

/// Generates a fresh unlinkable ID; call every 10–15 minutes (FR-5.1).
String newEphemeralId() {
  final r = Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}

/// Real BLE: advertises the Nearby service UUID + rotating ID and scans for
/// peers doing the same. Foreground-reliable; iOS background scanning is
/// best-effort (FR-5.3) and the UI says so.
class DeviceBleService implements BleService {
  final _peripheral = FlutterBlePeripheral();
  StreamSubscription<List<ScanResult>>? _scanSub;
  Timer? _rotateTimer;
  String _ephemeralId = newEphemeralId();

  @override
  String get currentEphemeralId => _ephemeralId;

  @override
  Future<void> start({required void Function(BlePeer peer) onPeer}) async {
    await _advertise();
    _rotateTimer = Timer.periodic(const Duration(minutes: 12), (_) async {
      _ephemeralId = newEphemeralId();
      await _advertise();
    });
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final uuids =
            r.advertisementData.serviceUuids.map((g) => g.toString());
        if (!uuids.contains(AppConfig.bleServiceUuid)) continue;
        final id = _extractEphemeralId(r);
        if (id != null && id != _ephemeralId) {
          onPeer(BlePeer(ephemeralId: id, rssi: r.rssi));
        }
      }
    });
    await FlutterBluePlus.startScan(
      withServices: [Guid(AppConfig.bleServiceUuid)],
      continuousUpdates: true,
    );
  }

  Future<void> _advertise() async {
    try {
      await _peripheral.stop();
    } catch (_) {}
    await _peripheral.start(
      advertiseData: AdvertiseDataCore(
        serviceUuid: AppConfig.bleServiceUuid,
        // iOS broadcasts only service UUIDs + local name, so the rotating ID
        // rides in localName there; Android also gets manufacturer data.
        localName: _ephemeralId,
        manufacturerId: 0x4E42, // 'NB'
        manufacturerData: Uint8List.fromList(utf8.encode(_ephemeralId)),
      ),
    );
  }

  String? _extractEphemeralId(ScanResult r) {
    final mfr = r.advertisementData.manufacturerData[0x4E42];
    if (mfr != null && mfr.isNotEmpty) {
      try {
        return utf8.decode(mfr);
      } catch (_) {}
    }
    final name = r.advertisementData.advName;
    return name.isEmpty ? null : name;
  }

  @override
  Future<void> stop() async {
    _rotateTimer?.cancel();
    await _scanSub?.cancel();
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    try {
      await _peripheral.stop();
    } catch (_) {}
  }
}

/// Demo BLE: periodically "detects" seeded in-room peers.
class DemoBleService implements BleService {
  Timer? _timer;
  final String _ephemeralId = newEphemeralId();

  @override
  String get currentEphemeralId => _ephemeralId;

  @override
  Future<void> start({required void Function(BlePeer peer) onPeer}) async {
    var tick = 0;
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      tick++;
      onPeer(BlePeer(ephemeralId: 'demo-peer-$tick', rssi: -55 - tick * 3));
    });
  }

  @override
  Future<void> stop() async => _timer?.cancel();
}
