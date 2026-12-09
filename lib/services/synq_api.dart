import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class SynqApiException implements Exception {
  SynqApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class SynqApi {
  SynqApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _configuredBaseUrl = String.fromEnvironment(
    'SYNQ_API_URL',
    defaultValue: String.fromEnvironment('API_BASE_URL', defaultValue: ''),
  );

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      final uri = Uri.tryParse(_configuredBaseUrl);
      if (uri == null || !uri.hasAuthority) {
        throw StateError('SYNQ_API_URL must be an absolute backend URL.');
      }
      final host = uri.host.toLowerCase();
      if (kReleaseMode &&
          (uri.scheme != 'https' ||
              host == 'localhost' ||
              host == '127.0.0.1' ||
              host == '::1' ||
              host == '10.0.2.2')) {
        throw StateError(
          'SYNQ_API_URL must be a public HTTPS backend URL in release builds.',
        );
      }
      return _configuredBaseUrl;
    }
    if (kReleaseMode) {
      throw StateError(
        'Set SYNQ_API_URL to the public backend URL before building a release.',
      );
    }
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host == 'localhost' || host == '127.0.0.1') {
        return 'http://localhost:3000';
      }
      throw StateError(
        'Set SYNQ_API_URL when running the web app outside localhost.',
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  String get serverBaseUrl => SynqApi.baseUrl;

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    String? program,
    String? username,
  }) => _post('/api/auth/register', {
    'fullName': fullName,
    'email': email,
    'password': password,
    'program': program,
    'username': username,
  });

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) => _post('/api/auth/login', {'email': email, 'password': password});

  Future<Map<String, dynamic>> forgotPassword(String email) =>
      _post('/api/auth/forgot-password', {'email': email});

  Future<Map<String, dynamic>> resetPassword({
    required String token,
    required String password,
  }) =>
      _post('/api/auth/reset-password', {'token': token, 'password': password});

  Future<List<dynamic>> getQuizzes() => _getList('/api/quizzes');
  Future<Map<String, dynamic>> getQuiz(String quizId) =>
      _getMap('/api/quizzes/$quizId');
  Future<Map<String, dynamic>> createQuiz(Map<String, dynamic> body) =>
      _postJson('/api/quizzes', body);
  Future<Map<String, dynamic>> updateQuiz(
    String id,
    Map<String, dynamic> body,
  ) => _putMap('/api/quizzes/$id', body);
  Future<Map<String, dynamic>> submitQuizAttempt(
    String quizId,
    Map<String, dynamic> body,
  ) => _postJson('/api/quizzes/$quizId/attempts', body);
  Future<List<dynamic>> getQuizAttempts() =>
      _getList('/api/quizzes/attempts/history');
  Future<Map<String, dynamic>> getQuizAttempt(String attemptId) =>
      _getMap('/api/quizzes/attempts/$attemptId');

  Future<List<dynamic>> getDiscussions({String subject = ''}) => _getList(
    '/api/discussions${subject.isEmpty ? '' : '?subject=${Uri.encodeQueryComponent(subject)}'}',
  );
  Future<Map<String, dynamic>> createDiscussion(Map<String, dynamic> body) =>
      _postJson('/api/discussions', body);
  Future<List<dynamic>> getDiscussionAnswers(String discussionId) =>
      _getList('/api/discussions/$discussionId/answers');
  Future<Map<String, dynamic>> createAnswer(String discussionId, String body) =>
      _postJson('/api/discussions/$discussionId/answers', {'body': body});
  Future<Map<String, dynamic>> updateDiscussion(
    String id,
    Map<String, dynamic> body,
  ) => _putMap('/api/discussions/$id', body);
  Future<void> deleteDiscussion(String id) => _delete('/api/discussions/$id');
  Future<Map<String, dynamic>> updateAnswer(String id, String body) =>
      _putMap('/api/discussions/answers/$id', {'body': body});
  Future<void> deleteAnswer(String id) =>
      _delete('/api/discussions/answers/$id');
  Future<void> voteAnswer(String id) =>
      _postJson('/api/discussions/answers/$id/vote', {});
  Future<void> removeAnswerVote(String id) =>
      _delete('/api/discussions/answers/$id/vote');
  Future<void> acceptAnswer(String id) =>
      _postJson('/api/discussions/answers/$id/accept', {});

  Future<List<dynamic>> getMaterials({String subject = ''}) => _getList(
    '/api/study-materials${subject.isEmpty ? '' : '?subject=${Uri.encodeQueryComponent(subject)}'}',
  );
  Future<Uint8List> downloadMaterial(String id) async {
    final response = await _send(
      await _authenticatedRequest('/api/study-materials/$id/download', 'GET'),
    );
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> uploadMaterial({
    required String title,
    required String description,
    required String subject,
    required String fileName,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('synq_access_token');
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/study-materials'),
    );
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields['title'] = title;
    request.fields['description'] = description;
    request.fields['subject'] = subject;
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: http.MediaType.parse(mimeType),
      ),
    );
    final response = await _send(request);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> shareMaterial({
    required String materialId,
    required String visibility,
    required List<String> studentIds,
    required List<String> groupIds,
  }) => _putMap('/api/study-materials/$materialId/share', {
    'visibility': visibility,
    'studentIds': studentIds,
    'groupIds': groupIds,
  });

  Future<void> deleteMaterial(String id) => _delete('/api/study-materials/$id');

  Future<Map<String, dynamic>> discoverStudents({
    String query = '',
    String university = '',
    String course = '',
    String yearLevel = '',
    String subject = '',
    String skill = '',
    String interest = '',
    int limit = 20,
    int offset = 0,
  }) {
    final queryString = Uri(queryParameters: {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (university.trim().isNotEmpty) 'university': university.trim(),
      if (course.trim().isNotEmpty) 'course': course.trim(),
      if (yearLevel.trim().isNotEmpty) 'yearLevel': yearLevel.trim(),
      if (subject.trim().isNotEmpty) 'subject': subject.trim(),
      if (skill.trim().isNotEmpty) 'skill': skill.trim(),
      if (interest.trim().isNotEmpty) 'interest': interest.trim(),
      'limit': '$limit',
      'offset': '$offset',
    }).query;
    return _getMap('/api/students?$queryString');
  }

  Future<Map<String, dynamic>> getStudentProfile(String studentId) =>
      _get('/api/students/$studentId');

  Future<Map<String, dynamic>> getFriends() async {
    final friends = await getConnections();
    final requests = await getConnectionRequests();
    return {'friends': friends, 'requests': requests};
  }

  Future<List<dynamic>> getConnections() => _getList('/api/connections');
  Future<Map<String, dynamic>> getConnectionRequests() =>
      _getMap('/api/connections/requests');
  Future<Map<String, dynamic>> sendConnectionRequest(String studentId) =>
      _postJson('/api/connections/requests', {'studentId': studentId});
  Future<Map<String, dynamic>> respondFriendRequest(
    String requestId,
    String status,
  ) =>
      _postJson('/api/connections/requests/$requestId/respond', {'status': status});
  Future<void> cancelConnectionRequest(String requestId) =>
      _delete('/api/connections/requests/$requestId');
  Future<void> removeConnection(String studentId) =>
      _delete('/api/connections/$studentId');
  Future<void> removeFriend(String studentId) => removeConnection(studentId);

  Future<List<dynamic>> getConversations() => _getList('/api/messages');
  Future<Map<String, dynamic>> createConversation(String studentId) =>
      _postJson('/api/messages', {'studentId': studentId});
  Future<List<dynamic>> getMessages(String conversationId, {int limit = 50}) =>
      _getList('/api/messages/$conversationId/messages?limit=$limit');
  Future<Map<String, dynamic>> sendMessage(
    String conversationId,
    String body,
  ) => _postJson('/api/messages/$conversationId/messages', {'body': body});

  Future<List<dynamic>> getStudyGroups({
    String query = '',
    String subject = '',
    int limit = 30,
    int offset = 0,
  }) {
    final queryString = Uri(queryParameters: {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (subject.trim().isNotEmpty) 'subject': subject.trim(),
      'limit': '$limit',
      'offset': '$offset',
    }).query;
    return _getList('/api/study-groups?$queryString');
  }

  Future<Map<String, dynamic>> createStudyGroup(Map<String, dynamic> body) =>
      _postJson('/api/study-groups', body);
  Future<Map<String, dynamic>> getStudyGroup(String groupId) =>
      _get('/api/study-groups/$groupId');
  Future<List<dynamic>> getStudyGroupMembers(String groupId) =>
      _getList('/api/study-groups/$groupId/members');
  Future<Map<String, dynamic>> joinStudyGroup(String groupId) =>
      _postJson('/api/study-groups/$groupId/join', {});
  Future<void> leaveStudyGroup(String groupId) =>
      _delete('/api/study-groups/$groupId/membership');
  Future<void> deleteStudyGroup(String groupId) =>
      _delete('/api/study-groups/$groupId');
  Future<List<dynamic>> getStudyGroupMessages(String groupId) =>
      _getList('/api/study-groups/$groupId/messages');
  Future<Map<String, dynamic>> sendStudyGroupMessage(
    String groupId,
    String body,
  ) => _postJson('/api/study-groups/$groupId/messages', {'body': body});
  Future<Map<String, dynamic>> inviteToStudyGroup(
    String groupId,
    String studentId,
  ) => _postJson('/api/study-groups/$groupId/invitations', {'studentId': studentId});
  Future<List<dynamic>> getStudyGroupInvitations() =>
      _getList('/api/study-groups/invitations');
  Future<Map<String, dynamic>> respondStudyGroupInvitation(
    String invitationId,
    String status,
  ) => _postJson('/api/study-groups/invitations/$invitationId/respond', {'status': status});

  Future<List<dynamic>> getChallenges() => _getList('/api/challenges');
  Future<Map<String, dynamic>> createChallenge({
    required String studentId,
    required String quizId,
  }) => _postJson('/api/challenges', {
    'studentId': studentId,
    'quizId': quizId,
  });
  Future<Map<String, dynamic>> respondChallenge(
    String challengeId,
    String status,
  ) => _postJson('/api/challenges/$challengeId/respond', {'status': status});
  Future<Map<String, dynamic>> submitChallenge({
    required String challengeId,
    required String attemptKey,
    required int elapsedMs,
    required List<Map<String, dynamic>> answers,
  }) => _postJson('/api/challenges/$challengeId/submit', {
    'attemptKey': attemptKey,
    'elapsedMs': elapsedMs,
    'answers': answers,
  });
  Future<Map<String, dynamic>> getChallenge(String challengeId) =>
      _get('/api/challenges/$challengeId');

  Future<Map<String, dynamic>> getProgress() => _getMap('/api/progress/me');
  Future<List<dynamic>> getLeaderboard() => _getList('/api/leaderboard');
  Future<List<dynamic>> getNotifications() => _getList('/api/notifications');
  Future<Map<String, dynamic>> markNotificationRead(String id) =>
      _postJson('/api/notifications/$id/read', {});

  Future<Map<String, dynamic>> me() => _get('/api/profile/me');

  Future<Map<String, dynamic>> updateProfile({
    String? fullName,
    String? username,
    String? program,
    String? university,
    String? yearLevel,
    List<String>? subjects,
    List<String>? skills,
    List<String>? interests,
    String? avatarUrl,
    bool clearUsername = false,
    bool clearProgram = false,
    bool clearUniversity = false,
    bool clearYearLevel = false,
    bool clearSubjects = false,
    bool clearSkills = false,
    bool clearInterests = false,
    bool clearAvatar = false,
  }) {
    final body = <String, dynamic>{};
    if (fullName != null) body['fullName'] = fullName;
    if (username != null || clearUsername) body['username'] = username;
    if (program != null || clearProgram) body['program'] = program;
    if (university != null || clearUniversity) body['university'] = university;
    if (yearLevel != null || clearYearLevel) body['yearLevel'] = yearLevel;
    if (subjects != null || clearSubjects) body['subjects'] = subjects;
    if (skills != null || clearSkills) body['skills'] = skills;
    if (interests != null || clearInterests) body['interests'] = interests;
    if (avatarUrl != null || clearAvatar) body['avatarUrl'] = avatarUrl;
    return _putMap('/api/profile/me', body);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _postJson('/api/profile/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }

  Future<Map<String, dynamic>> uploadAvatar({
    required String fileName,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('synq_access_token');
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/profile/avatar'),
    );
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: http.MediaType.parse(mimeType),
      ),
    );
    final response = await _send(request);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> deleteAvatar() async {
    final request = await _authenticatedRequest(
      '/api/profile/avatar',
      'DELETE',
    );
    await _send(request);
  }

  Future<void> logout() async {
    final request = await _authenticatedRequest('/api/profile/logout', 'POST');
    request.body = '{}';
    request.headers['Content-Type'] = 'application/json';
    await _send(request);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _send(_postRequest(path, body));
    final data = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['token'] as String?;
    if (token != null) {
      await (await SharedPreferences.getInstance()).setString(
        'synq_access_token',
        token,
      );
    }
    return data;
  }

  http.Request _postRequest(
    String path,
    Map<String, dynamic>? body, {
    String method = 'POST',
  }) {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    request.headers['Content-Type'] = 'application/json';
    return request..body = jsonEncode(body ?? const <String, dynamic>{});
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final response = await _send(await _authenticatedRequest(path, 'GET'));
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<http.Request> _authenticatedRequest(String path, String method) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('synq_access_token');
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    return request;
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(
      streamed,
    ).timeout(const Duration(seconds: 30));
    if (response.statusCode >= 400) {
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        throw SynqApiException(
          data['error']?.toString() ?? 'Request failed',
          statusCode: response.statusCode,
        );
      } catch (error) {
        if (error is SynqApiException) rethrow;
      }
      throw SynqApiException('Request failed');
    }
    return response;
  }

  Future<List<dynamic>> _getList(String path) async {
    final response = await _send(await _authenticatedRequest(path, 'GET'));
    return jsonDecode(response.body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> _getMap(String path) async {
    final response = await _send(await _authenticatedRequest(path, 'GET'));
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final request = await _authenticatedRequest(path, 'POST');
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(body);
    final response = await _send(request);
    if (response.body.isEmpty) return <String, dynamic>{};
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _putMap(
    String path,
    Map<String, dynamic> body,
  ) async {
    final request = await _authenticatedRequest(path, 'PUT');
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(body);
    final response = await _send(request);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> _delete(String path) async {
    final request = await _authenticatedRequest(path, 'DELETE');
    await _send(request);
  }

  Future<String?> savedToken() async {
    return (await SharedPreferences.getInstance()).getString(
      'synq_access_token',
    );
  }

  Future<void> clearToken() async {
    await (await SharedPreferences.getInstance()).remove('synq_access_token');
  }
}
