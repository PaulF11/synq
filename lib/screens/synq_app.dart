import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/synq_state.dart';
import '../theme/synq_theme.dart';
import '../widgets/synq_shell.dart';
import 'dashboard_screen.dart';
import 'module_screens.dart';
import 'collaboration_screens.dart';
import 'auth_screen.dart';

class SynqApp extends StatelessWidget {
  const SynqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SYNQ',
      theme: SynqTheme.data(),
      home: const _SynqHome(),
    );
  }
}

class _SynqHome extends StatelessWidget {
  const _SynqHome();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    if (!state.authenticated) {
      return const AuthScreen();
    }
    final module = state.selectedModule;

    final screens = <String, Widget>{
      'Dashboard': const DashboardScreen(),
      'Quizzes': const QuizzesScreen(),
      'Discussions': const DiscussionsScreen(),
      'Study materials': const StudyMaterialsScreen(),
      'Collaboration': const CollaborationScreen(),
      'Progress': const ProgressScreen(),
      'Leaderboard': const LeaderboardScreen(),
      'Account': const ProfileScreen(),
      'Notifications': const NotificationsScreen(),
    };

    return SynqShell(
      title: module,
      child: screens[module] ?? const DashboardScreen(),
    );
  }
}
