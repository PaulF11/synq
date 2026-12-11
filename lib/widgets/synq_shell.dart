import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/synq_state.dart';
import '../theme/synq_theme.dart';

Future<void> confirmSignOut(BuildContext context) async {
  final shouldSignOut = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text('Are you sure you want to log out of SYNQ?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (shouldSignOut == true && context.mounted) {
    await context.read<SynqState>().signOut();
  }
}

class SynqShell extends StatelessWidget {
  const SynqShell({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  static const modules = <String, IconData>{
    'Dashboard': Icons.grid_view_outlined,
    'Quizzes': Icons.quiz_outlined,
    'Discussions': Icons.chat_bubble_outline,
    'Study materials': Icons.folder_outlined,
    'Collaboration': Icons.groups_outlined,
    'Progress': Icons.bar_chart_outlined,
    'Leaderboard': Icons.emoji_events_outlined,
    'Account': Icons.person_outline,
    'Notifications': Icons.notifications_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      drawer: isDesktop
          ? null
          : const SizedBox(width: 248, child: _MobileDrawer()),
      body: Row(
        children: [
          if (isDesktop) const _DesktopSidebar(),
          Expanded(
            child: Column(
              children: [
                _TopHeader(title: title),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: SynqTheme.background,
                    child: SafeArea(top: false, child: child),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : _MobileBottomNav(selected: state.selectedModule),
    );
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 600;
    final isTight = width < 1200;
    final isCompact = width < 1200;
    final state = context.watch<SynqState>();
    return Container(
      height: isMobile ? 64 : 108,
      padding: EdgeInsets.fromLTRB(
        isMobile ? 20 : 36,
        isMobile ? 0 : 24,
        isMobile ? 16 : 36,
        0,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: SynqTheme.border)),
      ),
      child: Row(
        children: [
          if (isMobile)
            IconButton(
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: isMobile ? 20 : 27,
                    fontWeight: FontWeight.w700,
                    color: SynqTheme.ink,
                  ),
                ),
                if (!isTight)
                  const Text(
                    'Your learning, all in sync.',
                    style: TextStyle(fontSize: 14, color: SynqTheme.slate),
                  ),
              ],
            ),
          ),
          if (!isTight) ...[
            if (!isCompact) ...[
              SizedBox(
                width: 278,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search quizzes, discussions…',
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 24),
            ],
            IconButton(
              tooltip: 'Notifications',
              icon: const Icon(Icons.notifications_none, size: 20),
              onPressed: () =>
                  context.read<SynqState>().selectModule('Notifications'),
            ),
            const SizedBox(width: 24),
            InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => context.read<SynqState>().selectModule('Account'),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: SynqTheme.lightIndigo,
                backgroundImage: state.avatarImageData == null
                    ? (state.avatarUrl == null
                          ? null
                          : NetworkImage(state.avatarUrl!))
                    : MemoryImage(base64Decode(state.avatarImageData!)),
                child: state.avatarImageData == null && state.avatarUrl == null
                    ? Text(
                        _initials(state.userName),
                        style: const TextStyle(color: SynqTheme.primary),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              state.userName.split(' ').first,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Logout',
              icon: const Icon(Icons.logout),
              onPressed: () => confirmSignOut(context),
            ),
          ] else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: SynqTheme.lightIndigo,
                  backgroundImage: state.avatarImageData == null
                      ? (state.avatarUrl == null
                            ? null
                            : NetworkImage(state.avatarUrl!))
                      : MemoryImage(base64Decode(state.avatarImageData!)),
                  child:
                      state.avatarImageData == null && state.avatarUrl == null
                      ? Text(
                          _initials(state.userName),
                          style: const TextStyle(
                            color: SynqTheme.primary,
                            fontSize: 12,
                          ),
                        )
                      : null,
                ),
                IconButton(
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: 'Logout',
                  icon: const Icon(Icons.logout, size: 20),
                  onPressed: () => confirmSignOut(context),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    return Container(
      width: 248,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SYNQ',
                  style: TextStyle(
                    color: SynqTheme.primary,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'LEARN. SHARE. GROW.',
                  style: TextStyle(
                    color: SynqTheme.slate,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 34),
          const Padding(
            padding: EdgeInsets.only(left: 12, bottom: 8),
            child: Text(
              'WORKSPACE',
              style: TextStyle(
                color: SynqTheme.slate,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final entry in SynqShell.modules.entries)
            _NavItem(
              label: entry.key,
              icon: entry.value,
              selected: state.selectedModule == entry.key,
              onTap: () => state.selectModule(entry.key),
            ),
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SynqTheme.lightIndigo,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Better, together.',
                  style: TextStyle(
                    color: SynqTheme.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Share what you know.\nLearn something new.',
                  style: TextStyle(color: SynqTheme.slate, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: SynqTheme.lightIndigo,
                child: Text(
                  _initials(state.userName),
                  style: const TextStyle(color: SynqTheme.primary),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.userName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Student account',
                    style: TextStyle(fontSize: 11, color: SynqTheme.slate),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty);
  return parts.take(2).map((part) => part[0].toUpperCase()).join();
}

class _MobileDrawer extends StatelessWidget {
  const _MobileDrawer();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SynqState>();
    return Drawer(
      child: ListView(
        children: [
          const DrawerHeader(
            child: Text(
              'SYNQ',
              style: TextStyle(
                color: SynqTheme.primary,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final entry in SynqShell.modules.entries)
            ListTile(
              leading: Icon(entry.value),
              title: Text(entry.key),
              selected: state.selectedModule == entry.key,
              selectedColor: SynqTheme.primary,
              onTap: () {
                state.selectModule(entry.key);
                Navigator.pop(context);
              },
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? const Color(0xFFF7F7FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? SynqTheme.primary : SynqTheme.slate,
                ),
                const SizedBox(width: 14),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: selected ? SynqTheme.primary : SynqTheme.slate,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    final items = const [
      ('Dashboard', Icons.grid_view_outlined),
      ('Quizzes', Icons.quiz_outlined),
      ('Discussions', Icons.chat_bubble_outline),
      ('Study materials', Icons.folder_outlined),
      ('Collaboration', Icons.groups_outlined),
    ];
    return Container(
      height: 96,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: SynqTheme.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 360;
          return Row(
            children: [
              for (final item in items)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected == item.$1,
                    label: item.$1,
                    child: InkWell(
                      onTap: () =>
                          context.read<SynqState>().selectModule(item.$1),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            height: 30,
                            width: 48,
                            decoration: BoxDecoration(
                              color: selected == item.$1
                                  ? SynqTheme.lightIndigo
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              item.$2,
                              size: 22,
                              color: selected == item.$1
                                  ? SynqTheme.primary
                                  : SynqTheme.slate,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            switch (item.$1) {
                              'Study materials' => 'Library',
                              'Discussions' when compact => 'Discuss',
                              'Collaboration' when compact => 'Collab',
                              _ => item.$1,
                            },
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: selected == item.$1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: selected == item.$1
                                  ? SynqTheme.primary
                                  : SynqTheme.slate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
