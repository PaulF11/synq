import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/synq_state.dart';
import '../theme/synq_theme.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    if (!state.demoMode) return _LiveDashboard(userName: state.userName);
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 20 : 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _WelcomeBanner(isMobile: isMobile, userName: state.userName),
              const SizedBox(height: 24),
              _MetricGrid(isMobile: isMobile),
              const SizedBox(height: 24),
              if (isMobile) ...[
                const _WeeklyGoal(),
                const SizedBox(height: 16),
                const _AvailableQuizzes(),
                const SizedBox(height: 16),
                const _CommunityCard(),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(flex: 690, child: _LearningChart()),
                    const SizedBox(width: 24),
                    const Expanded(flex: 406, child: _WeeklyGoal()),
                  ],
                ),
              const SizedBox(height: 24),
              if (!isMobile)
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 690, child: _AvailableQuizzes()),
                    SizedBox(width: 24),
                    Expanded(flex: 406, child: _CommunityCard()),
                  ],
                ),
              const SizedBox(height: 24),
              if (!isMobile)
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 690, child: _RecentActivity()),
                    SizedBox(width: 24),
                    Expanded(flex: 406, child: _LeaderboardPreview()),
                  ],
                )
              else
                const _RecentActivity(),
            ],
          ),
        ),
      ),
    );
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
        final currentId = context.read<SynqState>().studentId;
        final ownRank = leaderboard.cast<Map<String, dynamic>?>().firstWhere(
          (row) => row?['id'] == currentId,
          orElse: () => null,
        );
        final averageScore = summary['average_score'];
        final metrics = [
          ('Quizzes completed', '${_number(summary['attempt_count'])}'),
          (
            'Average score',
            '${averageScore is num ? averageScore.toStringAsFixed(1) : '0.0'}%',
          ),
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

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.isMobile, required this.userName});

  final bool isMobile;
  final String userName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 146),
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        color: SynqTheme.lightIndigo,
        borderRadius: BorderRadius.circular(12),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keep your momentum, ${userName.split(' ').first}.',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You’re building great habits.',
                  style: TextStyle(fontSize: 13, color: SynqTheme.slate),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'MONDAY, OCTOBER 20',
                        style: TextStyle(
                          color: SynqTheme.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Keep your momentum, ${userName.split(' ').first}.',
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'You’re building great habits. Ready for your next breakthrough?',
                        style: TextStyle(fontSize: 14, color: SynqTheme.slate),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () {},
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(172, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text('Explore quizzes →'),
                ),
              ],
            ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.isMobile});

  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final cards = const [
      ('Average quiz score', '86%', '↑ 8% from last month'),
      ('Quizzes completed', '24', '6 completed this week'),
      ('Study time', '12.5 h', '↑ 2.5 h this week'),
      ('Global ranking', '#42', 'Top 8% of students'),
    ];
    if (isMobile) {
      return GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 1.7,
        children: [
          for (final card in cards.take(2))
            _MetricCard(label: card.$1, value: card.$2, trend: card.$3),
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 24),
          Expanded(
            child: _MetricCard(
              label: cards[i].$1,
              value: cards[i].$2,
              trend: cards[i].$3,
            ),
          ),
        ],
      ],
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

class _LearningChart extends StatelessWidget {
  const _LearningChart();

  @override
  Widget build(BuildContext context) {
    final heights = <double>[52.0, 82.0, 64.0, 102.0, 78.0, 114.0, 90.0];
    final labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Container(
      height: 270,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynqTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Learning activity',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Time spent learning this week',
                      style: TextStyle(fontSize: 12, color: SynqTheme.slate),
                    ),
                  ],
                ),
              ),
              Text(
                'This week ▾',
                style: TextStyle(fontSize: 12, color: SynqTheme.slate),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < heights.length; i++) ...[
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 32,
                          height: heights[i],
                          decoration: BoxDecoration(
                            color: i == 5
                                ? SynqTheme.primary
                                : SynqTheme.chartLavender,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          labels[i],
                          style: const TextStyle(
                            fontSize: 11,
                            color: SynqTheme.slate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyGoal extends StatelessWidget {
  const _WeeklyGoal();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 270,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynqTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your weekly goal',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            '4 of 5 learning days completed',
            style: TextStyle(fontSize: 12, color: SynqTheme.slate),
          ),
          const SizedBox(height: 10),
          const Text(
            '80%',
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              color: SynqTheme.primary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'One more day to reach your goal.',
            style: TextStyle(fontSize: 13, color: SynqTheme.slate),
          ),
          const Spacer(),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: const LinearProgressIndicator(
              value: 0.8,
              minHeight: 9,
              backgroundColor: SynqTheme.lightIndigo,
              color: SynqTheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'M    T    W    T    F    S    S',
            style: TextStyle(
              fontSize: 13,
              color: SynqTheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailableQuizzes extends StatelessWidget {
  const _AvailableQuizzes();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynqTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Pick up a new challenge',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                'View all quizzes →',
                style: TextStyle(
                  fontSize: 11,
                  color: SynqTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const _QuizRow(
            symbol: '∑',
            title: 'Calculus: Derivatives',
            detail: 'Mathematics · 15 questions',
            level: 'Intermediate',
          ),
          const Divider(height: 24),
          const _QuizRow(
            symbol: 'CS',
            title: 'Data Structures Essentials',
            detail: 'Computer Science · 20 questions',
            level: 'Beginner',
          ),
        ],
      ),
    );
  }
}

class _QuizRow extends StatelessWidget {
  const _QuizRow({
    required this.symbol,
    required this.title,
    required this.detail,
    required this.level,
  });

  final String symbol;
  final String title;
  final String detail;
  final String level;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: SynqTheme.lightIndigo,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            symbol,
            style: const TextStyle(
              color: SynqTheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(fontSize: 12, color: SynqTheme.slate),
              ),
              Text(
                level,
                style: const TextStyle(fontSize: 10, color: SynqTheme.primary),
              ),
            ],
          ),
        ),
        OutlinedButton(onPressed: () {}, child: const Text('Start quiz')),
      ],
    );
  }
}

class _CommunityCard extends StatelessWidget {
  const _CommunityCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 278),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynqTheme.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Around your community',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 18),
          Text(
            'NEW DISCUSSION',
            style: TextStyle(
              fontSize: 10,
              color: SynqTheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'How do you approach integration by parts?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 8),
          Text(
            '8 answers · Mathematics · 12 min ago',
            style: TextStyle(fontSize: 11, color: SynqTheme.slate),
          ),
          Divider(height: 32),
          Text(
            'RECENTLY SHARED',
            style: TextStyle(
              fontSize: 10,
              color: SynqTheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Data Structures — Review Notes.pdf',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          SizedBox(height: 6),
          Text(
            'Miguel Santos · 2.4 MB · Download ↓',
            style: TextStyle(fontSize: 11, color: SynqTheme.slate),
          ),
        ],
      ),
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynqTheme.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent activity',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Completed Data Structures',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              Text(
                '90% · Today, 10:42 AM',
                style: TextStyle(fontSize: 11, color: SynqTheme.slate),
              ),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Answered a question on binary search',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              Text(
                '+20 points · Yesterday',
                style: TextStyle(fontSize: 11, color: SynqTheme.slate),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LeaderboardPreview extends StatelessWidget {
  const _LeaderboardPreview();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynqTheme.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Global leaderboard',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text('01   Alyssa Tan', style: TextStyle(fontSize: 12)),
              ),
              Text(
                '4,280 pts',
                style: TextStyle(
                  fontSize: 11,
                  color: SynqTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  '42   You · Sofia Reyes',
                  style: TextStyle(fontSize: 12, color: SynqTheme.primary),
                ),
              ),
              Text(
                '2,480 pts',
                style: TextStyle(
                  fontSize: 11,
                  color: SynqTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
