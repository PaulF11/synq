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
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl;
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host == 'localhost' || host == '127.0.0.1') {
        return 'http://localhost:3000';
      }
      return Uri.base.origin;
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

  Future<void> deleteMaterial(String id) => _delete('/api/study-materials/$id');

  Future<Map<String, dynamic>> getFriends() async {
    final friends = await _getList('/api/friends');
    final requests = await _getMap('/api/friends/requests');
    return {'friends': friends, 'requests': requests};
  }

  Future<Map<String, dynamic>> getFriendQr() => _getMap('/api/friends/qr');
  Future<Map<String, dynamic>> createFriendRequest(String qrIdentifier) =>
      _postJson('/api/friends/requests', {'qrIdentifier': qrIdentifier});
  Future<Map<String, dynamic>> respondFriendRequest(
    String requestId,
    String status,
  ) =>
      _postJson('/api/friends/requests/$requestId/respond', {'status': status});
  Future<void> removeFriend(String studentId) =>
      _delete('/api/friends/$studentId');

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
    String? avatarUrl,
    bool clearUsername = false,
    bool clearProgram = false,
    bool clearAvatar = false,
  }) {
    final body = <String, dynamic>{};
    if (fullName != null) body['fullName'] = fullName;
    if (username != null || clearUsername) body['username'] = username;
    if (program != null || clearProgram) body['program'] = program;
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
        .timeout(const Duration(seconds: 15));
    final response = await http.Response.fromStream(
      streamed,
    ).timeout(const Duration(seconds: 15));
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
