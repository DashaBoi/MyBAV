import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/attendance_models.dart';

typedef Auth = FirebaseAuth;

class AttendanceApiException implements Exception {
  final String message;
  AttendanceApiException(this.message);
  @override
  String toString() => message;
}

class AttendanceApi {
  Future<List<AttendanceLesson>> today() async {
    final j = await _request('/today');
    return (j['lessons'] as List)
        .map((e) => AttendanceLesson.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<AttendanceSession> session(String id) async =>
      AttendanceSession.fromJson(
        await _request('/lessons/${Uri.encodeComponent(id)}/session'),
      );
  Future<AttendanceSession> open(String id) async => AttendanceSession.fromJson(
    await _request('/lessons/${Uri.encodeComponent(id)}/open', post: true),
  );
  Future<AttendanceSession> close(String id) async =>
      AttendanceSession.fromJson(
        await _request('/lessons/${Uri.encodeComponent(id)}/close', post: true),
      );
  Future<AttendanceResult> checkIn(
    String id,
    String method,
    String value,
  ) async => AttendanceResult.fromJson(
    await _request(
      '/check-in',
      post: true,
      body: {'lessonId': id, 'method': method, 'value': value},
    ),
  );
  Future<Map<String, dynamic>> _request(
    String path, {
    bool post = false,
    Map<String, dynamic>? body,
  }) async {
    try {
      final user = Auth.instance.currentUser;
      final token = await user?.getIdToken();
      if (token == null)
        throw AttendanceApiException(
          AppLanguage.tr('Vui lòng đăng nhập lại.', 'Please sign in again.'),
        );
      final headers = {
        'Accept-Language': AppLanguage.code,
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/attendance$path');
      final response =
          await (post
                  ? http.post(
                      uri,
                      headers: headers,
                      body: jsonEncode(body ?? {}),
                    )
                  : http.get(uri, headers: headers))
              .timeout(const Duration(seconds: 40));
      final j = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
      if (response.statusCode != 200) {
        // Never display an arbitrary backend/HTML error to the user.
        final message = {400, 401, 409, 429}.contains(response.statusCode)
            ? j['message'] as String?
            : null;
        throw AttendanceApiException(message ?? attendanceErrorMessage);
      }
      return j;
    } on AttendanceApiException {
      rethrow;
    } catch (_) {
      throw AttendanceApiException(attendanceErrorMessage);
    }
  }
}
