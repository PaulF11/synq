import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/synq_state.dart';
import '../theme/synq_theme.dart';

class CollaborationScreen extends StatefulWidget {
  const CollaborationScreen({super.key});

  @override
  State<CollaborationScreen> createState() => _CollaborationScreenState();
}

class _CollaborationScreenState extends State<CollaborationScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _conversationId;
  String _conversationName = 'Conversation';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openConversation(String id, String name) {
    if (!mounted) return;
    setState(() {
      _conversationId = id;
      _conversationName = name;
    });
    _tabs.animateTo(2);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          alignment: Alignment.centerLeft,
          child: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(text: 'Discover'),
              Tab(text: 'Connections'),
              Tab(text: 'Messages'),
              Tab(text: 'Study Groups'),
              Tab(text: 'Challenges'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              DiscoverStudentsTab(onMessage: _openConversation),
              ConnectionsTab(onMessage: _openConversation),
              MessagesTab(
                conversationId: _conversationId,
                conversationName: _conversationName,
                onSelect: _openConversation,
                onBack: () {
                  if (mounted) setState(() => _conversationId = null);
                },
              ),
              const StudyGroupsTab(),
              const ChallengesTab(),
            ],
          ),
        ),
      ],
    );
  }
}

String _text(dynamic value, [String fallback = '']) =>
    value is String && value.trim().isNotEmpty ? value : fallback;

bool _truth(dynamic value) => value == true || value == 1;

List<String> _list(dynamic value) =>
    value is List ? value.whereType<String>().toList() : const [];

String _tags(dynamic value) => _list(value).join(', ');

String _elapsedLabel(dynamic value) {
  final milliseconds = value is int ? value : int.tryParse('$value');
  if (milliseconds == null) return '—';
  final seconds = milliseconds ~/ 1000;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

void _snack(BuildContext context, Object message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$message')));
}

class DiscoverStudentsTab extends StatefulWidget {
  const DiscoverStudentsTab({super.key, required this.onMessage});

  final void Function(String conversationId, String name) onMessage;

  @override
  State<DiscoverStudentsTab> createState() => _DiscoverStudentsTabState();
}

class _DiscoverStudentsTabState extends State<DiscoverStudentsTab> {
  final _query = TextEditingController();
  final _university = TextEditingController();
  final _course = TextEditingController();
  final _year = TextEditingController();
  final _subject = TextEditingController();
  final _skill = TextEditingController();
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _query.dispose();
    _university.dispose();
    _course.dispose();
    _year.dispose();
    _subject.dispose();
    _skill.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() {
    return context.read<SynqState>().api.discoverStudents(
      query: _query.text,
      university: _university.text,
      course: _course.text,
      yearLevel: _year.text,
      subject: _subject.text,
      skill: _skill.text,
    );
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  Future<void> _sendRequest(Map<String, dynamic> student) async {
    try {
      await context.read<SynqState>().api.sendConnectionRequest(_text(student['id']));
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Connection request sent.')),
        );
      }
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _openProfile(Map<String, dynamic> student) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_text(student['fullName'], 'Student profile')),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_text(student['university']).isNotEmpty)
                    Text('University: ${student['university']}'),
                  if (_text(student['course']).isNotEmpty)
                    Text('Course: ${student['course']}'),
                  if (_text(student['yearLevel']).isNotEmpty)
                    Text('Year level: ${student['yearLevel']}'),
                  if (_tags(student['subjects']).isNotEmpty)
                    Text('Subjects: ${_tags(student['subjects'])}'),
                  if (_tags(student['skills']).isNotEmpty)
                    Text('Skills: ${_tags(student['skills'])}'),
                  if (_tags(student['interests']).isNotEmpty)
                    Text('Interests: ${_tags(student['interests'])}'),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
            if (_text(student['connectionStatus']) == 'none')
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await _sendRequest(student);
                },
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Connect'),
              ),
            if (_text(student['connectionStatus']) == 'connected')
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  try {
                    final conversation = await context.read<SynqState>().api.createConversation(_text(student['id']));
                    if (!mounted) return;
                    widget.onMessage(_text(conversation['id']), _text(student['fullName'], 'Conversation'));
                  } catch (error) {
                    if (mounted) _snack(context, error);
                  }
                },
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Message'),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Discover students', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(controller: _query, onChanged: (_) => _reload(), decoration: const InputDecoration(labelText: 'Search name, course, or interest', prefixIcon: Icon(Icons.search))),
            const SizedBox(height: 12),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Academic filters'),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _FilterField(controller: _university, label: 'University', onChanged: _reload),
                    _FilterField(controller: _course, label: 'Course', onChanged: _reload),
                    _FilterField(controller: _year, label: 'Year level', onChanged: _reload),
                    _FilterField(controller: _subject, label: 'Subject', onChanged: _reload),
                    _FilterField(controller: _skill, label: 'Skill', onChanged: _reload),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _ErrorState(message: 'Could not load students: ${snapshot.error}', onRetry: _reload);
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final students = data['students'] is List
                    ? data['students'] as List<dynamic>
                    : const <dynamic>[];
                if (students.isEmpty) {
                  return const _EmptyState(title: 'No students found', message: 'Change or clear the filters and try again.');
                }
                return Column(
                  children: [
                    for (final row in students)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                          title: Text(_text((row as Map<String, dynamic>)['fullName'], 'Student'), style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text([
                            _text(row['course']),
                            _text(row['university']),
                            _text(row['yearLevel']),
                            _tags(row['skills']),
                          ].where((value) => value.isNotEmpty).join(' · ')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _openProfile(row),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterField extends StatelessWidget {
  const _FilterField({required this.controller, required this.label, required this.onChanged});
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        child: TextField(controller: controller, onChanged: (_) => onChanged(), decoration: InputDecoration(labelText: label)),
      );
}

class ConnectionsTab extends StatefulWidget {
  const ConnectionsTab({super.key, required this.onMessage});
  final void Function(String conversationId, String name) onMessage;

  @override
  State<ConnectionsTab> createState() => _ConnectionsTabState();
}

class _ConnectionsTabState extends State<ConnectionsTab> {
  late Future<List<dynamic>> _connections;
  late Future<Map<String, dynamic>> _requests;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final api = context.read<SynqState>().api;
    if (mounted) {
      setState(() {
        _connections = api.getConnections();
        _requests = api.getConnectionRequests();
      });
    }
  }

  Future<void> _respond(String id, String status) async {
    try {
      await context.read<SynqState>().api.respondFriendRequest(id, status);
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _cancel(String id) async {
    try {
      await context.read<SynqState>().api.cancelConnectionRequest(id);
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _remove(Map<String, dynamic> student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove connection?'),
        content: Text('Remove ${_text(student['full_name'], 'this student')}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Remove')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await context.read<SynqState>().api.removeConnection(_text(student['id']));
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _message(Map<String, dynamic> student) async {
    try {
      final conversation = await context.read<SynqState>().api.createConversation(_text(student['id']));
      if (!mounted) return;
      widget.onMessage(_text(conversation['id']), _text(student['full_name'], 'Conversation'));
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Connections', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700))),
                IconButton(onPressed: _reload, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
              ],
            ),
            FutureBuilder<Map<String, dynamic>>(
              future: _requests,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
                if (snapshot.hasError) return _ErrorState(message: 'Could not load requests: ${snapshot.error}', onRetry: _reload);
                final incoming = snapshot.data?['incoming'] is List ? snapshot.data!['incoming'] as List<dynamic> : const <dynamic>[];
                final outgoing = snapshot.data?['outgoing'] is List ? snapshot.data!['outgoing'] as List<dynamic> : const <dynamic>[];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Section(title: 'Incoming requests'),
                    if (incoming.isEmpty) const _EmptyState(title: 'No incoming requests', message: 'Requests from students appear here.'),
                    for (final row in incoming)
                      Card(
                        child: ListTile(
                          title: Text(_text((row as Map<String, dynamic>)['full_name'], 'Student')),
                          trailing: Wrap(children: [
                            IconButton(tooltip: 'Accept', onPressed: () => _respond(_text(row['id']), 'accepted'), icon: const Icon(Icons.check_circle_outline)),
                            IconButton(tooltip: 'Decline', onPressed: () => _respond(_text(row['id']), 'declined'), icon: const Icon(Icons.close)),
                          ]),
                        ),
                      ),
                    const _Section(title: 'Outgoing requests'),
                    if (outgoing.isEmpty) const _EmptyState(title: 'No outgoing requests', message: 'Requests you send appear here.'),
                    for (final row in outgoing)
                      Card(child: ListTile(title: Text(_text((row as Map<String, dynamic>)['full_name'], 'Student')), trailing: TextButton(onPressed: () => _cancel(_text(row['id'])), child: const Text('Cancel')))),
                    const _Section(title: 'Connected students'),
                    FutureBuilder<List<dynamic>>(
                      future: _connections,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
                        if (snapshot.hasError) return Text('Could not load connections: ${snapshot.error}');
                        final connections = snapshot.data ?? const <dynamic>[];
                        if (connections.isEmpty) return const _EmptyState(title: 'No connections yet', message: 'Discover students and send a request.');
                        return Column(children: [
                          for (final row in connections)
                            Card(child: ListTile(
                              title: Text(_text((row as Map<String, dynamic>)['full_name'], 'Student')),
                              trailing: Wrap(children: [
                                IconButton(tooltip: 'Message', onPressed: () => _message(row), icon: const Icon(Icons.chat_bubble_outline)),
                                IconButton(tooltip: 'Remove', onPressed: () => _remove(row), icon: const Icon(Icons.person_remove_outlined)),
                              ]),
                            )),
                        ]);
                      },
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class MessagesTab extends StatefulWidget {
  const MessagesTab({super.key, required this.conversationId, required this.conversationName, required this.onSelect, required this.onBack});
  final String? conversationId;
  final String conversationName;
  final void Function(String id, String name) onSelect;
  final VoidCallback onBack;

  @override
  State<MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends State<MessagesTab> {
  late Future<List<dynamic>> _conversations;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MessagesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversationId != widget.conversationId) _load();
  }

  void _load() {
    if (mounted) setState(() => _conversations = context.read<SynqState>().api.getConversations());
  }

  @override
  Widget build(BuildContext context) {
    if (widget.conversationId != null) {
      return ConversationView(key: ValueKey(widget.conversationId), conversationId: widget.conversationId!, name: widget.conversationName, onBack: widget.onBack);
    }
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [const Expanded(child: Text('Messages', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700))), IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
            FutureBuilder<List<dynamic>>(
              future: _conversations,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError) return _ErrorState(message: 'Could not load conversations: ${snapshot.error}', onRetry: _load);
                final rows = snapshot.data ?? const <dynamic>[];
                if (rows.isEmpty) return const _EmptyState(title: 'No conversations yet', message: 'Message a connected student.');
                return Column(children: [
                  for (final row in rows)
                    ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                      title: Text(_text((row as Map<String, dynamic>)['full_name'], 'Student')),
                      subtitle: Text(_text(row['last_message'], 'Start a conversation')),
                      onTap: () => widget.onSelect(_text(row['id']), _text(row['full_name'], 'Conversation')),
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class ConversationView extends StatefulWidget {
  const ConversationView({super.key, required this.conversationId, required this.name, required this.onBack});
  final String conversationId;
  final String name;
  final VoidCallback onBack;

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView> {
  final _message = TextEditingController();
  late Future<List<dynamic>> _messages;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() => _messages = context.read<SynqState>().api.getMessages(widget.conversationId));
  }

  Future<void> _send() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<SynqState>().api.sendMessage(widget.conversationId, body);
      _message.clear();
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ownId = context.read<SynqState>().studentId;
    return Padding(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 12 : 24),
      child: Column(
        children: [
          Row(children: [IconButton(onPressed: widget.onBack, tooltip: 'Back', icon: const Icon(Icons.arrow_back)), Expanded(child: Text(widget.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))), IconButton(onPressed: _reload, tooltip: 'Refresh', icon: const Icon(Icons.refresh))]),
          const Divider(),
          Expanded(child: FutureBuilder<List<dynamic>>(
            future: _messages,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return _ErrorState(message: 'Could not load messages: ${snapshot.error}', onRetry: _reload);
              final messages = snapshot.data ?? const <dynamic>[];
              if (messages.isEmpty) return const _EmptyState(title: 'No messages yet', message: 'Send the first message.');
              return ListView.builder(
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final row = messages[index] as Map<String, dynamic>;
                  final own = row['sender_id'] == ownId;
                  return Align(alignment: own ? Alignment.centerRight : Alignment.centerLeft, child: Container(
                    constraints: const BoxConstraints(maxWidth: 600),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: own ? SynqTheme.lightIndigo : Colors.white, border: Border.all(color: SynqTheme.border), borderRadius: BorderRadius.circular(8)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_text(row['body'])), const SizedBox(height: 4), Text(_text(row['created_at']), style: const TextStyle(fontSize: 11, color: SynqTheme.slate))]),
                  ));
                },
              );
            },
          ),),
          Row(children: [Expanded(child: TextField(controller: _message, maxLines: 3, onSubmitted: (_) => _send(), decoration: const InputDecoration(labelText: 'Message'))), const SizedBox(width: 8), IconButton.filled(onPressed: _sending ? null : _send, tooltip: 'Send', icon: const Icon(Icons.send))]),
        ],
      ),
    );
  }
}

class StudyGroupsTab extends StatefulWidget {
  const StudyGroupsTab({super.key});

  @override
  State<StudyGroupsTab> createState() => _StudyGroupsTabState();
}

class _StudyGroupsTabState extends State<StudyGroupsTab> {
  final _query = TextEditingController();
  late Future<List<dynamic>> _groups;
  late Future<List<dynamic>> _invitations;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    final api = context.read<SynqState>().api;
    setState(() {
      _groups = api.getStudyGroups(query: _query.text);
      _invitations = api.getStudyGroupInvitations();
    });
  }

  Future<void> _respondInvitation(String id, String status) async {
    try {
      await context.read<SynqState>().api.respondStudyGroupInvitation(id, status);
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _create() async {
    final name = TextEditingController();
    final subject = TextEditingController();
    final description = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create study group'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Name'), validator: (value) => (value?.trim().length ?? 0) < 3 ? 'Enter at least 3 characters.' : null),
            TextFormField(controller: subject, decoration: const InputDecoration(labelText: 'Subject'), validator: (value) => (value?.trim().length ?? 0) < 2 ? 'Enter a subject.' : null),
            TextFormField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('Create'))],
      ),
    );
    if (!mounted || confirmed != true) {
      name.dispose(); subject.dispose(); description.dispose();
      return;
    }
    try {
      await context.read<SynqState>().api.createStudyGroup({'name': name.text.trim(), 'subject': subject.text.trim(), 'description': description.text.trim()});
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    } finally {
      name.dispose(); subject.dispose(); description.dispose();
    }
  }

  Future<void> _join(Map<String, dynamic> group) async {
    try {
      await context.read<SynqState>().api.joinStudyGroup(_text(group['id']));
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _leave(Map<String, dynamic> group) async {
    try {
      await context.read<SynqState>().api.leaveStudyGroup(_text(group['id']));
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _open(Map<String, dynamic> group) async {
    await showDialog<void>(context: context, builder: (dialogContext) => StudyGroupDialog(group: group));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [const Expanded(child: Text('Study groups', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700))), FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Create'))]),
            const SizedBox(height: 12),
            FutureBuilder<List<dynamic>>(
              future: _invitations,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return _ErrorState(message: 'Could not load group invitations: ${snapshot.error}', onRetry: _reload);
                }
                final invitations = snapshot.data ?? const <dynamic>[];
                if (invitations.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Section(title: 'Group invitations'),
                    for (final item in invitations)
                      Builder(builder: (context) {
                        final invitation = item as Map<String, dynamic>;
                        return Card(
                          child: ListTile(
                            title: Text(_text(invitation['group_name'], 'Study group')),
                            subtitle: Text('${_text(invitation['subject'])} · invited by ${_text(invitation['inviter_name'], 'Student')}'),
                            trailing: Wrap(children: [
                              IconButton(tooltip: 'Accept invitation', onPressed: () => _respondInvitation(_text(invitation['id']), 'accepted'), icon: const Icon(Icons.check_circle_outline)),
                              IconButton(tooltip: 'Decline invitation', onPressed: () => _respondInvitation(_text(invitation['id']), 'declined'), icon: const Icon(Icons.close)),
                            ]),
                          ),
                        );
                      }),
                    const SizedBox(height: 12),
                  ],
                );
              },
            ),
            TextField(controller: _query, onChanged: (_) => _reload(), decoration: const InputDecoration(labelText: 'Search study groups', prefixIcon: Icon(Icons.search))),
            const SizedBox(height: 12),
            FutureBuilder<List<dynamic>>(
              future: _groups,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError) return _ErrorState(message: 'Could not load groups: ${snapshot.error}', onRetry: _reload);
                final groups = snapshot.data ?? const <dynamic>[];
                if (groups.isEmpty) return const _EmptyState(title: 'No study groups found', message: 'Create a group or join an existing one.');
                return Column(children: [
                  for (final row in groups)
                    Card(child: ListTile(
                      title: Text(_text((row as Map<String, dynamic>)['name'], 'Study group'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${_text(row['subject'])} · ${row['member_count'] ?? 0} members'),
                      onTap: () => _open(row),
                      trailing: _truth(row['is_member'])
                          ? TextButton(onPressed: () => _leave(row), child: const Text('Leave'))
                          : FilledButton.tonal(onPressed: () => _join(row), child: const Text('Join')),
                    )),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class StudyGroupDialog extends StatefulWidget {
  const StudyGroupDialog({super.key, required this.group});
  final Map<String, dynamic> group;

  @override
  State<StudyGroupDialog> createState() => _StudyGroupDialogState();
}

class _StudyGroupDialogState extends State<StudyGroupDialog> {
  final _message = TextEditingController();
  late Future<List<dynamic>> _messages;
  late Future<List<dynamic>> _members;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _messages = context.read<SynqState>().api.getStudyGroupMessages(_text(widget.group['id']));
      _members = context.read<SynqState>().api.getStudyGroupMembers(_text(widget.group['id']));
    });
  }

  Future<void> _send() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<SynqState>().api.sendStudyGroupMessage(_text(widget.group['id']), body);
      _message.clear();
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _invite() async {
    try {
      final connections = await context.read<SynqState>().api.getConnections();
      if (!mounted) return;
      if (connections.isEmpty) {
        _snack(context, 'Connect with a student before inviting them.');
        return;
      }
      String? selectedId;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: const Text('Invite a connection'),
            content: DropdownButtonFormField<String>(
              initialValue: selectedId,
              items: [
                for (final item in connections)
                  DropdownMenuItem(
                    value: _text((item as Map<String, dynamic>)['id']),
                    child: Text(_text(item['full_name'], 'Student')),
                  ),
              ],
              onChanged: (value) => update(() => selectedId = value),
              decoration: const InputDecoration(labelText: 'Student'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
              FilledButton(onPressed: selectedId == null ? null : () => Navigator.pop(dialogContext, true), child: const Text('Invite')),
            ],
          ),
        ),
      );
      if (!mounted || confirmed != true || selectedId == null) return;
      await context.read<SynqState>().api.inviteToStudyGroup(
        _text(widget.group['id']),
        selectedId!,
      );
      if (mounted) _snack(context, 'Invitation sent.');
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_text(widget.group['name'], 'Study group')),
      content: SizedBox(
        width: 620,
        height: MediaQuery.sizeOf(context).height * 0.62,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_text(widget.group['subject'])} · ${_text(widget.group['description'])}'),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(child: Text('Members', style: TextStyle(fontWeight: FontWeight.w700))),
              if (_truth(widget.group['is_member']))
                TextButton.icon(onPressed: _invite, icon: const Icon(Icons.person_add_alt_1), label: const Text('Invite')),
            ],
          ),
          SizedBox(height: 90, child: FutureBuilder<List<dynamic>>(future: _members, builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Text('Could not load members: ${snapshot.error}');
            final members = snapshot.data ?? const <dynamic>[];
            return ListView(children: [for (final row in members) ListTile(dense: true, title: Text(_text((row as Map<String, dynamic>)['full_name'], 'Student')), subtitle: Text(_text(row['member_role'])))],);
          })),
          const Divider(),
          const Text('Messages', style: TextStyle(fontWeight: FontWeight.w700)),
          Expanded(child: FutureBuilder<List<dynamic>>(future: _messages, builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Text('Could not load messages: ${snapshot.error}');
            final messages = snapshot.data ?? const <dynamic>[];
            if (messages.isEmpty) return const Center(child: Text('No group messages yet.'));
            return ListView(children: [for (final row in messages) ListTile(dense: true, title: Text(_text((row as Map<String, dynamic>)['body'])), subtitle: Text(_text(row['sender_name'])))]);
          })),
          Row(children: [Expanded(child: TextField(controller: _message, maxLines: 3, decoration: const InputDecoration(labelText: 'Share study information'))), IconButton.filled(onPressed: _sending ? null : _send, tooltip: 'Send', icon: const Icon(Icons.send))]),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}

class ChallengesTab extends StatefulWidget {
  const ChallengesTab({super.key});

  @override
  State<ChallengesTab> createState() => _ChallengesTabState();
}

class _ChallengesTabState extends State<ChallengesTab> {
  late Future<List<dynamic>> _challenges;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    if (mounted) setState(() => _challenges = context.read<SynqState>().api.getChallenges());
  }

  Future<void> _create() async {
    try {
      final api = context.read<SynqState>().api;
      final values = await Future.wait([api.getConnections(), api.getQuizzes()]);
      if (!mounted) return;
      final connections = values[0];
      final quizzes = values[1].where((row) => _truth((row as Map<String, dynamic>)['published'])).toList();
      if (connections.isEmpty || quizzes.isEmpty) {
        _snack(context, connections.isEmpty ? 'Connect with a student before challenging them.' : 'No published quizzes are available.');
        return;
      }
      String? studentId;
      String? quizId;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(builder: (context, update) => AlertDialog(
          title: const Text('Challenge a connection'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(initialValue: studentId, items: [for (final row in connections) DropdownMenuItem(value: _text((row as Map<String, dynamic>)['id']), child: Text(_text(row['full_name'], 'Student')))], onChanged: (value) => update(() => studentId = value), decoration: const InputDecoration(labelText: 'Connection')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(initialValue: quizId, items: [for (final row in quizzes) DropdownMenuItem(value: _text((row as Map<String, dynamic>)['id']), child: Text(_text(row['title'], 'Quiz')))], onChanged: (value) => update(() => quizId = value), decoration: const InputDecoration(labelText: 'Published quiz')),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: studentId == null || quizId == null ? null : () => Navigator.pop(dialogContext, true), child: const Text('Send challenge'))],
        ),),
      );
      if (!mounted || confirmed != true || studentId == null || quizId == null) return;
      await api.createChallenge(studentId: studentId!, quizId: quizId!);
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  Future<void> _respond(String id, String status) async {
    try {
      await context.read<SynqState>().api.respondChallenge(id, status);
      _reload();
    } catch (error) {
      if (mounted) _snack(context, error);
    }
  }

  void _startChallenge(Map<String, dynamic> item) {
    final state = context.read<SynqState>();
    state.pendingChallengeId = _text(item['id']);
    state.pendingChallengeQuizId = _text(item['quiz_id']);
    state.selectModule('Quizzes');
  }

  @override
  Widget build(BuildContext context) {
    final ownId = context.read<SynqState>().studentId ?? '';
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [const Expanded(child: Text('Quiz challenges', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700))), FilledButton.icon(onPressed: _create, icon: const Icon(Icons.sports_esports_outlined), label: const Text('Challenge'))]),
            const SizedBox(height: 8),
            const Text('Winner: higher score. Equal scores: faster completion; exact ties are draws.', style: TextStyle(color: SynqTheme.slate)),
            const SizedBox(height: 12),
            FutureBuilder<List<dynamic>>(
              future: _challenges,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError) return _ErrorState(message: 'Could not load challenges: ${snapshot.error}', onRetry: _reload);
                final rows = snapshot.data ?? const <dynamic>[];
                if (rows.isEmpty) return const _EmptyState(title: 'No quiz challenges', message: 'Challenge a connected student to a published quiz.');
                return Column(children: [
                  for (final row in rows)
                    Builder(builder: (context) {
                      final item = row as Map<String, dynamic>;
                      final inviter = item['inviter_id'] == ownId;
                      final opponent = _text(inviter ? item['invitee_name'] : item['inviter_name'], 'Student');
                      final status = _text(item['status']);
                      String result = status;
                      if (status == 'completed') {
                        if (_truth(item['is_tie'])) {
                          result = 'Tie';
                        } else if (_text(item['winner_id']) == ownId) {
                          result = 'You won';
                        } else {
                          result = '$opponent won';
                        }
                      }
                      final scoreLine = status == 'completed'
                          ? 'Scores ${item['inviter_score'] ?? '—'}–${item['invitee_score'] ?? '—'} · ${_elapsedLabel(item['inviter_elapsed_ms'])} / ${_elapsedLabel(item['invitee_elapsed_ms'])}'
                          : '';
                      return Card(child: ListTile(
                        title: Text(_text(item['quiz_title'], 'Quiz'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(['vs $opponent · ${_text(item['subject'])} · $result', scoreLine].where((value) => value.isNotEmpty).join('\n')),
                        trailing: status == 'pending' && !inviter
                            ? Wrap(children: [IconButton(onPressed: () => _respond(_text(item['id']), 'accepted'), tooltip: 'Accept', icon: const Icon(Icons.check)), IconButton(onPressed: () => _respond(_text(item['id']), 'declined'), tooltip: 'Decline', icon: const Icon(Icons.close))])
                            : status == 'accepted'
                                ? FilledButton(onPressed: () => _startChallenge(item), child: const Text('Start quiz'))
                                : null,
                      ));
                    }),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)));
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 30), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 6), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: SynqTheme.slate))])));
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(20), child: Column(children: [Text(message), const SizedBox(height: 10), OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Retry'))]));
}
