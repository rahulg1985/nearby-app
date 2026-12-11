import 'models.dart';

/// Rarity-weighted, on-device match scoring (FR-6, §13.3).
///
/// Score = sum of shared-tag weights, where rare tags weigh more. The weight
/// table is server-configurable in production (a small cached config doc);
/// [MatchWeights.defaults] mirrors the doc's indicative weights. Scoring
/// runs on the phone for both GPS and BLE results — no per-match server
/// compute, and the server never learns who you ranked highest.
class MatchWeights {
  const MatchWeights({
    this.sameCompany = 30,
    this.sameCollege = 30,
    this.sameProfession = 20,
    this.sameHometown = 15,
    this.sharedHobby = 10,
    this.sharedSport = 10,
    this.sharedLanguage = 10,
    this.sharedGoal = 10,

    /// Extra multiplier for tags that are rare in the local population,
    /// e.g. sharing "cricket" in Chicago (§5.6). Keyed by lowercase tag.
    this.rarityBoost = const {'cricket': 1.6, 'badminton': 1.4, 'hindi': 1.3},
  });

  final int sameCompany;
  final int sameCollege;
  final int sameProfession;
  final int sameHometown;
  final int sharedHobby;
  final int sharedSport;
  final int sharedLanguage;
  final int sharedGoal;
  final Map<String, double> rarityBoost;

  static const defaults = MatchWeights();

  factory MatchWeights.fromMap(Map<String, dynamic> m) => MatchWeights(
        sameCompany: (m['sameCompany'] as num?)?.toInt() ?? 30,
        sameCollege: (m['sameCollege'] as num?)?.toInt() ?? 30,
        sameProfession: (m['sameProfession'] as num?)?.toInt() ?? 20,
        sameHometown: (m['sameHometown'] as num?)?.toInt() ?? 15,
        sharedHobby: (m['sharedHobby'] as num?)?.toInt() ?? 10,
        sharedSport: (m['sharedSport'] as num?)?.toInt() ?? 10,
        sharedLanguage: (m['sharedLanguage'] as num?)?.toInt() ?? 10,
        sharedGoal: (m['sharedGoal'] as num?)?.toInt() ?? 10,
      );
}

class MatchResult {
  const MatchResult({required this.score, required this.sharedTags});

  /// 0..100, for the score ring.
  final int score;

  /// Human-readable shared tags — the card always explains the match (FR-6.2).
  final List<String> sharedTags;
}

String _norm(String s) => s.trim().toLowerCase();

/// Computes the match between [me] and [other]. Pure and deterministic so it
/// is trivially unit-testable and identical on iOS/Android.
MatchResult scoreMatch(
  ProfileTags me,
  ProfileTags other, {
  MatchWeights weights = MatchWeights.defaults,
  MatchMode? mode,
}) {
  var raw = 0.0;
  final shared = <String>[];

  bool sameField(String a, String b) =>
      a.trim().isNotEmpty && _norm(a) == _norm(b);

  void addField(String a, String b, int weight, String label) {
    if (sameField(a, b)) {
      raw += weight;
      shared.add(label);
    }
  }

  void addList(List<String> a, List<String> b, int weight) {
    final bNorm = {for (final t in b) _norm(t): t};
    for (final t in a) {
      final hit = bNorm[_norm(t)];
      if (hit != null) {
        raw += weight * (weights.rarityBoost[_norm(t)] ?? 1.0);
        shared.add(hit);
      }
    }
  }

  final network = mode == null || mode == MatchMode.network;
  final social = mode == null || mode == MatchMode.social;

  if (network) {
    addField(me.company, other.company, weights.sameCompany, other.company);
    addField(me.college, other.college, weights.sameCollege, other.college);
    addField(me.profession, other.profession, weights.sameProfession,
        other.profession);
    addList(me.goals, other.goals, weights.sharedGoal);
  }
  if (social) {
    addField(
        me.hometown, other.hometown, weights.sameHometown, other.hometown);
    addList(me.hobbies, other.hobbies, weights.sharedHobby);
    addList(me.sports, other.sports, weights.sharedSport);
    addList(me.languages, other.languages, weights.sharedLanguage);
  }

  // Normalize: ~90 raw points (e.g. same college + profession + two hobbies)
  // reads as a near-perfect match. Soft cap keeps the ring meaningful.
  final score = (100 * raw / (raw + 45)).round().clamp(0, 100);
  return MatchResult(score: score, sharedTags: shared);
}
