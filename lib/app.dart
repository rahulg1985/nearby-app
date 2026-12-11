import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/models.dart';
import 'core/theme.dart';
import 'features/discovery.dart';
import 'features/events_settings.dart';
import 'features/inbox_chat.dart';
import 'features/onboarding.dart';
import 'features/profile_card.dart';
import 'services/app_config.dart';
import 'state/app_state.dart';

class NearbyApp extends StatelessWidget {
  const NearbyApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) => state.onboarded
            ? HomeShell(state: state)
            : OnboardingScreen(state: state),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});
  final AppState state;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _matchScreenOpen = false;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_maybeShowMatch);
  }

  @override
  void dispose() {
    widget.state.removeListener(_maybeShowMatch);
    super.dispose();
  }

  void _maybeShowMatch() {
    final match = widget.state.pendingMatch;
    if (match == null || _matchScreenOpen || !mounted) return;
    _matchScreenOpen = true;
    HapticFeedback.heavyImpact();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (context) => MatchMomentScreen(
            state: widget.state,
            thread: match,
            onStartChat: (thread) {
              widget.state.clearPendingMatch();
              Navigator.of(context).pop();
              _openThread(thread);
            },
          ),
        ))
        .whenComplete(() => _matchScreenOpen = false);
  }

  void _openThread(MatchThread thread) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) =>
          ChatScreen(state: widget.state, threadId: thread.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final waveCount = state.incomingWaves.length;
        return Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              DiscoveryScreen(state: state),
              InboxScreen(state: state, onOpenThread: _openThread),
              EventsScreen(state: state),
              SettingsScreen(state: state),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(
                  icon: Icon(Icons.radar), label: 'Nearby'),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: waveCount > 0,
                  label: Text('$waveCount'),
                  child: const Icon(Icons.waving_hand_outlined),
                ),
                label: 'Waves',
              ),
              const NavigationDestination(
                  icon: Icon(Icons.event_outlined), label: 'Events'),
              const NavigationDestination(
                  icon: Icon(Icons.person_outline), label: 'Profile'),
            ],
          ),
        );
      },
    );
  }
}
