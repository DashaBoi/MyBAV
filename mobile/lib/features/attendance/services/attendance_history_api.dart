import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/attendance_history_models.dart';
import '../models/attendance_models.dart' show attendanceErrorMessage;
import 'attendance_api.dart' show AttendanceApiException;

typedef Auth = FirebaseAuth;

class AttendanceHistoryApi {
  Future<List<HistorySection>> sections() async =>
      ((await _request('/sections')) as List)
          .map((j) => HistorySection(Map<String, dynamic>.from(j)))
          .toList();
  Future<List<HistoryLesson>> lessons(String id) async =>
      ((await _request('/sections/${Uri.encodeComponent(id)}/lessons')) as List)
          .map((j) => HistoryLesson(Map<String, dynamic>.from(j)))
          .toList();
  Future<HistoryRoster> roster(String id) async => HistoryRoster(
    Map<String, dynamic>.from(
      await _request('/lessons/${Uri.encodeComponent(id)}/roster'),
    ),
  );
  Future<HistoryRoster> confirm(
    HistoryRoster roster,
    Map<String, String> statuses,
  ) async => HistoryRoster(
    Map<String, dynamic>.from(
      await _request(
        '/lessons/${Uri.encodeComponent(roster.lessonId)}/confirm',
        body: {
          'revision': roster.revision,
          'students': statuses.entries
              .map((e) => {'uid': e.key, 'status': e.value})
              .toList(),
        },
      ),
    ),
  );
  Future<dynamic> _request(String path, {Map<String, dynamic>? body}) async {
    try {
      final token = await Auth.instance.currentUser?.getIdToken();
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
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/attendance/history$path');
      final r =
          await (body == null
                  ? http.get(uri, headers: headers)
                  : http.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(const Duration(seconds: 60));
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (r.statusCode != 200)
        throw AttendanceApiException(
          {400, 401, 409}.contains(r.statusCode) && j is Map
              ? (j['message'] as String? ?? attendanceErrorMessage)
              : attendanceErrorMessage,
        );
      return j;
    } on AttendanceApiException {
      rethrow;
    } catch (_) {
      throw AttendanceApiException(attendanceErrorMessage);
    }
  }
}
