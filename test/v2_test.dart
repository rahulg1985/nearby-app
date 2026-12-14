import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearby_app/core/icebreakers.dart';
import 'package:nearby_app/core/models.dart';
import 'package:nearby_app/core/photo_crop.dart';
import 'package:nearby_app/core/theme.dart';
import 'package:nearby_app/features/inbox_chat.dart';
import 'package:nearby_app/features/profile_card.dart';
import 'package:nearby_app/services/demo_backend.dart';
import 'package:nearby_app/services/sensors.dart';
import 'package:nearby_app/state/app_state.dart';
import 'package:nearby_app/widgets/components.dart';
import 'package:nearby_app/widgets/motion.dart';

AppState demoState() => AppState(
  backend: DemoBackend(),
  location: DemoLocationService(),
  ble: DemoBleService(),
);

const priya = UserProfile(
  id: 'priya',
  displayName: 'Priya Sharma',
  headline: 'Power Platform Consultant',
  promptQuestion: 'Ask me about…',
  promptAnswer: 'Copilot agents that actually ship',
  tags: ProfileTags(hobbies: ['Cricket'], languages: ['Hindi']),
);

void main() {
  group('icebreakers', () {
    test('prompt first, then shared-tag openers, max 3', () {
      final out = icebreakersFor(
        other: priya,
        sharedTags: ['Cricket', 'Hindi', 'Purdue'],
      );
      expect(out.length, 3);
      expect(out.first, contains('Copilot agents'));
      expect(out[1], contains('cricket'));
    });

    test('falls back gracefully with no prompt or tags', () {
      final out = icebreakersFor(
        other: const UserProfile(id: 'x', displayName: 'Sam'),
        sharedTags: const [],
      );
      expect(out, isNotEmpty);
      expect(out.first, contains('Sam'));
    });

    test('match context line', () {
      expect(
        matchContextLine(sharedTags: ['Cricket', 'Hindi'], inThisRoom: true),
        'Matched · share Cricket + Hindi · in this room',
      );
      expect(matchContextLine(sharedTags: const []), 'Matched');
    });
  });

  group('photo crop math', () {
    test('centred cover crop of a wide image', () {
      final r = squareCropRect(
        imageWidth: 1600,
        imageHeight: 900,
        viewport: 300,
        zoom: 1,
        panX: 0,
        panY: 0,
      );
      expect(r.size, 900);
      expect(r.x, 350);
      expect(r.y, 0);
    });

    test('zoom shrinks the crop and pan clamps inside', () {
      final r = squareCropRect(
        imageWidth: 1000,
        imageHeight: 1000,
        viewport: 300,
        zoom: 2,
        panX: 10000,
        panY: -10000,
      );
      expect(r.size, 500);
      expect(r.x, 0); // pan right => crop window moves left
      expect(r.y, 500); // pan up => crop window moves down, clamped
    });
  });

  test('profile photo + prompt round-trip through map', () {
    final p = priya.copyWith(photoBase64: base64Encode([1, 2, 3]));
    final back = UserProfile.fromMap(p.id, p.toMap());
    expect(back.photoBase64, p.photoBase64);
    expect(back.hasPrompt, isTrue);
    expect(back.completeness, greaterThan(priya.completeness - 0.001));
  });

  testWidgets('match celebration renders controls immediately', (tester) async {
    final state = demoState();
    await tester.runAsync(() async {
      await state.signIn('apple');
      await state.completeOnboarding(
        const UserProfile(
          id: 'demo-me',
          displayName: 'Rahul',
          tags: ProfileTags(hobbies: ['Cricket']),
        ),
      );
    });
    final thread = MatchThread(
      id: 'match-priya',
      other: priya,
      messages: const [],
      matchedAt: DateTime.now(),
      sharedTags: const ['Cricket', 'Hindi'],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: MatchMomentScreen(
          state: state,
          thread: thread,
          onStartChat: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('You both waved! 🎉'), findsOneWidget);
    expect(find.text('Start chat'), findsOneWidget);
    expect(find.text('Keep browsing'), findsOneWidget);
    expect(find.byType(ConfettiOverlay), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('chat shows context strip and tappable icebreakers', (
    tester,
  ) async {
    final state = demoState();
    await tester.runAsync(() async {
      await state.signIn('apple');
      await state.completeOnboarding(
        const UserProfile(
          id: 'demo-me',
          displayName: 'Rahul',
          tags: ProfileTags(
            profession: 'Power Platform Architect',
            hobbies: ['Cricket'],
            goals: ['Tech meetups'],
          ),
        ),
      );
      await state.wave(state.incomingWaves.first);
    });
    final thread = state.threads.first;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: ChatScreen(state: state, threadId: thread.id),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Matched · share'), findsOneWidget);
    expect(find.text('TAP TO SEND AN OPENER'), findsOneWidget);
    final chips = find.byType(FilledButton);
    expect(chips, findsWidgets);
    await tester.ensureVisible(chips.first);
    await tester.pump();
    await tester.tap(chips.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.threads.first.messages, isNotEmpty);
    expect(state.threads.first.messages.first.fromMe, isTrue);
    // Let the simulated reply timer fire so no timer is left pending.
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('profile header is photo-forward with prompt-ready layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: const Scaffold(body: ProfilePhotoHeader(profile: priya)),
      ),
    );
    await tester.pump();
    expect(find.text('Priya Sharma'), findsOneWidget);
    expect(find.text('Power Platform Consultant'), findsOneWidget);
    expect(find.text('PS'), findsOneWidget); // gradient placeholder initials
  });

  testWidgets('visibility pill shows countdown ring when visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: VisibilityPill(
              isVisible: true,
              ghostMode: false,
              remaining: const Duration(minutes: 30),
              total: const Duration(hours: 1),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.textContaining('Visible · 30m left'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('reduce motion: stagger renders child immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: StaggerEntrance(index: 5, child: Text('hello')),
          ),
        ),
      ),
    );
    expect(find.text('hello'), findsOneWidget);
    // No entrance animation wrapper under Reduce Motion.
    expect(
      find.ancestor(
        of: find.text('hello'),
        matching: find.byType(TweenAnimationBuilder<double>),
      ),
      findsNothing,
    );
  });

  testWidgets('golden: match celebration + profile header (dark)',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = demoState();
    await tester.runAsync(() async {
      await state.signIn('apple');
      await state.completeOnboarding(const UserProfile(
        id: 'demo-me',
        displayName: 'Rahul Gupta',
        tags: ProfileTags(hobbies: ['Cricket']),
      ));
    });
    final thread = MatchThread(
      id: 'match-priya',
      other: priya,
      messages: const [],
      matchedAt: DateTime.now(),
      sharedTags: const ['Cricket', 'Hindi'],
    );
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      home: MatchMomentScreen(
          state: state, thread: thread, onStartChat: (_) {}),
    ));
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(find.byType(Scaffold),
        matchesGoldenFile('goldens/match_celebration_dark.png'));
    await tester.pump(const Duration(seconds: 3));
  });
}
