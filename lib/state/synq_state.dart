import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/demo_models.dart';
import '../models/quiz_content.dart';
import '../services/synq_api.dart';

class SynqState extends ChangeNotifier {
  SynqState({SynqApi? api}) : api = api ?? SynqApi() {
    restoreSession();
  }

  bool authenticated = false;
  bool demoMode = false;
  String selectedModule = 'Dashboard';
  String userName = 'Sofia Reyes';
  String userEmail = 'sofia.reyes@synq.demo';
  String userUsername = '';
  String userProgram = '';
  String userUniversity = '';
  String userYearLevel = '';
  List<String> userSubjects = [];
  List<String> userSkills = [];
  List<String> userInterests = [];
  String? avatarImageData;
  String? avatarUrl;
  String? studentId;
  String? pendingChallengeId;
  String? pendingChallengeQuizId;
  final SynqApi api;
  String? authError;
  bool liveDataLoading = false;
  String? liveDataError;

  final quizzes = demoQuizContent
      .map(
        (quiz) => QuizSummary(
          title: quiz.title,
          subject: quiz.subject,
          description: quiz.description,
          questions: quiz.questions.length,
          minutes: quiz.minutes,
          difficulty: quiz.difficulty,
          rating: 4.8,
        ),
      )
      .toList();

  final discussions = <DiscussionPost>[
    const DiscussionPost(
      title: 'How do you approach integration by parts?',
      subject: 'Mathematics',
      author: 'Marcus',
      answers: 8,
      age: '12 min ago',
    ),
    const DiscussionPost(
      title: 'When should I use a binary search tree?',
      subject: 'Computer Science',
      author: 'Alyssa',
      answers: 14,
      age: '1 hour ago',
    ),
  ];

  final materials = <StudyMaterial>[
    const StudyMaterial(
      title: 'Data Structures — Review Notes.pdf',
      subject: 'Computer Science',
      uploader: 'Miguel Santos',
      size: '2.4 MB',
    ),
    const StudyMaterial(
      title: 'Derivatives Formula Sheet.pdf',
      subject: 'Mathematics',
      uploader: 'Sofia Reyes',
      size: '1.1 MB',
    ),
  ];

  void signIn() {
    authenticated = true;
    demoMode = true;
    selectedModule = 'Dashboard';
    userName = 'Sofia Reyes';
    userEmail = 'sofia.reyes@synq.demo';
    userUsername = '';
    userProgram = '';
    userUniversity = '';
    userYearLevel = '';
    userSubjects = [];
    userSkills = [];
    userInterests = [];
    avatarImageData = null;
    avatarUrl = null;
    studentId = null;
    notifyListeners();
  }

  Future<void> restoreSession() async {
    try {
      final token = await api.savedToken();
      if (token == null) return;
      final student = await api.me();
      _applyProfile(student);
      authenticated = true;
      demoMode = false;
      await refreshLiveData();
    } on SynqApiException catch (error) {
      if (error.statusCode == 401) {
        await api.clearToken();
      } else {
        authError =
            'Could not verify your saved session. Check your connection and retry.';
      }
    } catch (_) {
      authError =
          'Could not restore the saved session. Please try signing in again.';
    }
    notifyListeners();
  }

  Future<void> signOut() async {
    if (!demoMode && authenticated) {
      try {
        await api.logout();
      } on SynqApiException catch (error) {
        authError = 'Server logout failed: ${error.message}';
      } catch (error) {
        authError = 'Server logout failed: $error';
      }
    }
    authenticated = false;
    demoMode = false;
    await api.clearToken();
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    authError = null;
    try {
      final data = await api.login(email: email, password: password);
      final student = data['student'] as Map<String, dynamic>;
      _applyProfile(student);
      authenticated = true;
      demoMode = false;
      await refreshLiveData();
      notifyListeners();
      return true;
    } on SynqApiException catch (error) {
      authError = error.message;
      notifyListeners();
      return false;
    } catch (_) {
      authError = 'Could not connect to the SYNQ backend';
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? program,
    String? username,
  }) async {
    authError = null;
    try {
      final data = await api.register(
        fullName: fullName,
        email: email,
        password: password,
        program: program,
        username: username,
      );
      final student = data['student'] as Map<String, dynamic>;
      _applyProfile(student);
      authenticated = true;
      demoMode = false;
      await refreshLiveData();
      notifyListeners();
      return true;
    } on SynqApiException catch (error) {
      authError = error.message;
      notifyListeners();
      return false;
    } catch (_) {
      authError = 'Could not connect to the SYNQ backend';
      notifyListeners();
      return false;
    }
  }

  Future<String?> forgotPassword(String email) async {
    try {
      final data = await api.forgotPassword(email);
      final resetToken = data['resetToken'] as String?;
      return resetToken ?? data['message'] as String?;
    } on SynqApiException catch (error) {
      authError = error.message;
      notifyListeners();
      return null;
    } catch (_) {
      authError = 'Could not connect to the SYNQ backend';
      notifyListeners();
      return null;
    }
  }

  Future<void> refreshLiveData() async {
    if (demoMode) return;
    quizzes.clear();
    discussions.clear();
    materials.clear();
    liveDataLoading = true;
    liveDataError = null;
    notifyListeners();
    try {
      final quizRows = await api.getQuizzes();
      quizzes
        ..clear()
        ..addAll(
          quizRows.map((row) {
            final data = row as Map<String, dynamic>;
            final count = data['question_count'];
            return QuizSummary(
              id: data['id'] as String?,
              ownerId: data['owner_id'] as String?,
              published: data['published'] == true || data['published'] == 1,
              title: data['title'] as String,
              subject: data['subject'] as String,
              description:
                  (data['description'] as String? ??
                  'Created by ${data['owner_name'] ?? 'a SYNQ student'}'),
              questions: count is int ? count : int.tryParse('$count') ?? 0,
              minutes: data['time_limit_minutes'] as int? ?? 0,
              difficulty: data['difficulty'] as String? ?? 'Beginner',
              rating: 0,
            );
          }),
        );

      final discussionRows = await api.getDiscussions();
      discussions
        ..clear()
        ..addAll(
          discussionRows.map((row) {
            final data = row as Map<String, dynamic>;
            final count = data['answer_count'];
            return DiscussionPost(
              id: data['id'] as String?,
              authorId: data['author_id'] as String?,
              title: data['title'] as String,
              subject: data['subject'] as String,
              author: data['author_name'] as String? ?? 'SYNQ student',
              answers: count is int ? count : int.tryParse('$count') ?? 0,
              age: 'Recently',
              body: data['body'] as String?,
            );
          }),
        );

      final materialRows = await api.getMaterials();
      materials
        ..clear()
        ..addAll(
          materialRows.map((row) {
            final data = row as Map<String, dynamic>;
            final sizeBytes = data['file_size'];
            final bytes = sizeBytes is int
                ? sizeBytes
                : int.tryParse('$sizeBytes') ?? 0;
            final size = bytes >= 1048576
                ? '${(bytes / 1048576).toStringAsFixed(1)} MB'
                : '${(bytes / 1024).toStringAsFixed(1)} KB';
            return StudyMaterial(
              id: data['id'] as String?,
              uploaderId: data['uploader_id'] as String?,
              title: data['title'] as String,
              description: data['description'] as String?,
              subject: data['subject'] as String,
              uploader: data['uploader_name'] as String? ?? 'SYNQ student',
              size: size,
              fileExtension: data['file_extension'] as String?,
            );
          }),
        );
      authError = null;
    } on SynqApiException catch (error) {
      liveDataError = error.message;
    } catch (error) {
      liveDataError = '$error';
    } finally {
      liveDataLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadProfile() async {
    _applyProfile(await api.me());
    notifyListeners();
  }

  Future<void> saveProfile({
    required String fullName,
    required String username,
    required String program,
    String university = '',
    String yearLevel = '',
    List<String> subjects = const [],
    List<String> skills = const [],
    List<String> interests = const [],
    String? avatarImageData,
    bool clearAvatar = false,
  }) async {
    if (demoMode) {
      userName = fullName;
      userUsername = username;
      userProgram = program;
      userUniversity = university;
      userYearLevel = yearLevel;
      userSubjects = [...subjects];
      userSkills = [...skills];
      userInterests = [...interests];
      if (avatarImageData != null || clearAvatar) {
        this.avatarImageData = clearAvatar ? null : avatarImageData;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('synq_demo_full_name', userName);
      await prefs.setString('synq_demo_username', userUsername);
      await prefs.setString('synq_demo_program', userProgram);
      await prefs.setString('synq_demo_university', userUniversity);
      await prefs.setString('synq_demo_year_level', userYearLevel);
      await prefs.setStringList('synq_demo_subjects', userSubjects);
      await prefs.setStringList('synq_demo_skills', userSkills);
      await prefs.setStringList('synq_demo_interests', userInterests);
      final imageData = this.avatarImageData;
      if (imageData == null) {
        await prefs.remove('synq_demo_avatar');
      } else {
        await prefs.setString('synq_demo_avatar', imageData);
      }
    } else {
      final profile = await api.updateProfile(
        fullName: fullName,
        username: username.isEmpty ? null : username,
        clearUsername: username.isEmpty,
        program: program.isEmpty ? null : program,
        clearProgram: program.isEmpty,
        university: university.isEmpty ? null : university,
        clearUniversity: university.isEmpty,
        yearLevel: yearLevel.isEmpty ? null : yearLevel,
        clearYearLevel: yearLevel.isEmpty,
        subjects: subjects,
        skills: skills,
        interests: interests,
        clearAvatar: false,
      );
      _applyProfile(profile);
      if (avatarImageData != null || clearAvatar) {
        if (clearAvatar) {
          await api.deleteAvatar();
          this.avatarImageData = null;
          avatarUrl = null;
        } else {
          final bytes = base64Decode(avatarImageData!);
          final uploaded = await api.uploadAvatar(
            fileName: 'profile.png',
            mimeType: 'image/png',
            bytes: bytes,
          );
          final uploadedUrl = uploaded['avatarUrl'] as String?;
          avatarUrl = uploadedUrl?.startsWith('/') == true
              ? '${api.serverBaseUrl}$uploadedUrl'
              : uploadedUrl;
          this.avatarImageData = null;
        }
      }
    }
    notifyListeners();
  }

  Future<void> loadDemoProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (!demoMode) return;
    userName = prefs.getString('synq_demo_full_name') ?? userName;
    userUsername = prefs.getString('synq_demo_username') ?? '';
    userProgram = prefs.getString('synq_demo_program') ?? '';
    userUniversity = prefs.getString('synq_demo_university') ?? '';
    userYearLevel = prefs.getString('synq_demo_year_level') ?? '';
    userSubjects = prefs.getStringList('synq_demo_subjects') ?? [];
    userSkills = prefs.getStringList('synq_demo_skills') ?? [];
    userInterests = prefs.getStringList('synq_demo_interests') ?? [];
    avatarImageData = prefs.getString('synq_demo_avatar');
    notifyListeners();
  }

  void _applyProfile(Map<String, dynamic> profile) {
    userName = profile['fullName'] as String? ?? userName;
    userEmail = profile['email'] as String? ?? userEmail;
    userUsername = profile['username'] as String? ?? '';
    userProgram = profile['program'] as String? ?? '';
    userUniversity = profile['university'] as String? ?? '';
    userYearLevel = profile['yearLevel'] as String? ?? '';
    userSubjects = _stringList(profile['subjects']);
    userSkills = _stringList(profile['skills']);
    userInterests = _stringList(profile['interests']);
    final serverAvatarUrl = profile['avatarUrl'] as String?;
    avatarUrl = serverAvatarUrl?.startsWith('/') == true
        ? '${api.serverBaseUrl}$serverAvatarUrl'
        : serverAvatarUrl;
    studentId = profile['id'] as String? ?? studentId;
  }

  void selectModule(String module) {
    selectedModule = module;
    notifyListeners();
  }

  void addDiscussion(DiscussionPost post) {
    discussions.insert(0, post);
    notifyListeners();
  }

  void addMaterial(StudyMaterial material) {
    materials.insert(0, material);
    notifyListeners();
  }
}

List<String> _stringList(dynamic value) => value is List
  ? value.whereType<String>().toList()
  : <String>[];
