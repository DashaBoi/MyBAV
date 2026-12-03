import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';

import '../models/teaching_leave_models.dart';

class TeachingLeaveException implements Exception {
  final String code;
  const TeachingLeaveException(this.code);
}

class TeachingLeaveApi {
  final String _owner;
  TeachingLeaveApi() : _owner = FirebaseAuth.instance.currentUser?.uid ?? '';
  Future<TeachingLeaveDetail> get(String lessonId) async => TeachingLeaveDetail(
    await _request('/lessons/${Uri.encodeComponent(lessonId)}'),
  );
  Future<TeachingLeavePageData> pending() async =>
      TeachingLeavePageData(await _request('/pending'));
  Future<TeachingLeaveDetail> report(
    String lessonId, {
    required String reasonCode,
    required String reasonDetail,
    required String date,
    required int shift,
  }) async => TeachingLeaveDetail(
    await _request(
      '/lessons/${Uri.encodeComponent(lessonId)}',
      body: {
        'reasonCode': reasonCode,
        'reasonDetail': reasonDetail,
        'suggestedDate': date,
        'suggestedShift': shift,
      },
    ),
  );
  Future<TeachingLeaveDetail> schedule(
    String lessonId, {
    required String date,
    required int shift,
    required String room,
    required String mode,
  }) async => TeachingLeaveDetail(
    await _request(
      '/lessons/${Uri.encodeComponent(lessonId)}/makeup',
      body: {'date': date, 'shift': shift, 'room': room, 'deliveryMode': mode},
    ),
  );
  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (_owner.isEmpty || user?.uid != _owner)
      throw TeachingLeaveException('ACCESS_DENIED');
    final token = await user!.getIdToken();
    if (token == null) throw TeachingLeaveException('ACCESS_DENIED');
    final headers = {
      'Accept-Language': AppLanguage.code,
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/teaching-leave$path');
    final response =
        await (body == null
                ? http.get(uri, headers: headers)
                : http.post(uri, headers: headers, body: jsonEncode(body)))
            .timeout(const Duration(seconds: 45));
    if (FirebaseAuth.instance.currentUser?.uid != _owner)
      throw TeachingLeaveException('ACCESS_DENIED');
    Map<String, dynamic> result;
    try {
      result = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw TeachingLeaveException('SYSTEM_ERROR');
    }
    if (response.statusCode != 200)
      throw TeachingLeaveException(result['code'] as String? ?? 'SYSTEM_ERROR');
    return result;
  }
}

String teachingLeaveError(Object error, String language) {
  final code = error is TeachingLeaveException ? error.code : 'SYSTEM_ERROR';
  final messages = <String, (String, String)>{
    'ACCESS_DENIED': (
      'Bạn không có quyền thực hiện thao tác này. Hãy kiểm tra tài khoản.',
      'You do not have permission. Check your account.',
    ),
    'NOT_YOUR_LESSON': (
      'Bạn chỉ có thể báo nghỉ buổi do mình giảng dạy.',
      'You can only report absence for your own lessons.',
    ),
    'LESSON_ALREADY_STARTED': (
      'Buổi dạy đã bắt đầu, không thể báo nghỉ trên ứng dụng.',
      'This lesson has already started.',
    ),
    'LESSON_UNAVAILABLE': (
      'Buổi dạy không còn ở trạng thái có thể báo nghỉ.',
      'This lesson is no longer available for an absence report.',
    ),
    'MAKEUP_IN_PAST': (
      'Hãy chọn ngày và ca học bù chưa bắt đầu.',
      'Choose a makeup date and period that have not started.',
    ),
    'OUTSIDE_TERM': (
      'Ngày học bù phải nằm trong học kỳ của lớp.',
      'The makeup date must fall within the class semester.',
    ),
    'TERM_DATES_MISSING': (
      'Học kỳ chưa có đủ ngày bắt đầu và kết thúc.',
      'Semester start and end dates are missing.',
    ),
    'ATTENDANCE_EXISTS': (
      'Buổi này đã có phiên điểm danh. Hãy liên hệ admin.',
      'This lesson already has an attendance session. Contact an administrator.',
    ),
    'NO_ACTIVE_ADMIN': (
      'Chưa có tài khoản admin hoạt động để nhận báo nghỉ.',
      'No active administrator is available to receive the report.',
    ),
    'LECTURER_CONFLICT': (
      'Giảng viên có lịch dạy khác trong ca này.',
      'The lecturer has another lesson in this period.',
    ),
    'CLASS_CONFLICT': (
      'Lớp đã có lịch học trong ca này.',
      'This class already has a lesson in this period.',
    ),
    'STUDENT_CONFLICT': (
      'Có sinh viên trong lớp bị trùng lịch học.',
      'One or more enrolled students have a timetable conflict.',
    ),
    'ROOM_CONFLICT': (
      'Phòng đã có lớp học trong ca này.',
      'The room is already occupied in this period.',
    ),
    'MAKEUP_ALREADY_SCHEDULED': (
      'Buổi này đã được xếp lịch bù. Vui lòng tải lại.',
      'This makeup lesson has already been scheduled. Refresh the page.',
    ),
    'LECTURER_CHANGED': (
      'Giảng viên của buổi dạy đã thay đổi. Vui lòng kiểm tra lại.',
      'The assigned lecturer has changed. Review the lesson.',
    ),
    'REQUEST_UNAVAILABLE': (
      'Báo nghỉ không còn chờ cập nhật lịch bù.',
      'This report is no longer awaiting a makeup schedule.',
    ),
    'ROOM_REQUIRED': (
      'Hãy nhập phòng học, tối đa 80 ký tự.',
      'Enter a room, up to 80 characters.',
    ),
    'REASON_REQUIRED': ('Hãy nhập lý do nghỉ.', 'Enter an absence reason.'),
    'REASON_TOO_LONG': (
      'Lý do tối đa 500 ký tự.',
      'The reason must be no longer than 500 characters.',
    ),
    'TOO_MANY_RECIPIENTS': (
      'Lớp hoặc nhóm nhận vượt giới hạn 400 người.',
      'The class or recipient group exceeds 400 people.',
    ),
  };
  final message =
      messages[code] ??
      (
        'Không thể xử lý. Vui lòng thử lại.',
        'Could not complete the request. Please try again.',
      );
  return language == 'en' ? message.$2 : message.$1;
}
