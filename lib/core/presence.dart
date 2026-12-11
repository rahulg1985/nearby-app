import 'dart:math' as math;

/// Presence publishing rules (§13.2 — the main cost lever) and geohash
/// encoding for the Firestore presence collection (§13.1).
///
/// A new presence point is published only after moving ~100 m or every
/// 5 minutes while visible, whichever comes first; nothing is written while
/// stationary, invisible, or in ghost mode. Versus naive continuous GPS
/// publishing this cuts presence writes by ~90%+.

class GeoPoint {
  const GeoPoint(this.lat, this.lng);
  final double lat;
  final double lng;

  double distanceMetersTo(GeoPoint other) {
    const r = 6371000.0;
    final dLat = _rad(other.lat - lat);
    final dLng = _rad(other.lng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(other.lat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  static double _rad(double deg) => deg * math.pi / 180;

  /// Snaps to a ~100 m grid before publishing — never the raw coordinate
  /// (FR-3.2). 0.001° latitude ≈ 111 m.
  GeoPoint snappedToGrid() => GeoPoint(
        (lat * 1000).round() / 1000,
        (lng * 1000).round() / 1000,
      );
}

class PresenceThrottle {
  PresenceThrottle({
    this.minMoveMeters = 100,
    this.maxInterval = const Duration(minutes: 5),
  });

  final double minMoveMeters;
  final Duration maxInterval;

  GeoPoint? _lastPublishedPoint;
  DateTime? _lastPublishedAt;

  /// Decides whether a presence write should happen now. Pure decision
  /// logic (clock injected) so it is unit-testable.
  bool shouldPublish({
    required GeoPoint current,
    required DateTime now,
    required bool visible,
    required bool ghostMode,
  }) {
    if (!visible || ghostMode) return false;
    final lastAt = _lastPublishedAt;
    final lastPoint = _lastPublishedPoint;
    if (lastAt == null || lastPoint == null) return true;
    if (now.difference(lastAt) >= maxInterval) return true;
    return current.distanceMetersTo(lastPoint) >= minMoveMeters;
  }

  void recordPublished(GeoPoint point, DateTime now) {
    _lastPublishedPoint = point;
    _lastPublishedAt = now;
  }

  void reset() {
    _lastPublishedPoint = null;
    _lastPublishedAt = null;
  }
}

const _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';

/// Standard geohash encoding. Precision 6 ≈ 1.2 km × 0.6 km cell — the
/// presence query fetches the user's cell plus neighbours, then filters by
/// exact band on the phone (§13.1).
String geohashEncode(double lat, double lng, {int precision = 6}) {
  var latRange = [-90.0, 90.0];
  var lngRange = [-180.0, 180.0];
  final buffer = StringBuffer();
  var bit = 0;
  var ch = 0;
  var even = true;
  while (buffer.length < precision) {
    if (even) {
      final mid = (lngRange[0] + lngRange[1]) / 2;
      if (lng >= mid) {
        ch |= 1 << (4 - bit);
        lngRange = [mid, lngRange[1]];
      } else {
        lngRange = [lngRange[0], mid];
      }
    } else {
      final mid = (latRange[0] + latRange[1]) / 2;
      if (lat >= mid) {
        ch |= 1 << (4 - bit);
        latRange = [mid, latRange[1]];
      } else {
        latRange = [latRange[0], mid];
      }
    }
    even = !even;
    if (bit < 4) {
      bit++;
    } else {
      buffer.write(_base32[ch]);
      bit = 0;
      ch = 0;
    }
  }
  return buffer.toString();
}

/// The 8 neighbouring geohash cells at the same precision (for nearby
/// queries). Computed by decoding the cell centre and re-encoding offsets.
List<String> geohashNeighbours(String hash) {
  // Decode centre + cell size.
  var latRange = [-90.0, 90.0];
  var lngRange = [-180.0, 180.0];
  var even = true;
  for (final c in hash.split('')) {
    final cd = _base32.indexOf(c);
    for (var mask = 16; mask > 0; mask >>= 1) {
      if (even) {
        final mid = (lngRange[0] + lngRange[1]) / 2;
        lngRange = (cd & mask) != 0 ? [mid, lngRange[1]] : [lngRange[0], mid];
      } else {
        final mid = (latRange[0] + latRange[1]) / 2;
        latRange = (cd & mask) != 0 ? [mid, latRange[1]] : [latRange[0], mid];
      }
      even = !even;
    }
  }
  final lat = (latRange[0] + latRange[1]) / 2;
  final lng = (lngRange[0] + lngRange[1]) / 2;
  final dLat = latRange[1] - latRange[0];
  final dLng = lngRange[1] - lngRange[0];
  final result = <String>[];
  for (final dy in [-1, 0, 1]) {
    for (final dx in [-1, 0, 1]) {
      if (dx == 0 && dy == 0) continue;
      var nLng = lng + dx * dLng;
      if (nLng > 180) nLng -= 360;
      if (nLng < -180) nLng += 360;
      final nLat = (lat + dy * dLat).clamp(-90.0, 90.0);
      result.add(geohashEncode(nLat, nLng, precision: hash.length));
    }
  }
  return result;
}
