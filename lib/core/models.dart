/// Core domain models for Nearby (working name).
///
/// Privacy invariants from the requirements doc are baked into the types:
/// a [NearbyPerson] carries a [DistanceBand], never coordinates; presence is
/// a snapped geohash point with an expiry, never a location history.
library;

enum MatchMode { network, social }

extension MatchModeLabel on MatchMode {
  String get label => this == MatchMode.network ? 'Network' : 'Social';
}

/// Distance is only ever shown as a band (FR-4.2).
enum DistanceBand { inVenue, under100m, under500m, under1km, under5km }

extension DistanceBandLabel on DistanceBand {
  String get label => switch (this) {
    DistanceBand.inVenue => 'In this venue',
    DistanceBand.under100m => '< 100 m',
    DistanceBand.under500m => '< 500 m',
    DistanceBand.under1km => '< 1 km',
    DistanceBand.under5km => '< 5 km',
  };

  /// 0 = closest ring on the radar.
  int get ring => index;
}

/// The tag set every profile carries (FR-2.1 / FR-6.1).
class ProfileTags {
  const ProfileTags({
    this.profession = '',
    this.company = '',
    this.college = '',
    this.hobbies = const [],
    this.sports = const [],
    this.languages = const [],
    this.hometown = '',
    this.goals = const [],
  });

  final String profession;
  final String company;
  final String college;
  final List<String> hobbies;
  final List<String> sports;
  final List<String> languages;
  final String hometown;
  final List<String> goals;

  int get tagCount =>
      (profession.isNotEmpty ? 1 : 0) +
      (company.isNotEmpty ? 1 : 0) +
      (college.isNotEmpty ? 1 : 0) +
      hobbies.length +
      sports.length +
      languages.length +
      (hometown.isNotEmpty ? 1 : 0) +
      goals.length;

  Map<String, dynamic> toMap() => {
    'profession': profession,
    'company': company,
    'college': college,
    'hobbies': hobbies,
    'sports': sports,
    'languages': languages,
    'hometown': hometown,
    'goals': goals,
  };

  factory ProfileTags.fromMap(Map<String, dynamic> m) => ProfileTags(
    profession: (m['profession'] ?? '') as String,
    company: (m['company'] ?? '') as String,
    college: (m['college'] ?? '') as String,
    hobbies: _strList(m['hobbies']),
    sports: _strList(m['sports']),
    languages: _strList(m['languages']),
    hometown: (m['hometown'] ?? '') as String,
    goals: _strList(m['goals']),
  );

  static List<String> _strList(dynamic v) =>
      v is List ? v.map((e) => e.toString()).toList() : const [];
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    this.headline = '',
    this.bio = '',
    this.photoUrl,
    this.photoBase64,
    this.promptQuestion = '',
    this.promptAnswer = '',
    this.tags = const ProfileTags(),
    this.modes = const {MatchMode.network, MatchMode.social},
    this.verified = false,
  });

  final String id;
  final String displayName;
  final String headline;
  final String bio;
  final String? photoUrl;

  /// Locally stored profile photo (base64 JPEG). Demo mode keeps the photo
  /// on-device; Firebase mode can upload it and swap in [photoUrl] later.
  final String? photoBase64;

  /// One personality prompt (V2): e.g. "Ask me about…" + the answer.
  final String promptQuestion;
  final String promptAnswer;
  final ProfileTags tags;
  final Set<MatchMode> modes;
  final bool verified;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// 0..1 completeness for the meter in §14.3.
  double get completeness {
    var score = 0.0;
    if (displayName.isNotEmpty) score += 0.15;
    if (headline.isNotEmpty) score += 0.15;
    if (photoUrl != null || photoBase64 != null) score += 0.15;
    if (promptAnswer.isNotEmpty) score += 0.05;
    if (tags.profession.isNotEmpty) score += 0.1;
    if (tags.college.isNotEmpty) score += 0.1;
    if (tags.hobbies.length >= 3) score += 0.15;
    if (tags.languages.isNotEmpty) score += 0.1;
    if (tags.hometown.isNotEmpty) score += 0.1;
    return score.clamp(0, 1);
  }

  bool get hasPhoto => photoUrl != null || photoBase64 != null;
  bool get hasPrompt => promptQuestion.isNotEmpty && promptAnswer.isNotEmpty;

  UserProfile copyWith({
    String? displayName,
    String? headline,
    String? bio,
    String? photoUrl,
    String? photoBase64,
    bool clearPhoto = false,
    String? promptQuestion,
    String? promptAnswer,
    ProfileTags? tags,
    Set<MatchMode>? modes,
  }) => UserProfile(
    id: id,
    displayName: displayName ?? this.displayName,
    headline: headline ?? this.headline,
    bio: bio ?? this.bio,
    photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
    photoBase64: clearPhoto ? null : (photoBase64 ?? this.photoBase64),
    promptQuestion: promptQuestion ?? this.promptQuestion,
    promptAnswer: promptAnswer ?? this.promptAnswer,
    tags: tags ?? this.tags,
    modes: modes ?? this.modes,
    verified: verified,
  );

  Map<String, dynamic> toMap() => {
    'displayName': displayName,
    'headline': headline,
    'bio': bio,
    'photoUrl': photoUrl,
    'photoBase64': photoBase64,
    'promptQuestion': promptQuestion,
    'promptAnswer': promptAnswer,
    'tags': tags.toMap(),
    'modes': modes.map((m) => m.name).toList(),
    'verified': verified,
  };

  factory UserProfile.fromMap(String id, Map<String, dynamic> m) => UserProfile(
    id: id,
    displayName: (m['displayName'] ?? '') as String,
    headline: (m['headline'] ?? '') as String,
    bio: (m['bio'] ?? '') as String,
    photoUrl: m['photoUrl'] as String?,
    photoBase64: m['photoBase64'] as String?,
    promptQuestion: (m['promptQuestion'] ?? '') as String,
    promptAnswer: (m['promptAnswer'] ?? '') as String,
    tags: ProfileTags.fromMap(
      (m['tags'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    modes: ((m['modes'] as List?) ?? const ['network', 'social'])
        .map((e) => MatchMode.values.byName(e.toString()))
        .toSet(),
    verified: (m['verified'] ?? false) as bool,
  );
}

/// A person in discovery: profile stub + band + how they were detected.
/// Never carries coordinates (FR-4.2).
class NearbyPerson {
  const NearbyPerson({
    required this.profile,
    required this.band,
    this.bleDetected = false,
    this.eventId,
  });

  final UserProfile profile;
  final DistanceBand band;

  /// True when detected over Bluetooth — "in this room" (§14.2).
  final bool bleDetected;
  final String? eventId;
}

enum WaveState { none, sent, received, matched }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromMe,
    required this.text,
    required this.sentAt,
  });

  final String id;
  final bool fromMe;
  final String text;
  final DateTime sentAt;
}

class MatchThread {
  const MatchThread({
    required this.id,
    required this.other,
    required this.messages,
    required this.matchedAt,
    this.sharedTags = const [],
  });

  final String id;
  final UserProfile other;
  final List<ChatMessage> messages;
  final DateTime matchedAt;
  final List<String> sharedTags;

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;
}

class AppEvent {
  const AppEvent({
    required this.id,
    required this.name,
    required this.venue,
    required this.joinCode,
    required this.startsAt,
    required this.endsAt,
    this.attendeeCount = 0,
    this.isOrganizer = false,
  });

  final String id;
  final String name;
  final String venue;

  /// 6-digit join code (FR-8.1).
  final String joinCode;
  final DateTime startsAt;
  final DateTime endsAt;
  final int attendeeCount;
  final bool isOrganizer;
}

enum ReportReason { harassment, fakeProfile, spam, inappropriatePhoto, other }

extension ReportReasonLabel on ReportReason {
  String get label => switch (this) {
    ReportReason.harassment => 'Harassment',
    ReportReason.fakeProfile => 'Fake profile',
    ReportReason.spam => 'Spam',
    ReportReason.inappropriatePhoto => 'Inappropriate photo',
    ReportReason.other => 'Other',
  };
}

/// Per-field sharing (FR-2.2 / FR-11.1).
enum FieldSharing { everyone, matchesOnly, hidden }

extension FieldSharingLabel on FieldSharing {
  String get label => switch (this) {
    FieldSharing.everyone => 'Everyone nearby',
    FieldSharing.matchesOnly => 'Matches only',
    FieldSharing.hidden => 'Hidden',
  };
}
