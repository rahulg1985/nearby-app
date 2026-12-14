import 'package:flutter/material.dart';

import '../core/icebreakers.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/app_config.dart';
import '../state/app_state.dart';
import '../widgets/components.dart';
import 'photo_flow.dart';

/// Onboarding under one minute (§14.6): sign-in → age gate → profile →
/// tag picker → permission priming → radar. Max 5 steps, progress dots.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.state});
  final AppState state;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  bool _signingIn = false;
  DateTime? _dob;
  final _name = TextEditingController();
  final _headline = TextEditingController();
  final _profession = TextEditingController();
  final _college = TextEditingController();
  final _hometown = TextEditingController();
  final _selectedTags = <String>{};
  final _promptAnswer = TextEditingController();
  String _promptQuestion = profilePrompts.first;
  String? _photoBase64;
  final _modes = <MatchMode>{MatchMode.network, MatchMode.social};

  static const _tagOptions = <String, List<String>>{
    'Hobbies': [
      'Cricket',
      'Photography',
      'Board games',
      'Music',
      'Cooking',
      'Reading',
      'Hiking',
      'Chess',
      'Dancing',
      'Investing',
    ],
    'Sports': ['Cricket', 'Running', 'Badminton', 'Gym', 'Tennis', 'Yoga'],
    'Languages': ['Hindi', 'English', 'Spanish', 'Gujarati', 'Punjabi'],
    'Goals': [
      'Tech meetups',
      'Find friends',
      'Find mentors',
      'Find co-founder',
      'Activity partners',
    ],
  };

  bool get _ageOk {
    if (_dob == null) return false;
    final now = DateTime.now();
    var age = now.year - _dob!.year;
    if (now.month < _dob!.month ||
        (now.month == _dob!.month && now.day < _dob!.day)) {
      age--;
    }
    return age >= 18;
  }

  @override
  void dispose() {
    _name.dispose();
    _headline.dispose();
    _profession.dispose();
    _college.dispose();
    _hometown.dispose();
    _promptAnswer.dispose();
    super.dispose();
  }

  Future<void> _signIn(String provider) async {
    setState(() => _signingIn = true);
    try {
      await widget.state.signIn(provider);
      if (mounted) setState(() => _step = 1);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign-in failed. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Future<void> _finish() async {
    List<String> pick(String group) =>
        _tagOptions[group]!.where(_selectedTags.contains).toList();
    final profile = UserProfile(
      id: widget.state.userId ?? 'demo-me',
      displayName: _name.text.trim().isEmpty ? 'Rahul' : _name.text.trim(),
      headline: _headline.text.trim(),
      photoBase64: _photoBase64,
      promptQuestion: _promptAnswer.text.trim().isEmpty ? '' : _promptQuestion,
      promptAnswer: _promptAnswer.text.trim(),
      modes: _modes,
      tags: ProfileTags(
        profession: _profession.text.trim(),
        college: _college.text.trim(),
        hometown: _hometown.text.trim(),
        hobbies: pick('Hobbies'),
        sports: pick('Sports'),
        languages: pick('Languages'),
        goals: pick('Goals'),
      ),
    );
    await widget.state.completeOnboarding(profile);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final active = i <= _step;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? context.tokens.accent
                          : context.tokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: SingleChildScrollView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: _stepBody(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepBody(BuildContext context) {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            Icon(Icons.radar, size: 72, color: context.tokens.accent),
            const SizedBox(height: 20),
            Text(
              'Meet the right people\naround you',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Same college, same profession, same hobby — same room. '
              'You only see people who chose to be visible, and nobody '
              'can message you until you both wave.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 40),
            FilledButton.icon(
              onPressed: _signingIn ? null : () => _signIn('apple'),
              icon: const Icon(Icons.apple),
              label: const Text('Sign in with Apple'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _signingIn ? null : () => _signIn('google'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              icon: const Icon(Icons.g_mobiledata),
              label: const Text('Sign in with Google'),
            ),
            if (widget.state.isDemo) ...[
              const SizedBox(height: 16),
              Text(
                'Demo mode: sign-in is simulated, nearby people are seeded '
                'so you can test every flow.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.tokens.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Confirm your age',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              '${AppConfig.appName} is for adults (18+). Your date of birth '
              'is never shown to anyone.',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 52)),
              icon: const Icon(Icons.cake_outlined),
              label: Text(
                _dob == null
                    ? 'Select date of birth'
                    : 'Born ${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}',
              ),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime(1995),
                  firstDate: DateTime(1920),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _dob = picked);
              },
            ),
            if (_dob != null && !_ageOk) ...[
              const SizedBox(height: 12),
              Text(
                'You must be 18 or older to use ${AppConfig.appName}.',
                style: TextStyle(color: context.tokens.danger),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _ageOk ? () => setState(() => _step = 2) : null,
              child: const Text('Continue'),
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your profile', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'This is what nearby people see when you are visible.',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Display name'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _headline,
              decoration: const InputDecoration(
                labelText: 'Headline (e.g. Power Platform Architect)',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _profession,
              decoration: const InputDecoration(labelText: 'Profession'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _college,
              decoration: const InputDecoration(labelText: 'College'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _hometown,
              decoration: const InputDecoration(labelText: 'Hometown'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 20),
            Center(
              child: PhotoPickerAvatar(
                onPicked: (b64) => setState(() => _photoBase64 = b64),
                child: Avatar(
                  profile: UserProfile(
                    id: 'me-preview',
                    displayName: _name.text.trim().isEmpty
                        ? 'You'
                        : _name.text.trim(),
                    photoBase64: _photoBase64,
                  ),
                  size: 96,
                  ring: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _photoBase64 == null
                  ? 'Add a photo — profiles with photos get waved at more'
                  : 'Looking good! Tap to change',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: 20),
            Text('Your prompt', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in profilePrompts)
                  ChoiceChip(
                    label: Text(q),
                    selected: _promptQuestion == q,
                    onSelected: (_) => setState(() => _promptQuestion = q),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _promptAnswer,
              decoration: InputDecoration(
                labelText: 'Your answer',
                hintText: _promptQuestion,
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 20),
            Text(
              'I am here for',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final mode in MatchMode.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(mode.label),
                      selected: _modes.contains(mode),
                      onSelected: (on) => setState(() {
                        if (on) {
                          _modes.add(mode);
                        } else if (_modes.length > 1) {
                          _modes.remove(mode);
                        }
                      }),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => setState(() => _step = 3),
              child: const Text('Continue'),
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pick your tags',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Shared tags power your match score. Pick at least 3 — '
              'you can change them anytime.',
              style: TextStyle(color: context.tokens.textSecondary),
            ),
            for (final entry in _tagOptions.entries) ...[
              const SizedBox(height: 20),
              Text(
                entry.key.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in entry.value)
                    FilterChip(
                      label: Text(tag),
                      selected: _selectedTags.contains(tag),
                      onSelected: (on) => setState(() {
                        on ? _selectedTags.add(tag) : _selectedTags.remove(tag);
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _selectedTags.length >= 3
                  ? () => setState(() => _step = 4)
                  : null,
              child: Text(
                _selectedTags.length >= 3
                    ? 'Continue'
                    : 'Pick ${3 - _selectedTags.length} more',
              ),
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Two permissions, explained',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            _PermissionRow(
              icon: Icons.place_outlined,
              title: 'Location',
              body:
                  'Finds visible people within your radius. Your exact '
                  'location is never shown — only a distance band like '
                  '"< 500 m". No location history is stored.',
            ),
            const SizedBox(height: 16),
            _PermissionRow(
              icon: Icons.bluetooth,
              title: 'Bluetooth',
              body:
                  'Detects visible people in the same room, even indoors. '
                  'Identifiers rotate every few minutes and cannot be '
                  'traced back to you. Declining still gives you the '
                  'GPS-only radar.',
            ),
            const SizedBox(height: 16),
            _PermissionRow(
              icon: Icons.visibility_off_outlined,
              title: 'You start invisible',
              body:
                  'Visibility is off by default and always time-boxed. '
                  'Turn it on when you want to be found; it switches '
                  'itself off when the timer ends.',
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _finish,
              child: const Text('Start exploring'),
            ),
          ],
        );
    }
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: context.tokens.accent.withValues(alpha: 0.15),
          child: Icon(icon, color: context.tokens.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(body, style: TextStyle(color: context.tokens.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }
}
