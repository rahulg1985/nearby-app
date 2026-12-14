import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/match_scoring.dart';
import '../core/models.dart';
import '../core/moderation.dart';
import '../core/presence.dart';
import '../services/backend.dart';
import '../services/demo_backend.dart';
import '../services/sensors.dart';

/// A nearby person with their on-device computed score (§13.3).
class ScoredPerson {
  const ScoredPerson(this.person, this.match);
  final NearbyPerson person;
  final MatchResult match;
  UserProfile get profile => person.profile;
}

/// Single app controller. All backend/sensor access goes through the
/// service interfaces, so demo ↔ Firebase and iOS ↔ Android are swaps,
/// not rewrites.
class AppState extends ChangeNotifier {
  AppState({required this.backend, required this.location, required this.ble}) {
    if (backend is DemoBackend) {
      final demo = backend as DemoBackend;
      demo.onSimulatedWaveBack = _onWaveBack;
      demo.onSimulatedReply = (_, _) => _refreshThreads();
    }
  }

  final NearbyBackend backend;
  final LocationService location;
  final BleService ble;
  final _throttle = PresenceThrottle();

  bool get isDemo => backend.isDemo;

  // --- session / profile ---
  String? userId;
  UserProfile? me;
  bool onboarded = false;

  // --- visibility (FR-3) ---
  DateTime? visibleUntil;
  Duration? visibilityTotal;
  bool ghostMode = false;
  Timer? _visibilityTimer;
  bool get isVisible =>
      !ghostMode &&
      visibleUntil != null &&
      DateTime.now().isBefore(visibleUntil!);
  Duration? get visibilityRemaining => visibleUntil?.difference(DateTime.now());

  // --- discovery ---
  List<ScoredPerson> nearby = const [];
  bool loadingNearby = false;
  MatchMode modeFilter = MatchMode.network;
  double radiusKm = 2;
  AppEvent? currentEvent;
  bool eventOnly = false;

  // --- waves / matches / chat (FR-7) ---
  final waveStates = <String, WaveState>{};
  List<UserProfile> incomingWaves = const [];
  List<MatchThread> threads = const [];
  final blockedIds = <String>{};

  /// Set when a mutual wave happens; UI shows the match moment (§14.4).
  MatchThread? pendingMatch;

  // --- settings (FR-10/11) ---
  bool notifyWaves = true;
  bool notifyMatches = true;
  bool notifyNearby = true;
  int minScoreForNotification = 40;
  final fieldSharing = <String, FieldSharing>{
    'Company': FieldSharing.everyone,
    'College': FieldSharing.everyone,
    'Hometown': FieldSharing.matchesOnly,
  };

  Future<void> signIn(String provider) async {
    userId = await backend.signIn(provider);
    notifyListeners();
  }

  Future<void> completeOnboarding(UserProfile profile) async {
    me = profile;
    onboarded = true;
    await backend.saveProfile(profile);
    await refreshNearby();
    await refreshInbox();
    notifyListeners();
  }

  Future<void> updateProfile(UserProfile profile) async {
    me = profile;
    await backend.saveProfile(profile);
    _rescore();
    notifyListeners();
  }

  // --- visibility ---

  Future<void> goVisible(Duration duration) async {
    ghostMode = false;
    visibleUntil = DateTime.now().add(duration);
    visibilityTotal = duration;
    _visibilityTimer?.cancel();
    _visibilityTimer = Timer(duration, endVisibility);
    await _publishPresence(force: true);
    await ble.start(onPeer: _onBlePeer);
    await backend.registerBleId(userId!, ble.currentEphemeralId);
    await refreshNearby();
    notifyListeners();
  }

  Future<void> endVisibility() async {
    visibleUntil = null;
    visibilityTotal = null;
    _visibilityTimer?.cancel();
    _throttle.reset();
    await ble.stop();
    if (userId != null) await backend.clearPresence(userId!);
    notifyListeners();
  }

  Future<void> setGhostMode(bool on) async {
    ghostMode = on;
    if (on) {
      await ble.stop();
      if (userId != null) await backend.clearPresence(userId!);
    } else if (isVisible) {
      await _publishPresence(force: true);
      await ble.start(onPeer: _onBlePeer);
    }
    notifyListeners();
  }

  Future<void> _publishPresence({bool force = false}) async {
    if (userId == null || me == null || visibleUntil == null) return;
    final point = await location.currentPoint();
    if (point == null) return;
    final now = DateTime.now();
    if (!force &&
        !_throttle.shouldPublish(
          current: point,
          now: now,
          visible: isVisible,
          ghostMode: ghostMode,
        )) {
      return;
    }
    await backend.publishPresence(
      userId: userId!,
      snappedPoint: point,
      modes: me!.modes,
      expiresAt: visibleUntil!,
      eventId: eventOnly ? currentEvent?.id : null,
    );
    _throttle.recordPublished(point, now);
  }

  void _onBlePeer(BlePeer peer) async {
    // Resolve rotating ID → profile, then surface as "in this room".
    final profile = await backend.resolveBleId(peer.ephemeralId);
    if (profile == null || blockedIds.contains(profile.id)) return;
    if (nearby.any((s) => s.profile.id == profile.id && s.person.bleDetected)) {
      return;
    }
    final person = NearbyPerson(
      profile: profile,
      band: DistanceBand.inVenue,
      bleDetected: true,
      eventId: currentEvent?.id,
    );
    nearby = [
      ...nearby.where((s) => s.profile.id != profile.id),
      ScoredPerson(person, _score(profile)),
    ]..sort((a, b) => b.match.score.compareTo(a.match.score));
    notifyListeners();
  }

  // --- discovery ---

  MatchResult _score(UserProfile other) =>
      scoreMatch(me!.tags, other.tags, mode: modeFilter);

  void _rescore() {
    nearby =
        nearby.map((s) => ScoredPerson(s.person, _score(s.profile))).toList()
          ..sort((a, b) => b.match.score.compareTo(a.match.score));
  }

  Future<void> refreshNearby() async {
    if (userId == null || me == null) return;
    loadingNearby = true;
    notifyListeners();
    final center =
        await location.currentPoint() ?? const GeoPoint(41.889, -87.635);
    await _publishPresence();
    final people = await backend.nearbyPeople(
      userId: userId!,
      center: center,
      radiusKm: radiusKm,
      eventId: eventOnly ? currentEvent?.id : null,
    );
    nearby =
        people
            .where((p) => !blockedIds.contains(p.profile.id))
            .where((p) => p.profile.modes.contains(modeFilter))
            .map((p) => ScoredPerson(p, _score(p.profile)))
            .toList()
          ..sort((a, b) => b.match.score.compareTo(a.match.score));
    loadingNearby = false;
    notifyListeners();
  }

  Future<void> setModeFilter(MatchMode mode) async {
    modeFilter = mode;
    await refreshNearby();
  }

  // --- waves / matches ---

  Future<void> refreshInbox() async {
    if (userId == null) return;
    incomingWaves = (await backend.incomingWaves(userId!))
        .where(
          (p) =>
              !blockedIds.contains(p.id) &&
              waveStates[p.id] != WaveState.matched,
        )
        .toList();
    await _refreshThreads();
    notifyListeners();
  }

  Future<void> _refreshThreads() async {
    if (userId == null) return;
    threads = await backend.matches(userId!);
    notifyListeners();
  }

  Future<void> wave(UserProfile person) async {
    if (waveStates[person.id] == WaveState.sent ||
        waveStates[person.id] == WaveState.matched) {
      return; // no un-wave spam path (§14.4)
    }
    final wasIncoming = incomingWaves.any((p) => p.id == person.id);
    waveStates[person.id] = WaveState.sent;
    notifyListeners();
    await backend.sendWave(userId!, person.id);
    if (wasIncoming) {
      // Waving back at an incoming wave = mutual match (FR-7.2).
      _createMatch(person);
    }
  }

  void ignoreWave(UserProfile person) {
    incomingWaves = incomingWaves.where((p) => p.id != person.id).toList();
    notifyListeners();
  }

  void _onWaveBack(UserProfile person) {
    if (blockedIds.contains(person.id)) return;
    _createMatch(person);
  }

  void _createMatch(UserProfile person) {
    waveStates[person.id] = WaveState.matched;
    incomingWaves = incomingWaves.where((p) => p.id != person.id).toList();
    final match = _score(person);
    final thread = MatchThread(
      id: 'match-${person.id}',
      other: person,
      messages: const [],
      matchedAt: DateTime.now(),
      sharedTags: match.sharedTags,
    );
    if (backend is DemoBackend) {
      (backend as DemoBackend).addThread(thread);
    }
    threads = [thread, ...threads.where((t) => t.id != thread.id)];
    pendingMatch = thread;
    notifyListeners();
  }

  void clearPendingMatch() {
    pendingMatch = null;
    notifyListeners();
  }

  Future<bool> sendChat(String threadId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    if (chatTextNeedsReview(trimmed)) return false; // held for review (§13.7)
    final message = ChatMessage(
      id: 'msg-${DateTime.now().microsecondsSinceEpoch}',
      fromMe: true,
      text: trimmed,
      sentAt: DateTime.now(),
    );
    threads = threads
        .map(
          (t) => t.id == threadId
              ? MatchThread(
                  id: t.id,
                  other: t.other,
                  matchedAt: t.matchedAt,
                  sharedTags: t.sharedTags,
                  messages: [...t.messages, message],
                )
              : t,
        )
        .toList();
    notifyListeners();
    await backend.sendMessage(threadId, message);
    return true;
  }

  Future<void> unmatch(MatchThread thread) async {
    threads = threads.where((t) => t.id != thread.id).toList();
    waveStates[thread.other.id] = WaveState.none;
    await backend.unmatch(thread.id);
    notifyListeners();
  }

  // --- safety (FR-9) ---

  Future<void> block(UserProfile person) async {
    blockedIds.add(person.id);
    nearby = nearby.where((s) => s.profile.id != person.id).toList();
    incomingWaves = incomingWaves.where((p) => p.id != person.id).toList();
    threads = threads.where((t) => t.other.id != person.id).toList();
    await backend.block(userId!, person.id);
    notifyListeners();
  }

  Future<void> report(UserProfile person, ReportReason reason) =>
      backend.report(userId!, person.id, reason);

  // --- events (FR-8) ---

  Future<AppEvent?> joinEvent(String code) async {
    final event = await backend.joinEventByCode(code);
    if (event != null) {
      currentEvent = event;
      eventOnly = true;
      await refreshNearby();
    }
    notifyListeners();
    return event;
  }

  Future<AppEvent> createEvent(String name, String venue) async {
    final now = DateTime.now();
    final event = await backend.createEvent(
      name: name,
      venue: venue,
      startsAt: now,
      endsAt: now.add(const Duration(hours: 3)),
    );
    currentEvent = event;
    eventOnly = true;
    await refreshNearby();
    notifyListeners();
    return event;
  }

  Future<void> leaveEvent() async {
    currentEvent = null;
    eventOnly = false;
    await refreshNearby();
    notifyListeners();
  }

  // --- account ---

  Future<void> deleteAccount() async {
    await endVisibility();
    if (userId != null) await backend.deleteAccount(userId!);
    userId = null;
    me = null;
    onboarded = false;
    nearby = const [];
    threads = const [];
    incomingWaves = const [];
    waveStates.clear();
    blockedIds.clear();
    notifyListeners();
  }

  Future<void> signOut() async {
    await endVisibility();
    await backend.signOut();
    userId = null;
    onboarded = false;
    notifyListeners();
  }
}
