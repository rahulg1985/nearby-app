import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../core/models.dart';
import '../core/presence.dart';
import 'app_config.dart';
import 'backend.dart';

/// Production backend: Firebase free tier (§13).
///
/// Data model (presence separated from permanent data, §8):
///  - users/{uid}                 profile + tags + modes + fcmToken
///  - presence/{uid}              {geohash, modes, eventId, expiresAt}
///                                TTL policy on expiresAt deletes stale docs;
///                                writes throttled by PresenceThrottle (§13.2)
///  - bleIds/{ephemeralId}        {uid, expiresAt} rotating, 15-min TTL
///  - waves/{fromUid_toUid}       {from, to, createdAt, expiresAt +48h}
///  - matches/{matchId}           {users:[a,b], createdAt, sharedTags}
///  - matches/{id}/messages/{id}  {from, text, sentAt}
///  - events/{id}                 {name, venue, joinCode, startsAt, endsAt}
///  - blocks/{uid_blockedId}, reports/{id}
///
/// Security rules sketch is in docs/FIRESTORE_RULES.md. Server-authoritative
/// operations (wave/match creation, push dispatch, moderation hooks) move to
/// Cloud Functions when the Blaze plan is enabled; the client API here does
/// not change (§13.3).
class FirebaseBackend implements NearbyBackend {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  bool get isDemo => false;

  @override
  Future<void> init() async {
    if (AppConfig.useNativeFirebaseConfig) {
      // GoogleService-Info.plist / google-services.json present in the build.
      await Firebase.initializeApp();
    } else {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: AppConfig.firebaseApiKey,
          appId: AppConfig.firebaseAppId,
          projectId: AppConfig.firebaseProjectId,
          messagingSenderId: AppConfig.firebaseSenderId,
        ),
      );
    }
  }

  @override
  Future<String> signIn(String provider) async {
    final UserCredential cred;
    if (provider == 'apple') {
      final apple = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      final oauth = OAuthProvider('apple.com').credential(
        idToken: apple.identityToken,
        accessToken: apple.authorizationCode,
      );
      cred = await _auth.signInWithCredential(oauth);
    } else {
      cred = await _auth.signInWithProvider(GoogleAuthProvider());
    }
    final uid = cred.user!.uid;
    // Push token for wave/match/message notifications (FR-10); FCM is free.
    try {
      final messaging = FirebaseMessaging.instance;
      messaging.onRegistered.first.then((token) {
        _db.collection('users').doc(uid).set(
          {'fcmToken': token},
          SetOptions(merge: true),
        );
      });
      await messaging.register();
    } catch (_) {
      // Notifications are best-effort; never block sign-in.
    }
    return uid;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> saveProfile(UserProfile profile) =>
      _db.collection('users').doc(profile.id).set(
            profile.toMap(),
            SetOptions(merge: true),
          );

  @override
  Future<UserProfile?> loadProfile(String userId) async {
    final snap = await _db.collection('users').doc(userId).get();
    if (!snap.exists) return null;
    return UserProfile.fromMap(userId, snap.data()!);
  }

  @override
  Future<void> publishPresence({
    required String userId,
    required GeoPoint snappedPoint,
    required Set<MatchMode> modes,
    required DateTime expiresAt,
    String? eventId,
  }) {
    return _db.collection('presence').doc(userId).set({
      'geohash': geohashEncode(snappedPoint.lat, snappedPoint.lng),
      'modes': modes.map((m) => m.name).toList(),
      'eventId': eventId,
      'expiresAt': Timestamp.fromDate(expiresAt),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> clearPresence(String userId) =>
      _db.collection('presence').doc(userId).delete();

  @override
  Future<List<NearbyPerson>> nearbyPeople({
    required String userId,
    required GeoPoint center,
    required double radiusKm,
    String? eventId,
  }) async {
    // Fetch own geohash cell + neighbours (§13.1), filter expiry/event on
    // device, join profile stubs, band by cell distance. Exact coordinates
    // are never stored or returned.
    final cell = geohashEncode(center.lat, center.lng);
    final cells = [cell, ...geohashNeighbours(cell)];
    Query<Map<String, dynamic>> q = _db
        .collection('presence')
        .where('geohash', whereIn: cells)
        .where('expiresAt', isGreaterThan: Timestamp.now());
    if (eventId != null) q = q.where('eventId', isEqualTo: eventId);
    final snap = await q.limit(200).get();

    final people = <NearbyPerson>[];
    for (final doc in snap.docs) {
      if (doc.id == userId) continue;
      final profile = await loadProfile(doc.id);
      if (profile == null) continue;
      final sameCell = doc.data()['geohash'] == cell;
      people.add(NearbyPerson(
        profile: profile,
        band: sameCell ? DistanceBand.under500m : DistanceBand.under5km,
        eventId: doc.data()['eventId'] as String?,
      ));
    }
    return people;
  }

  @override
  Future<void> registerBleId(String userId, String ephemeralId) {
    return _db.collection('bleIds').doc(ephemeralId).set({
      'uid': userId,
      'expiresAt':
          Timestamp.fromDate(DateTime.now().add(const Duration(minutes: 15))),
    });
  }

  @override
  Future<UserProfile?> resolveBleId(String ephemeralId) async {
    final snap = await _db.collection('bleIds').doc(ephemeralId).get();
    if (!snap.exists) return null;
    final uid = snap.data()!['uid'] as String?;
    if (uid == null) return null;
    return loadProfile(uid);
  }

  @override
  Future<void> sendWave(String fromId, String toId) {
    return _db.collection('waves').doc('${fromId}_$toId').set({
      'from': fromId,
      'to': toId,
      'createdAt': FieldValue.serverTimestamp(),
      // Waves expire after 48 hours (FR-7.4).
      'expiresAt':
          Timestamp.fromDate(DateTime.now().add(const Duration(hours: 48))),
    });
  }

  @override
  Future<List<UserProfile>> incomingWaves(String userId) async {
    final snap = await _db
        .collection('waves')
        .where('to', isEqualTo: userId)
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .get();
    final profiles = <UserProfile>[];
    for (final doc in snap.docs) {
      final p = await loadProfile(doc.data()['from'] as String);
      if (p != null) profiles.add(p);
    }
    return profiles;
  }

  @override
  Future<List<MatchThread>> matches(String userId) async {
    final snap = await _db
        .collection('matches')
        .where('users', arrayContains: userId)
        .get();
    final threads = <MatchThread>[];
    for (final doc in snap.docs) {
      final users = (doc.data()['users'] as List).cast<String>();
      final otherId = users.firstWhere((u) => u != userId);
      final other = await loadProfile(otherId);
      if (other == null) continue;
      final msgs = await doc.reference
          .collection('messages')
          .orderBy('sentAt')
          .limit(100)
          .get();
      threads.add(MatchThread(
        id: doc.id,
        other: other,
        matchedAt:
            (doc.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        sharedTags:
            ((doc.data()['sharedTags'] as List?) ?? const []).cast<String>(),
        messages: msgs.docs
            .map((m) => ChatMessage(
                  id: m.id,
                  fromMe: m.data()['from'] == userId,
                  text: m.data()['text'] as String,
                  sentAt: (m.data()['sentAt'] as Timestamp).toDate(),
                ))
            .toList(),
      ));
    }
    return threads;
  }

  @override
  Future<void> sendMessage(String threadId, ChatMessage message) {
    return _db
        .collection('matches')
        .doc(threadId)
        .collection('messages')
        .doc(message.id)
        .set({
      'from': _auth.currentUser?.uid,
      'text': message.text,
      'sentAt': Timestamp.fromDate(message.sentAt),
    });
  }

  @override
  Future<void> unmatch(String threadId) =>
      _db.collection('matches').doc(threadId).delete();

  @override
  Future<AppEvent?> joinEventByCode(String code) async {
    final snap = await _db
        .collection('events')
        .where('joinCode', isEqualTo: code.trim())
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    final d = snap.docs.first;
    return AppEvent(
      id: d.id,
      name: d.data()['name'] as String,
      venue: d.data()['venue'] as String,
      joinCode: d.data()['joinCode'] as String,
      startsAt: (d.data()['startsAt'] as Timestamp).toDate(),
      endsAt: (d.data()['endsAt'] as Timestamp).toDate(),
      attendeeCount: (d.data()['attendeeCount'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<AppEvent> createEvent({
    required String name,
    required String venue,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    final code =
        (100000 + DateTime.now().microsecondsSinceEpoch % 900000).toString();
    final ref = await _db.collection('events').add({
      'name': name,
      'venue': venue,
      'joinCode': code,
      'startsAt': Timestamp.fromDate(startsAt),
      'endsAt': Timestamp.fromDate(endsAt),
      'attendeeCount': 1,
      'organizer': _auth.currentUser?.uid,
    });
    return AppEvent(
      id: ref.id,
      name: name,
      venue: venue,
      joinCode: code,
      startsAt: startsAt,
      endsAt: endsAt,
      attendeeCount: 1,
      isOrganizer: true,
    );
  }

  @override
  Future<void> block(String userId, String blockedId) =>
      _db.collection('blocks').doc('${userId}_$blockedId').set({
        'uid': userId,
        'blockedId': blockedId,
        'createdAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> report(String userId, String reportedId, ReportReason reason) =>
      _db.collection('reports').add({
        'reporter': userId,
        'reported': reportedId,
        'reason': reason.name,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'open',
      });

  @override
  Future<void> deleteAccount(String userId) async {
    await clearPresence(userId);
    await _db.collection('users').doc(userId).delete();
    await _auth.currentUser?.delete();
  }
}
