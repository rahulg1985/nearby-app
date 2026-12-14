/// On-device conversation starters (V2). Generated purely from shared tags
/// and the other person's prompt — no cloud AI, nothing leaves the phone.
library;

import 'models.dart';

/// Pick-from-list profile prompts (Hinge lesson: one prompt gives the wave
/// a reason and chat a first line).
const profilePrompts = <String>[
  'Ask me about…',
  'Best spot near here?',
  'Working on…',
  'Here to find…',
  'Two truths and a lie',
  'My weekend usually looks like…',
];

/// Up to three tappable openers for a fresh match.
List<String> icebreakersFor({
  required UserProfile other,
  required List<String> sharedTags,
}) {
  final first = other.displayName.trim().split(RegExp(r'\s+')).first;
  final out = <String>[];

  if (other.hasPrompt) {
    out.add(
      'Hi $first! "${other.promptQuestion}" — '
      '${other.promptAnswer} — tell me more?',
    );
  }
  for (final tag in sharedTags) {
    if (out.length >= 3) break;
    out.add(_forTag(first, tag));
  }
  if (out.isEmpty) {
    out.addAll([
      'Hi $first! What brings you here today?',
      'Hey $first — fancy a coffee nearby sometime?',
    ]);
  }
  return out.take(3).toList();
}

String _forTag(String first, String tag) {
  final t = tag.toLowerCase();
  if (t.contains('cricket')) {
    return 'Hi $first! Fellow cricket fan — where do you usually play?';
  }
  if (t.contains('coffee') || t.contains('chai')) {
    return 'Hi $first! Best coffee spot around here, in your opinion?';
  }
  if (t.contains('running') ||
      t.contains('gym') ||
      t.contains('yoga') ||
      t.contains('badminton') ||
      t.contains('tennis')) {
    return 'Hi $first! We both do $tag — training for anything?';
  }
  if (t.contains('meetup') ||
      t.contains('mentor') ||
      t.contains('co-founder') ||
      t.contains('friends')) {
    return 'Hi $first! Saw you are into $tag too — what are you hoping to find?';
  }
  if (t.contains('hindi') ||
      t.contains('gujarati') ||
      t.contains('punjabi') ||
      t.contains('spanish')) {
    return 'Hi $first! Nice to meet a fellow $tag speaker nearby.';
  }
  return 'Hi $first! We both share $tag — how did you get into it?';
}

/// One-line match context for the chat header strip:
/// "Matched · share Cricket + Hindi · in this room".
String matchContextLine({
  required List<String> sharedTags,
  bool inThisRoom = false,
  String? eventName,
}) {
  final parts = <String>['Matched'];
  if (sharedTags.isNotEmpty) {
    parts.add('share ${sharedTags.take(2).join(' + ')}');
  }
  if (inThisRoom) {
    parts.add('in this room');
  } else if (eventName != null && eventName.isNotEmpty) {
    parts.add(eventName);
  }
  return parts.join(' · ');
}
