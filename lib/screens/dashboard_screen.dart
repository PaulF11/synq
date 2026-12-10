import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/synq_state.dart';
import '../theme/synq_theme.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    return _LiveDashboard(userName: state.userName);
  }
}

class _LiveDashboard extends StatefulWidget {
  const _LiveDashboard({required this.userName});

  final String userName;

  @override
  State<_LiveDashboard> createState() => _LiveDashboardState();
}

class _LiveDashboardState extends State<_LiveDashboard> {
  late Future<List<dynamic>> data;

  @override
  void initState() {
    super.initState();
    data = _load();
  }

  Future<List<dynamic>> _load() {
    final api = context.read<SynqState>().api;
    return Future.wait<dynamic>([
      api.getProgress(),
      api.getQuizzes(),
      api.getDiscussions(),
      api.getMaterials(),
      api.getLeaderboard(),
      api.getNotifications(),
      api.getChallenges(),
      api.getStudyGroups(),
    ]);
  }

  int _number(dynamic value) =>
      value is int ? value : int.tryParse('$value') ?? 0;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Could not load your dashboard: ${snapshot.error}'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => data = _load()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        final values = snapshot.data!;
        final progress = values[0] as Map<String, dynamic>;
        final summary = progress['summary'] as Map<String, dynamic>;
        final quizzes = values[1] as List<dynamic>;
        final discussions = values[2] as List<dynamic>;
        final materials = values[3] as List<dynamic>;
        final leaderboard = values[4] as List<dynamic>;
        final notifications = values[5] as List<dynamic>;
        final challenges = values[6] as List<dynamic>;
        final groups = values[7] as List<dynamic>;
        final currentId = context.read<SynqState>().studentId;
        final ownRank = leaderboard.cast<Map<String, dynamic>?>().firstWhere(
          (row) => row?['id'] == currentId,
          orElse: () => null,
        );
        final averageScore =
            double.tryParse('${summary['average_score']}') ?? 0;
        final metrics = [
          ('Quizzes completed', '${_number(summary['attempt_count'])}'),
          ('Average score', '${averageScore.toStringAsFixed(1)}%'),
          ('Available quizzes', '${quizzes.length}'),
          (
            'Global ranking',
            ownRank == null ? '—' : '#${_number(ownRank['position'])}',
          ),
        ];

        return SingleChildScrollView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 20 : 36,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome, ${widget.userName}.',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your learning activity and community updates.',
                    style: TextStyle(color: SynqTheme.slate),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final metric in metrics)
                        SizedBox(
                          width: 250,
                          child: _MetricCard(
                            label: metric.$1,
                            value: metric.$2,
                            trend: 'Live account data',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _LiveSection(
                    title: 'Recent quizzes',
                    emptyMessage: 'No quizzes are available yet.',
                    items: quizzes.take(3).map((item) {
                      final row = item as Map<String, dynamic>;
                      return '${row['title']} · ${row['subject']}';
                    }).toList(),
                    onOpen: () =>
                        context.read<SynqState>().selectModule('Quizzes'),
                  ),
                  const SizedBox(height: 16),
                  _LiveSection(
                    title: 'Recent discussions',
                    emptyMessage: 'No discussions have been posted yet.',
                    items: discussions.take(3).map((item) {
                      final row = item as Map<String, dynamic>;
                      return '${row['title']} · ${row['answer_count'] ?? 0} answers';
                    }).toList(),
                    onOpen: () =>
                        context.read<SynqState>().selectModule('Discussions'),
                  ),
                  const SizedBox(height: 16),
                  _LiveSection(
                    title: 'Study materials',
                    emptyMessage: 'No study materials have been shared yet.',
                    items: materials.take(3).map((item) {
                      final row = item as Map<String, dynamic>;
                      return '${row['title']} · ${row['subject']}';
                    }).toList(),
                    onOpen: () => context.read<SynqState>().selectModule(
                      'Study materials',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LiveSection(
                    title: 'Notifications',
                    emptyMessage: 'No notifications have been generated yet.',
                    items: notifications.take(3).map((item) {
                      final row = item as Map<String, dynamic>;
                      return '${row['title']} · ${row['body'] ?? ''}';
                    }).toList(),
                    onOpen: () => context.read<SynqState>().selectModule(
                      'Notifications',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LiveSection(
                    title: 'Quiz challenges',
                    emptyMessage: 'No quiz challenges have been created yet.',
                    items: challenges.take(3).map((item) {
                      final row = item as Map<String, dynamic>;
                      return '${row['quiz_title']} · ${row['status']}';
                    }).toList(),
                    onOpen: () => context.read<SynqState>().selectModule(
                      'Collaboration',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LiveSection(
                    title: 'Study groups',
                    emptyMessage: 'No study groups are available yet.',
                    items: groups.take(3).map((item) {
                      final row = item as Map<String, dynamic>;
                      return '${row['name']} · ${row['subject']} · ${row['member_count'] ?? 0} members';
                    }).toList(),
                    onOpen: () => context.read<SynqState>().selectModule(
                      'Collaboration',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LiveSection extends StatelessWidget {
  const _LiveSection({
    required this.title,
    required this.emptyMessage,
    required this.items,
    required this.onOpen,
  });

  final String title;
  final String emptyMessage;
  final List<String> items;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(onPressed: onOpen, child: const Text('View all')),
              ],
            ),
            if (items.isEmpty)
              Text(emptyMessage, style: const TextStyle(color: SynqTheme.slate))
            else
              for (final item in items)
                ListTile(dense: true, title: Text(item)),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.trend,
  });

  final String label;
  final String value;
  final String trend;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 114,
      padding: const EdgeInsets.fromLTRB(18, 13, 18, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SynqTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: SynqTheme.slate),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          Text(
            trend,
            style: const TextStyle(fontSize: 10, color: SynqTheme.positive),
          ),
        ],
      ),
    );
  }
}
