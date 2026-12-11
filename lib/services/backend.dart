import '../core/models.dart';
import '../core/presence.dart';

/// Backend abstraction. Two implementations:
///  - DemoBackend: seeded, fully offline, default until Firebase config
///    exists. Every flow is testable on-device today.
///  - FirebaseBackend: Auth + Firestore (geohash presence with TTL,
///    throttled writes) + FCM, free-tier shaped (§13).
///
/// Presence is deliberately a separate ephemeral surface from profiles/chat
/// (§8) so the store can move Firestore → Redis later behind this same API.
abstract class NearbyBackend {
  bool get isDemo;

  Future<void> init();

  /// Sign-in. [provider] is 'apple' or 'google' (FR-1.1, no passwords).
  /// Returns the signed-in user's id.
  Future<String> signIn(String provider);
  Future<void> signOut();

  Future<void> saveProfile(UserProfile profile);
  Future<UserProfile?> loadProfile(String userId);

  /// Publish snapped presence with expiry (FR-3.2/3.3). Called only when
  /// [PresenceThrottle] allows — throttling is the main cost lever (§13.2).
  Future<void> publishPresence({
    required String userId,
    required GeoPoint snappedPoint,
    required Set<MatchMode> modes,
    required DateTime expiresAt,
    String? eventId,
  });

  /// Ghost mode / timer expiry: remove presence immediately (FR-3.4).
  Future<void> clearPresence(String userId);

  /// Nearby visible people as profile stubs + distance bands (never
  /// coordinates). Scoring/sorting happens on-device (§13.3).
  Future<List<NearbyPerson>> nearbyPeople({
    required String userId,
    required GeoPoint center,
    required double radiusKm,
    String? eventId,
  });

  /// Register the current rotating BLE identifier so detections can be
  /// resolved to a profile (FR-5.2). Rotates every 10–15 min.
  Future<void> registerBleId(String userId, String ephemeralId);
  Future<UserProfile?> resolveBleId(String ephemeralId);

  Future<void> sendWave(String fromId, String toId);
  Future<List<UserProfile>> incomingWaves(String userId);

  Future<List<MatchThread>> matches(String userId);
  Future<void> sendMessage(String threadId, ChatMessage message);
  Future<void> unmatch(String threadId);

  Future<AppEvent?> joinEventByCode(String code);
  Future<AppEvent> createEvent({
    required String name,
    required String venue,
    required DateTime startsAt,
    required DateTime endsAt,
  });

  Future<void> block(String userId, String blockedId);
  Future<void> report(String userId, String reportedId, ReportReason reason);

  /// In-app account deletion (FR-1.6): immediate removal from discovery,
  /// data deleted within 30 days.
  Future<void> deleteAccount(String userId);
}
