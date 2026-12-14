import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class FicApiClient {
  FicApiClient({String? baseUrl, http.Client? httpClient})
    : baseUrl = baseUrl ?? defaultBaseUrl(),
      _client = httpClient ?? http.Client();

  String baseUrl;
  final http.Client _client;
  String? _accessToken;

  String? get accessToken => _accessToken;

  static String defaultBaseUrl() {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    return 'https://fic-backend-spring.onrender.com/api/v1';
  }

  void setBaseUrl(String url) {
    baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
  }

  void clearSession() {
    _accessToken = null;
  }

  void restoreSessionToken(String token) {
    _accessToken = token.trim().isEmpty ? null : token.trim();
  }

  Future<void> pingHealth() async {
    try {
      await _client
          .get(Uri.parse('$baseUrl/public/media/health'))
          .timeout(const Duration(seconds: 60));
    } catch (_) {}
  }

  Map<String, String> _headers({bool authenticated = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authenticated && _accessToken != null) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  dynamic _decodeResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }
    String message = 'Request failed (${response.statusCode})';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        message = (decoded['message'] ?? decoded['error'] ?? message)
            .toString();
      }
    } catch (_) {}
    throw ApiException(message, statusCode: response.statusCode);
  }

  Future<Map<String, dynamic>> login({
    required String loginId,
    required String password,
  }) async {
    final body = jsonEncode({
      'loginId': loginId.trim().toUpperCase(),
      'password': password.trim(),
    });
    const maxAttempts = 12;
    Object? lastError;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final res = await _client
            .post(
              Uri.parse('$baseUrl/auth/login'),
              headers: _headers(authenticated: false),
              body: body,
            )
            .timeout(const Duration(seconds: 25));

        if (res.statusCode == 502 ||
            res.statusCode == 503 ||
            res.statusCode == 504) {
          lastError = ApiException(
            'Server waking up (${res.statusCode})',
            statusCode: res.statusCode,
          );
          if (attempt < maxAttempts) {
            await Future<void>.delayed(const Duration(seconds: 4));
            continue;
          }
        }

        final data = _decodeResponse(res) as Map<String, dynamic>;
        _accessToken = data['accessToken'] as String?;
        return data;
      } on ApiException {
        rethrow;
      } catch (e) {
        lastError = e;
        if (attempt < maxAttempts) {
          await Future<void>.delayed(const Duration(seconds: 4));
          continue;
        }
      }
    }

    throw lastError ?? ApiException('Server took too long to wake up');
  }

  Future<Map<String, dynamic>> _sendJsonWithWakeRetry({
    required String method,
    required String path,
    required Map<String, dynamic> payload,
    int maxAttempts = 4,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final encoded = jsonEncode(payload);
    Object? lastError;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final http.Response res = switch (method) {
          'PUT' => await _client
              .put(uri, headers: _headers(), body: encoded)
              .timeout(const Duration(seconds: 30)),
          _ => await _client
              .post(uri, headers: _headers(), body: encoded)
              .timeout(const Duration(seconds: 30)),
        };

        if ((res.statusCode == 502 ||
                res.statusCode == 503 ||
                res.statusCode == 504) &&
            attempt < maxAttempts) {
          lastError = ApiException(
            'Server waking up (${res.statusCode})',
            statusCode: res.statusCode,
          );
          await Future<void>.delayed(Duration(seconds: attempt * 2));
          continue;
        }
        return _decodeResponse(res) as Map<String, dynamic>;
      } on ApiException {
        rethrow;
      } catch (e) {
        lastError = e;
        if (attempt < maxAttempts) {
          await Future<void>.delayed(Duration(seconds: attempt * 2));
          continue;
        }
      }
    }

    throw lastError ?? ApiException('Sync timed out');
  }

  Future<Map<String, dynamic>> fetchDashboard() async {
    final res = await _client
        .get(Uri.parse('$baseUrl/candidate/dashboard'), headers: _headers())
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> completeBankPrep() async {
    return _sendJsonWithWakeRetry(
      method: 'POST',
      path: '/candidate/bank-prep/complete',
      payload: const <String, dynamic>{},
    );
  }

  Future<Map<String, dynamic>> saveBankPrepProgress({
    required List<String> completedModuleIds,
    List<String>? watchedModuleIds,
    required bool allCompleted,
  }) async {
    return _sendJsonWithWakeRetry(
      method: 'POST',
      path: '/candidate/bank-prep/progress',
      payload: {
        'completedModuleIds': completedModuleIds,
        'watchedModuleIds': ?watchedModuleIds,
        'allCompleted': allCompleted,
      },
    );
  }

  Future<Map<String, dynamic>> saveStageChecklists({
    List<String>? completedNismModuleIds,
    List<int>? checkedGroomingItems,
  }) async {
    return _sendJsonWithWakeRetry(
      method: 'POST',
      path: '/candidate/stage-checklists',
      payload: {
        'completedNismModuleIds': ?completedNismModuleIds,
        'checkedGroomingItems': ?checkedGroomingItems,
      },
    );
  }

  Future<List<dynamic>> fetchModulesByCategory(String category) async {
    final res = await _client
        .get(
          Uri.parse('$baseUrl/candidate/modules?category=$category'),
          headers: _headers(),
        )
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as List<dynamic>;
  }

  Future<List<dynamic>> fetchBankPrepModules() =>
      fetchModulesByCategory('BANK_PREP');

  Future<Map<String, dynamic>> fetchCandidateAssessment() async {
    final res = await _client
        .get(Uri.parse('$baseUrl/candidate/assessment'), headers: _headers())
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  String resolveMediaUrl(String s3KeyOrUrl) {
    if (s3KeyOrUrl.startsWith('http://') || s3KeyOrUrl.startsWith('https://')) {
      return s3KeyOrUrl;
    }
    final origin = baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
    if (s3KeyOrUrl.startsWith('/')) {
      return '$origin$s3KeyOrUrl';
    }
    return '$origin/$s3KeyOrUrl';
  }

  Future<Map<String, dynamic>> submitAssessment({
    required int correctAnswers,
    required int totalQuestions,
  }) async {
    return _sendJsonWithWakeRetry(
      method: 'POST',
      path: '/candidate/assessments/submit',
      payload: {
        'correctAnswers': correctAnswers,
        'totalQuestions': totalQuestions,
      },
    );
  }

  Future<Map<String, dynamic>> saveSelfIntro(String script) async {
    return _sendJsonWithWakeRetry(
      method: 'PUT',
      path: '/candidate/self-intro',
      payload: {'script': script},
    );
  }

  Future<Map<String, dynamic>> fetchAiStatus() async {
    final res = await _client
        .get(
          Uri.parse('$baseUrl/candidate/mock-interviews/ai-status'),
          headers: _headers(),
        )
        .timeout(const Duration(seconds: 8));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> generateInterviewQuestions() async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/mock-interviews/generate-questions'),
          headers: _headers(),
        )
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> fetchNextInterviewTurn({
    required List<Map<String, String>> history,
    required int turnNumber,
    int maxTurns = 4,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/mock-interviews/next-turn'),
          headers: _headers(),
          body: jsonEncode({
            'history': history,
            'turnNumber': turnNumber,
            'maxTurns': maxTurns,
          }),
        )
        .timeout(const Duration(seconds: 75));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Uint8List> synthesizeNeuralVoice(String text) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/mock-interviews/speak'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'audio/mpeg',
            if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
          },
          body: jsonEncode({'text': text}),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode >= 200 &&
        res.statusCode < 300 &&
        res.bodyBytes.isNotEmpty) {
      return res.bodyBytes;
    }
    throw ApiException(
      'Neural TTS failed (${res.statusCode})',
      statusCode: res.statusCode,
    );
  }

  Future<Map<String, dynamic>> evaluateMockInterviewWithAi(
    Map<String, String> questionAnswers, {
    String? recordingUrl,
    List<Map<String, dynamic>>? snapshots,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/mock-interviews/evaluate'),
          headers: _headers(),
          body: jsonEncode({
            'questionAnswers': questionAnswers,
            if (recordingUrl != null && recordingUrl.isNotEmpty)
              'recordingUrl': recordingUrl,
            if (snapshots != null && snapshots.isNotEmpty)
              'snapshots': snapshots,
          }),
        )
        .timeout(const Duration(seconds: 95));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<String?> uploadCandidateMediaFile({
    required String filePath,
    required String fileName,
    String category = 'mock_interview',
  }) async {
    final uri = Uri.parse(
      '$baseUrl/candidate/media/upload?category=${Uri.encodeQueryComponent(category)}',
    );
    final req = http.MultipartRequest('POST', uri);
    if (_accessToken != null) {
      req.headers['Authorization'] = 'Bearer $_accessToken';
    }
    req.files.add(
      await http.MultipartFile.fromPath('file', filePath, filename: fileName),
    );
    final streamed = await req.send().timeout(const Duration(seconds: 180));
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return decoded['url']?.toString();
    }
    throw ApiException(
      'Video upload failed (${res.statusCode})',
      statusCode: res.statusCode,
    );
  }

  Future<String?> uploadCandidateMediaBytes({
    required Uint8List bytes,
    required String fileName,
    String category = 'mock_interview',
  }) async {
    final uri = Uri.parse(
      '$baseUrl/candidate/media/upload?category=${Uri.encodeQueryComponent(category)}',
    );
    final req = http.MultipartRequest('POST', uri);
    if (_accessToken != null) {
      req.headers['Authorization'] = 'Bearer $_accessToken';
    }
    req.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: fileName),
    );
    final streamed = await req.send().timeout(const Duration(seconds: 120));
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return decoded['url']?.toString();
    }
    throw ApiException(
      'Video upload failed (${res.statusCode})',
      statusCode: res.statusCode,
    );
  }

  Future<void> sendLiveInterviewStatus({
    required int currentTurn,
    required int maxTurns,
    required String currentQuestion,
    required String phase,
    required int elapsedSeconds,
    required bool recordingVideo,
    String? snapshotBase64,
  }) async {
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/candidate/mock-interviews/live-status'),
            headers: _headers(),
            body: jsonEncode({
              'currentTurn': currentTurn,
              'maxTurns': maxTurns,
              'currentQuestion': currentQuestion,
              'phase': phase,
              'elapsedSeconds': elapsedSeconds,
              'recordingVideo': recordingVideo,
              if (snapshotBase64 != null && snapshotBase64.isNotEmpty)
                'snapshotBase64': snapshotBase64,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<void> clearLiveInterviewStatus() async {
    try {
      await _client
          .delete(
            Uri.parse('$baseUrl/candidate/mock-interviews/live-status'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<Map<String, dynamic>> fetchLiveWebRtcSignal() async {
    try {
      final res = await _client
          .get(
            Uri.parse('$baseUrl/candidate/mock-interviews/live-signal'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          res.body.isNotEmpty) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {};
  }

  Future<void> postCandidateWebRtcSignal({
    required String watchSessionId,
    String? answerSdp,
    String? answerType,
    List<Map<String, dynamic>>? iceCandidates,
  }) async {
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/candidate/mock-interviews/live-signal'),
            headers: _headers(),
            body: jsonEncode({
              'watchSessionId': watchSessionId,
              'answerSdp': ?answerSdp,
              'answerType': ?answerType,
              if (iceCandidates != null && iceCandidates.isNotEmpty)
                'iceCandidates': iceCandidates,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<Map<String, dynamic>> submitMockInterview({
    required double communicationScore,
    required double domainScore,
    required double confidenceScore,
    required String feedback,
    String evaluationMode = 'RUBRIC',
  }) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/mock-interviews/submit'),
          headers: _headers(),
          body: jsonEncode({
            'communicationScore': communicationScore,
            'domainScore': domainScore,
            'confidenceScore': confidenceScore,
            'feedback': feedback,
            'evaluationMode': evaluationMode,
          }),
        )
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> requestPresignedUpload({
    required String category,
    required String fileName,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/media/presigned-upload'),
          headers: _headers(),
          body: jsonEncode({'category': category, 'fileName': fileName}),
        )
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> submitGroomingVideo(String videoS3Key) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/grooming/submit'),
          headers: _headers(),
          body: jsonEncode({'videoS3Key': videoS3Key}),
        )
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> submitNismResult({
    required String screenshotS3Key,
    required String certificateNo,
    required double claimedScore,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/candidate/nism/submit'),
          headers: _headers(),
          body: jsonEncode({
            'screenshotS3Key': screenshotS3Key,
            'certificateNo': certificateNo,
            'claimedScore': claimedScore,
          }),
        )
        .timeout(const Duration(seconds: 60));
    return _decodeResponse(res) as Map<String, dynamic>;
  }
}
