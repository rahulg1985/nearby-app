import 'dart:async';
import 'dart:math';

import '../core/models.dart';
import '../core/presence.dart';
import 'backend.dart';

/// Fully offline demo backend — the default until a Firebase project exists.
///
/// Seeded nearby profiles (mixed distance bands, some BLE "in this room"),
/// incoming waves, an event joinable with code 123456, simulated wave-backs
/// and chat replies, so every flow in the doc is testable on Rahul's iPhone
/// today at zero cost. Nothing here touches the network.
class DemoBackend implements NearbyBackend {
  DemoBackend({this.onSimulatedWaveBack, this.onSimulatedReply});

  /// Called when a seeded person waves back (mutual match moment).
  void Function(UserProfile person)? onSimulatedWaveBack;

  /// Called when a seeded match replies in chat.
  void Function(String threadId, ChatMessage message)? onSimulatedReply;

  final _random = Random(42);
  final _blocked = <String>{};
  final _wavedAt = <String>{};
  UserProfile? _myProfile;

  @override
  bool get isDemo => true;

  @override
  Future<void> init() async {}

  @override
  Future<String> signIn(String provider) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return 'demo-me';
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<void> saveProfile(UserProfile profile) async => _myProfile = profile;

  @override
  Future<UserProfile?> loadProfile(String userId) async => _myProfile;

  @override
  Future<void> publishPresence({
    required String userId,
    required GeoPoint snappedPoint,
    required Set<MatchMode> modes,
    required DateTime expiresAt,
    String? eventId,
  }) async {}

  @override
  Future<void> clearPresence(String userId) async {}

  @override
  Future<List<NearbyPerson>> nearbyPeople({
    required String userId,
    required GeoPoint center,
    required double radiusKm,
    String? eventId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return seedPeople
        .where((p) => !_blocked.contains(p.profile.id))
        .where((p) => eventId == null || p.eventId == eventId)
        .toList();
  }

  @override
  Future<void> registerBleId(String userId, String ephemeralId) async {}

  @override
  Future<UserProfile?> resolveBleId(String ephemeralId) async {
    // Demo BLE peers resolve to the seeded in-room people.
    final inRoom = seedPeople.where((p) => p.bleDetected).toList();
    if (inRoom.isEmpty) return null;
    return inRoom[ephemeralId.hashCode.abs() % inRoom.length].profile;
  }

  @override
  Future<void> sendWave(String fromId, String toId) async {
    _wavedAt.add(toId);
    final person = seedPeople
        .where((p) => p.profile.id == toId)
        .map((p) => p.profile)
        .firstOrNull;
    if (person == null) return;
    // Most seeded people wave back after a short delay so the match moment
    // and chat are reachable in demo. Deterministic per person.
    final willWaveBack = toId.hashCode.abs() % 4 != 0;
    if (willWaveBack) {
      Timer(Duration(seconds: 3 + _random.nextInt(4)), () {
        if (!_blocked.contains(toId)) onSimulatedWaveBack?.call(person);
      });
    }
  }

  @override
  Future<List<UserProfile>> incomingWaves(String userId) async {
    // Two seeded incoming waves for the inbox (FR-7 / §14.4).
    return seedPeople
        .where((p) => p.profile.id == 'priya' || p.profile.id == 'marcus')
        .where((p) => !_blocked.contains(p.profile.id))
        .map((p) => p.profile)
        .toList();
  }

  final _threads = <String, MatchThread>{};

  @override
  Future<List<MatchThread>> matches(String userId) async =>
      _threads.values.toList();

  /// Demo-only: register a thread created by a mutual wave.
  void addThread(MatchThread thread) => _threads[thread.id] = thread;

  @override
  Future<void> sendMessage(String threadId, ChatMessage message) async {
    final thread = _threads[threadId];
    if (thread == null) return;
    _threads[threadId] = MatchThread(
      id: thread.id,
      other: thread.other,
      matchedAt: thread.matchedAt,
      sharedTags: thread.sharedTags,
      messages: [...thread.messages, message],
    );
    Timer(Duration(seconds: 2 + _random.nextInt(3)), () {
      if (!_threads.containsKey(threadId)) return;
      final reply = ChatMessage(
        id: 'demo-${DateTime.now().microsecondsSinceEpoch}',
        fromMe: false,
        text: _demoReplies[_random.nextInt(_demoReplies.length)],
        sentAt: DateTime.now(),
      );
      final t = _threads[threadId]!;
      _threads[threadId] = MatchThread(
        id: t.id,
        other: t.other,
        matchedAt: t.matchedAt,
        sharedTags: t.sharedTags,
        messages: [...t.messages, reply],
      );
      onSimulatedReply?.call(threadId, reply);
    });
  }

  static const _demoReplies = [
    'Hey! Great to match — are you at the meetup too?',
    'Hi! I saw we share a few tags. What brings you here?',
    'Hello! Fancy grabbing a coffee nearby sometime?',
    'Hey there — always good to meet people from the same college!',
  ];

  @override
  Future<void> unmatch(String threadId) async => _threads.remove(threadId);

  @override
  Future<AppEvent?> joinEventByCode(String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (code.trim() != demoEvent.joinCode) return null;
    return demoEvent;
  }

  @override
  Future<AppEvent> createEvent({
    required String name,
    required String venue,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    return AppEvent(
      id: 'event-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      venue: venue,
      joinCode: (100000 + _random.nextInt(900000)).toString(),
      startsAt: startsAt,
      endsAt: endsAt,
      attendeeCount: 1,
      isOrganizer: true,
    );
  }

  @override
  Future<void> block(String userId, String blockedId) async {
    _blocked.add(blockedId);
    _threads.removeWhere((_, t) => t.other.id == blockedId);
  }

  @override
  Future<void> report(
    String userId,
    String reportedId,
    ReportReason reason,
  ) async {}

  @override
  Future<void> deleteAccount(String userId) async {
    _myProfile = null;
    _threads.clear();
    _blocked.clear();
    _wavedAt.clear();
  }

  static final demoEvent = AppEvent(
    id: 'event-demo',
    name: 'Chicago Tech Meetup',
    venue: 'Merchandise Mart, Chicago',
    joinCode: '123456',
    startsAt: DateTime.now().subtract(const Duration(minutes: 30)),
    endsAt: DateTime.now().add(const Duration(hours: 2)),
    attendeeCount: 84,
  );

  /// Seeded people. Tags overlap a typical profile (Power Platform, cricket,
  /// Hindi, Purdue…) so scores spread realistically; edit freely.
  static const seedPeople = <NearbyPerson>[
    NearbyPerson(
      band: DistanceBand.inVenue,
      bleDetected: true,
      eventId: 'event-demo',
      profile: UserProfile(
        id: 'priya',
        displayName: 'Priya Sharma',
        headline: 'Power Platform Consultant',
        bio: 'Building Copilot agents. Always up for chai and tech talk.',
        promptQuestion: 'Ask me about…',
        promptAnswer: 'Copilot agents that actually ship',
        verified: true,
        tags: ProfileTags(
          profession: 'Power Platform Architect',
          company: 'Mayer Brown',
          college: 'Purdue University',
          hobbies: ['Cricket', 'Photography', 'Board games'],
          sports: ['Cricket'],
          languages: ['Hindi', 'English'],
          hometown: 'Indore',
          goals: ['Find mentors', 'Tech meetups'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.inVenue,
      bleDetected: true,
      eventId: 'event-demo',
      profile: UserProfile(
        id: 'marcus',
        displayName: 'Marcus Lee',
        headline: 'Product Manager, fintech',
        bio: 'New in Chicago. Looking for a running crew.',
        promptQuestion: 'Here to find…',
        promptAnswer: 'a weekend running crew',
        tags: ProfileTags(
          profession: 'Product Manager',
          company: 'Stripe',
          college: 'Northwestern University',
          hobbies: ['Running', 'Cooking', 'Board games'],
          sports: ['Running', 'Basketball'],
          languages: ['English', 'Mandarin'],
          hometown: 'Seattle',
          goals: ['Find friends', 'Activity partners'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under100m,
      bleDetected: true,
      eventId: 'event-demo',
      profile: UserProfile(
        id: 'asha',
        displayName: 'Asha Patel',
        headline: 'Azure AI Engineer',
        bio: 'Agents, RAG, and weekend badminton.',
        promptQuestion: 'Working on…',
        promptAnswer: 'an agent that plays badminton scheduling Tetris',
        verified: true,
        tags: ProfileTags(
          profession: 'AI Engineer',
          company: 'Microsoft',
          college: 'University of Illinois',
          hobbies: ['Badminton', 'Music', 'Hiking'],
          sports: ['Badminton'],
          languages: ['Hindi', 'Gujarati', 'English'],
          hometown: 'Ahmedabad',
          goals: ['Tech meetups', 'Find co-founder'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under100m,
      profile: UserProfile(
        id: 'diego',
        displayName: 'Diego Ramirez',
        headline: 'iOS Developer',
        bio: 'SwiftUI by day, salsa by night.',
        promptQuestion: 'My weekend usually looks like…',
        promptAnswer: 'salsa, then SwiftUI side projects',
        tags: ProfileTags(
          profession: 'iOS Developer',
          company: 'Spotify',
          college: 'DePaul University',
          hobbies: ['Music', 'Dancing', 'Photography'],
          sports: ['Soccer'],
          languages: ['Spanish', 'English'],
          hometown: 'Austin',
          goals: ['Find friends'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under500m,
      eventId: 'event-demo',
      profile: UserProfile(
        id: 'kenji',
        displayName: 'Kenji Watanabe',
        headline: 'Data Scientist',
        bio: 'Chess, ramen, and ML papers.',
        promptQuestion: 'Two truths and a lie',
        promptAnswer: 'I have beaten a chess master. Twice.',
        tags: ProfileTags(
          profession: 'Data Scientist',
          company: 'Google',
          college: 'Purdue University',
          hobbies: ['Chess', 'Cooking', 'Board games'],
          sports: ['Tennis'],
          languages: ['Japanese', 'English'],
          hometown: 'Kyoto',
          goals: ['Tech meetups', 'Find mentors'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under500m,
      profile: UserProfile(
        id: 'sofia',
        displayName: 'Sofia Rossi',
        headline: 'UX Designer',
        bio: 'Design systems and espresso.',
        promptQuestion: 'Best spot near here?',
        promptAnswer: 'the espresso bar two blocks east',
        tags: ProfileTags(
          profession: 'UX Designer',
          company: 'Figma',
          college: 'School of the Art Institute',
          hobbies: ['Photography', 'Hiking', 'Music'],
          sports: ['Yoga'],
          languages: ['Italian', 'English'],
          hometown: 'Milan',
          goals: ['Find friends', 'Activity partners'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under1km,
      profile: UserProfile(
        id: 'rohan',
        displayName: 'Rohan Mehta',
        headline: 'Startup Founder',
        bio: 'Building in logistics. Cricket on Sundays.',
        promptQuestion: 'Here to find…',
        promptAnswer: 'a technical co-founder',
        tags: ProfileTags(
          profession: 'Founder',
          company: 'Stealth',
          college: 'IIT Bombay',
          hobbies: ['Cricket', 'Investing', 'Reading'],
          sports: ['Cricket', 'Gym'],
          languages: ['Hindi', 'English'],
          hometown: 'Mumbai',
          goals: ['Find co-founder', 'Tech meetups'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under1km,
      profile: UserProfile(
        id: 'emma',
        displayName: 'Emma Johnson',
        headline: 'Marketing Lead',
        bio: 'Trail runner, book club regular.',
        promptQuestion: 'Ask me about…',
        promptAnswer: 'trail routes within an hour of the city',
        tags: ProfileTags(
          profession: 'Marketing Manager',
          company: 'HubSpot',
          college: 'Northwestern University',
          hobbies: ['Running', 'Reading', 'Hiking'],
          sports: ['Running'],
          languages: ['English'],
          hometown: 'Denver',
          goals: ['Activity partners', 'Find friends'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under5km,
      profile: UserProfile(
        id: 'vikram',
        displayName: 'Vikram Singh',
        headline: 'Cloud Architect',
        bio: 'Azure, Kubernetes, and old Bollywood songs.',
        promptQuestion: 'My weekend usually looks like…',
        promptAnswer: 'old Bollywood songs and cricket',
        tags: ProfileTags(
          profession: 'Cloud Architect',
          company: 'Amazon',
          college: 'University of Illinois',
          hobbies: ['Music', 'Cricket', 'Cooking'],
          sports: ['Cricket'],
          languages: ['Hindi', 'Punjabi', 'English'],
          hometown: 'Delhi',
          goals: ['Tech meetups'],
        ),
      ),
    ),
    NearbyPerson(
      band: DistanceBand.under5km,
      profile: UserProfile(
        id: 'lena',
        displayName: 'Lena Fischer',
        headline: 'Research Scientist',
        bio: 'NLP researcher. Bouldering twice a week.',
        promptQuestion: 'Working on…',
        promptAnswer: 'NLP that understands Hinglish',
        verified: true,
        tags: ProfileTags(
          profession: 'AI Engineer',
          company: 'OpenAI',
          college: 'Stanford University',
          hobbies: ['Climbing', 'Reading', 'Chess'],
          sports: ['Climbing'],
          languages: ['German', 'English'],
          hometown: 'Berlin',
          goals: ['Find mentors', 'Tech meetups'],
        ),
      ),
    ),
  ];
}
