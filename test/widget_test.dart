import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:synq/main.dart';
import 'package:synq/services/synq_api.dart';
import 'package:synq/screens/module_screens.dart';
import 'package:synq/state/synq_state.dart';
import 'package:synq/widgets/synq_shell.dart';

base class _TestPlatformFile extends PlatformFile {
  _TestPlatformFile(this.bytes);

  final Uint8List bytes;

  @override
  String get name => 'profile.png';

  @override
  Uri get uri => Uri.dataFromBytes(bytes, mimeType: 'image/png');

  @override
  Never get xFile => throw UnsupportedError('Not used by this test');

  @override
  int? lengthSync() => bytes.length;

  @override
  Future<int?> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

void main() {
  testWidgets('SYNQ dashboard renders', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SynqState()..signIn(),
        child: const SynqApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Keep your momentum, Sofia.'), findsOneWidget);
    expect(find.text('86%'), findsOneWidget);
  });

  testWidgets('demo mode opens every module and previews quizzes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = SynqState()..signIn();
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    for (final module in SynqShell.modules.keys) {
      state.selectModule(module);
      await tester.pumpAndSettle();
      expect(find.text(module), findsWidgets, reason: '$module should be open');
      expect(tester.takeException(), isNull, reason: '$module should render');
    }

    state.selectModule('Quizzes');
    await tester.pumpAndSettle();
    expect(find.text('Programming Fundamentals'), findsOneWidget);
    await tester.tap(find.text('Start quiz →').first);
    await tester.pumpAndSettle();
    expect(find.text('Begin quiz'), findsOneWidget);
  });

  testWidgets('demo programming quiz scores and reviews answers', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = SynqState()
      ..signIn()
      ..selectModule('Quizzes');
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start quiz →').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Begin quiz'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RadioListTile<int>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RadioListTile<int>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RadioListTile<int>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RadioListTile<int>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RadioListTile<int>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();

    expect(find.text('Score: 100%'), findsOneWidget);
    await tester.tap(find.text('Review answers'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Correct answer:'), findsNothing);
    expect(find.textContaining('A Boolean represents'), findsOneWidget);
  });

  testWidgets('demo discussions validate and save new questions locally', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = SynqState()
      ..signIn()
      ..selectModule('Discussions');
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post locally'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a title with at least 2 characters.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField).first, 'Study group');
    await tester.enterText(
      find.byType(TextFormField).last,
      'Can someone explain this topic?',
    );
    await tester.tap(find.text('Post locally'));
    await tester.pumpAndSettle();

    expect(state.discussions.first.title, 'Study group');
    expect(find.text('Question added locally (demo only).'), findsOneWidget);
  });

  testWidgets('discussion header fits compact desktop width', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SynqState()
          ..signIn()
          ..selectModule('Discussions'),
        child: const SynqApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Learn together.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo profile validates and saves locally', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = SynqState()
      ..signIn()
      ..selectModule('Account');
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sofia Reyes'), findsWidgets);
    expect(find.textContaining('saved on this device only'), findsOneWidget);
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Discarded Name');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(state.userName, 'Sofia Reyes');

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Avery Chen');
    await tester.enterText(find.byType(TextFormField).at(2), 'avery_chen');
    await tester.enterText(find.byType(TextFormField).at(3), 'Engineering');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(state.userName, 'Avery Chen');
    expect(state.userUsername, 'avery_chen');
    expect(state.userProgram, 'Engineering');
    expect(
      find.text('Profile saved on this device (demo only).'),
      findsOneWidget,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('synq_demo_full_name'), 'Avery Chen');
  });

  testWidgets('demo profile photo is retained on this device', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = SynqState()..signIn();
    const imageData =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/Jk0AAAAASUVORK5CYII=';

    await state.saveProfile(
      fullName: state.userName,
      username: '',
      program: '',
      avatarImageData: imageData,
    );

    expect(state.avatarImageData, imageData);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('synq_demo_avatar'), imageData);
  });

  testWidgets('profile can select and save a local photo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = SynqState()..signIn();
    final imageBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/Jk0AAAAASUVORK5CYII=',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => state,
        child: MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              avatarPicker: () async => [
                _TestPlatformFile(Uint8List.fromList(imageBytes)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final expectedImage = base64Encode(imageBytes);
    expect(state.avatarImageData, expectedImage);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('synq_demo_avatar'), expectedImage);
  });

  testWidgets('profile reports backend unavailability without hiding profile', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = SynqState()
      ..authenticated = true
      ..demoMode = false;
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => state,
        child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load your profile:'), findsOneWidget);
    expect(find.text('Student information'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logout asks for confirmation before returning to login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = SynqState()
      ..signIn()
      ..selectModule('Account');
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Log out'));
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(
      find.text('Are you sure you want to log out of SYNQ?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(state.authenticated, isTrue);

    await tester.ensureVisible(find.text('Log out'));
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Log out'),
      ),
    );
    await tester.pumpAndSettle();
    expect(state.authenticated, isFalse);
    expect(find.text('Continue in demo mode'), findsOneWidget);

    await tester.tap(find.text('Continue in demo mode'));
    await tester.pumpAndSettle();
    expect(state.authenticated, isTrue);
    expect(find.text('Keep your momentum, Sofia.'), findsOneWidget);
  });

  testWidgets('profile fits a narrow mobile layout', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = SynqState()
      ..signIn()
      ..selectModule('Account');
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Student information'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('collaboration search opens a profile and sends a request', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requests = <http.Request>[];
    final api = SynqApi(
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/students') {
          return http.Response(
            jsonEncode({
              'students': [
                {
                  'id': 'student-b',
                  'fullName': 'Avery Patel',
                  'course': 'Computer Science',
                  'university': 'North Campus',
                  'yearLevel': 'Year 2',
                  'subjects': ['Algorithms'],
                  'skills': ['Flutter'],
                  'interests': ['Accessibility'],
                  'connectionStatus': 'none',
                },
              ],
              'page': {'limit': 20, 'offset': 0, 'total': 1, 'hasMore': false},
            }),
            200,
          );
        }
        if (request.url.path == '/api/connections/requests' &&
            request.method == 'POST') {
          return http.Response(jsonEncode({'id': 'request-1'}), 201);
        }
        return http.Response('[]', 200);
      }),
    );
    final state = SynqState(api: api)
      ..authenticated = true
      ..studentId = 'student-a'
      ..selectedModule = 'Collaboration';

    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Discover students'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'algorithms');
    await tester.pumpAndSettle();
    expect(
      requests.any(
        (request) =>
            request.url.path == '/api/students' &&
            request.url.queryParameters['q'] == 'algorithms',
      ),
      isTrue,
    );

    await tester.tap(find.text('Avery Patel'));
    await tester.pumpAndSettle();
    expect(find.text('University: North Campus'), findsOneWidget);
    expect(find.text('Skills: Flutter'), findsOneWidget);
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(
      requests.any(
        (request) =>
            request.url.path == '/api/connections/requests' &&
            request.method == 'POST',
      ),
      isTrue,
    );
  });

  testWidgets('collaboration discovery shows errors on a narrow screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = SynqApi(
      client: MockClient((request) async {
        if (request.url.path == '/api/students') {
          return http.Response(jsonEncode({'error': 'Unavailable'}), 503);
        }
        return http.Response('[]', 200);
      }),
    );
    final state = SynqState(api: api)
      ..authenticated = true
      ..studentId = 'student-a'
      ..selectedModule = 'Collaboration';

    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not load students:'), findsOneWidget);
    expect(find.text('Discover students'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registration screen validates errors and persists a session', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final requests = <http.Request>[];
    final api = SynqApi(
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/auth/register') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if ((body['fullName'] as String).trim().isEmpty) {
            return http.Response(jsonEncode({'error': 'Validation failed'}), 400);
          }
          return http.Response(
            jsonEncode({
              'token': 'registration-session-token',
              'student': {
                'id': '123e4567-e89b-42d3-a456-426614174098',
                'fullName': body['fullName'],
                'email': body['email'],
                'username': body['username'],
                'program': body['program'],
                'avatarUrl': null,
              },
            }),
            201,
          );
        }
        return http.Response('[]', 200);
      }),
    );
    final state = SynqState(api: api);
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Validation failed'), findsOneWidget);
    expect(state.authenticated, isFalse);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Registration QA Student');
    await tester.enterText(fields.at(1), 'registration_qa');
    await tester.enterText(fields.at(2), 'registration-qa@example.test');
    await tester.enterText(fields.at(3), 'Registration-QA-Password-2026!');
    await tester.enterText(fields.at(4), 'Computer Science');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(state.authenticated, isTrue);
    expect(state.demoMode, isFalse);
    expect(state.userName, 'Registration QA Student');
    expect(find.text('Dashboard'), findsWidgets);
    expect(
      requests.where((request) => request.url.path == '/api/auth/register').length,
      2,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('synq_access_token'), 'registration-session-token');
  });

  testWidgets('login screen rejects invalid credentials and opens the account', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = SynqApi(
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['email'] != 'login-qa@example.test' ||
              body['password'] != 'Login-QA-Password-2026!') {
            return http.Response(
              jsonEncode({'error': 'Invalid email or password'}),
              401,
            );
          }
          return http.Response(
            jsonEncode({
              'token': 'login-session-token',
              'student': {
                'id': '123e4567-e89b-42d3-a456-426614174097',
                'fullName': 'Login QA Student',
                'email': body['email'],
                'username': null,
                'program': 'Software Engineering',
                'avatarUrl': null,
              },
            }),
            200,
          );
        }
        return http.Response('[]', 200);
      }),
    );
    final state = SynqState(api: api);
    await tester.pumpWidget(
      ChangeNotifierProvider(create: (_) => state, child: const SynqApp()),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'login-qa@example.test');
    await tester.enterText(fields.at(1), 'Incorrect-Password-000!');
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid email or password'), findsOneWidget);
    expect(state.authenticated, isFalse);

    await tester.enterText(fields.at(1), 'Login-QA-Password-2026!');
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    expect(state.authenticated, isTrue);
    expect(state.userName, 'Login QA Student');
    expect(find.text('Dashboard'), findsWidgets);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('synq_access_token'), 'login-session-token');
  });
}
