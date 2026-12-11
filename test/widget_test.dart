import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearby_app/app.dart';
import 'package:nearby_app/core/models.dart';
import 'package:nearby_app/core/theme.dart';
import 'package:nearby_app/services/demo_backend.dart';
import 'package:nearby_app/services/sensors.dart';
import 'package:nearby_app/state/app_state.dart';
import 'package:nearby_app/widgets/components.dart';

AppState demoState() => AppState(
      backend: DemoBackend(),
      location: DemoLocationService(),
      ble: DemoBleService(),
    );

void main() {
  testWidgets('onboarding starts with sign-in and demo note',
      (tester) async {
    await tester.pumpWidget(NearbyApp(state: demoState()));
    expect(find.text('Sign in with Apple'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.textContaining('Demo mode'), findsOneWidget);
  });

  testWidgets('discovery: invisible first, radar after going visible',
      (tester) async {
    final state = demoState();
    await tester.runAsync(() async {
      await state.signIn('apple');
      await state.completeOnboarding(const UserProfile(
      id: 'demo-me',
      displayName: 'Rahul',
      headline: 'Power Platform Architect',
      tags: ProfileTags(
        profession: 'Power Platform Architect',
        college: 'Purdue University',
        hobbies: ['Cricket', 'Board games'],
        languages: ['Hindi', 'English'],
      ),
      ));
    });
    await tester.pumpWidget(NearbyApp(state: state));
    await tester.pump();

    // Privacy-first: invisible until he chooses (§14.5).
    expect(find.text("You're invisible"), findsOneWidget);

    await tester.runAsync(
        () => state.goVisible(const Duration(hours: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('people nearby'), findsOneWidget);
    expect(find.textContaining('in this room'), findsWidgets);
    // Visibility pill shows countdown.
    expect(find.textContaining('Visible ·'), findsOneWidget);

    await tester.runAsync(() => state.endVisibility());
  });

  testWidgets('wave back at incoming wave creates a match', (tester) async {
    final state = demoState();
    await tester.runAsync(() async {
      await state.signIn('apple');
      await state.completeOnboarding(const UserProfile(
      id: 'demo-me',
      displayName: 'Rahul',
        tags: ProfileTags(hobbies: ['Cricket']),
      ));
    });
    expect(state.incomingWaves, isNotEmpty);
    final person = state.incomingWaves.first;
    await tester.runAsync(() => state.wave(person));
    expect(state.waveStates[person.id], WaveState.matched);
    expect(state.pendingMatch?.other.id, person.id);
    expect(state.threads, isNotEmpty);
  });

  testWidgets('golden: score ring + band pill + wave button (dark)',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ScoreRing(score: 82, size: 96),
                const SizedBox(height: 16),
                const BandPill(band: DistanceBand.inVenue, ble: true),
                const SizedBox(height: 16),
                WaveButton(state: WaveState.none, onWave: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/components_dark.png'),
    );
  });
}
