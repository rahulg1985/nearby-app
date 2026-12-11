import 'package:flutter_test/flutter_test.dart';
import 'package:nearby_app/core/match_scoring.dart';
import 'package:nearby_app/core/models.dart';
import 'package:nearby_app/core/presence.dart';

void main() {
  group('match scoring (FR-6, on-device)', () {
    const me = ProfileTags(
      profession: 'Power Platform Architect',
      company: 'Mayer Brown',
      college: 'Purdue University',
      hobbies: ['Cricket', 'Board games'],
      languages: ['Hindi', 'English'],
      hometown: 'Indore',
      goals: ['Tech meetups'],
    );

    test('no shared tags scores zero with no explanation tags', () {
      const other = ProfileTags(
        profession: 'Chef',
        college: 'CIA',
        hobbies: ['Surfing'],
        languages: ['French'],
        hometown: 'Paris',
      );
      final r = scoreMatch(me, other);
      expect(r.score, 0);
      expect(r.sharedTags, isEmpty);
    });

    test('same college + profession + hobby scores high and explains', () {
      const other = ProfileTags(
        profession: 'Power Platform Architect',
        college: 'Purdue University',
        hobbies: ['Cricket'],
        languages: ['Hindi'],
      );
      final r = scoreMatch(me, other);
      expect(r.score, greaterThanOrEqualTo(60));
      expect(r.sharedTags,
          containsAll(['Purdue University', 'Cricket', 'Hindi']));
    });

    test('rare tags weigh more (cricket boost)', () {
      const cricket = ProfileTags(hobbies: ['Cricket']);
      const games = ProfileTags(hobbies: ['Board games']);
      expect(scoreMatch(me, cricket).score,
          greaterThan(scoreMatch(me, games).score));
    });

    test('mode filter: network ignores hobbies, social ignores college', () {
      const other = ProfileTags(
        college: 'Purdue University',
        hobbies: ['Cricket'],
      );
      final network = scoreMatch(me, other, mode: MatchMode.network);
      final social = scoreMatch(me, other, mode: MatchMode.social);
      expect(network.sharedTags, ['Purdue University']);
      expect(social.sharedTags, ['Cricket']);
    });

    test('case-insensitive tag matching', () {
      const other = ProfileTags(hobbies: ['cricket']);
      expect(scoreMatch(me, other).sharedTags, isNotEmpty);
    });
  });

  group('presence throttling (§13.2)', () {
    final t0 = DateTime(2026, 12, 11, 12);
    const home = GeoPoint(41.889, -87.635);

    test('never publishes while invisible or ghost', () {
      final throttle = PresenceThrottle();
      expect(
          throttle.shouldPublish(
              current: home, now: t0, visible: false, ghostMode: false),
          isFalse);
      expect(
          throttle.shouldPublish(
              current: home, now: t0, visible: true, ghostMode: true),
          isFalse);
    });

    test('first publish while visible goes through', () {
      final throttle = PresenceThrottle();
      expect(
          throttle.shouldPublish(
              current: home, now: t0, visible: true, ghostMode: false),
          isTrue);
    });

    test('stationary: no writes until 5 minutes pass', () {
      final throttle = PresenceThrottle()..recordPublished(home, t0);
      expect(
          throttle.shouldPublish(
              current: home,
              now: t0.add(const Duration(minutes: 2)),
              visible: true,
              ghostMode: false),
          isFalse);
      expect(
          throttle.shouldPublish(
              current: home,
              now: t0.add(const Duration(minutes: 5)),
              visible: true,
              ghostMode: false),
          isTrue);
    });

    test('moving ~100 m triggers an early publish', () {
      final throttle = PresenceThrottle()..recordPublished(home, t0);
      const moved = GeoPoint(41.8905, -87.635); // ~167 m north
      expect(
          throttle.shouldPublish(
              current: moved,
              now: t0.add(const Duration(minutes: 1)),
              visible: true,
              ghostMode: false),
          isTrue);
    });

    test('coordinates snap to ~100 m grid before publishing', () {
      final snapped = const GeoPoint(41.889123, -87.635456).snappedToGrid();
      expect(snapped.lat, 41.889);
      expect(snapped.lng, -87.635);
    });
  });

  group('geohash presence (§13.1)', () {
    test('encodes known coordinate', () {
      // Chicago Merchandise Mart area.
      expect(geohashEncode(41.889, -87.635), startsWith('dp3'));
      expect(geohashEncode(41.889, -87.635).length, 6);
    });

    test('neighbours are 8 distinct adjacent cells', () {
      final cell = geohashEncode(41.889, -87.635);
      final neighbours = geohashNeighbours(cell);
      expect(neighbours.length, 8);
      expect(neighbours.toSet().length, 8);
      expect(neighbours, isNot(contains(cell)));
      // Adjacent cells share the parent prefix at precision 5 mostly;
      // at minimum they are valid geohashes of the same length.
      expect(neighbours.every((n) => n.length == 6), isTrue);
    });
  });
}
