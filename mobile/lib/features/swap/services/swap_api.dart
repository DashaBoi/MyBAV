import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/swap_models.dart';

class SwapException implements Exception {
  final String code;
  const SwapException(this.code);
}

class SwapApi {
  final String ownerUid;
  SwapApi(this.ownerUid);
  Future<SwapPageData> page() async => SwapPageData(await _request(''));
  Future<SwapEvaluation> evaluate(String from, String to) async =>
      SwapEvaluation(
        await _request(
          '/evaluate',
          body: {'fromSectionId': from, 'toSectionId': to},
        ),
      );
  Future<SwapResult> post(String from, String to, String token) async =>
      SwapResult(
        await _request(
          '/posts',
          body: {'fromSectionId': from, 'toSectionId': to, 'requestId': token},
        ),
      );
  Future<SwapResult> propose(String id) async => SwapResult(
    await _request('/posts/${Uri.encodeComponent(id)}/proposals', body: {}),
  );
  Future<SwapResult> cancel(String id) async => SwapResult(
    await _request('/posts/${Uri.encodeComponent(id)}/cancel', body: {}),
  );
  Future<SwapResult> decide(String id, String action) async => SwapResult(
    await _request(
      '/proposals/${Uri.encodeComponent(id)}',
      body: {'action': action},
    ),
  );
  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid)
      throw SwapException('SESSION_EXPIRED');
    final token = await user.getIdToken();
    if (token == null) throw SwapException('SESSION_EXPIRED');
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/swaps$path');
    final headers = {
      'Accept-Language': AppLanguage.code,
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final response =
        await (body == null
                ? http.get(uri, headers: headers)
                : http.post(uri, headers: headers, body: jsonEncode(body)))
            .timeout(const Duration(seconds: 50));
    if (FirebaseAuth.instance.currentUser?.uid != ownerUid)
      throw SwapException('SESSION_EXPIRED');
    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw SwapException('SYSTEM_ERROR');
    }
    if (response.statusCode != 200)
      throw SwapException(data['code'] as String? ?? 'SYSTEM_ERROR');
    return data;
  }
}

String swapMessage(String raw, String language) {
  var code = raw;
  String prefix = '';
  if (code.startsWith('OWNER_')) {
    code = code.substring(6);
    prefix = language == 'en' ? 'Post author: ' : 'Người đăng: ';
  } else if (code.startsWith('OTHER_')) {
    code = code.substring(6);
    prefix = language == 'en' ? 'Other participant: ' : 'Bên còn lại: ';
  }
  final messages = <String, (String, String)>{
    'SAME_SECTION': ('Hãy chọn một lớp khác.', 'Choose a different class.'),
    'DIFFERENT_COURSE': (
      'Chỉ đổi giữa các lớp cùng học phần.',
      'Only classes of the same course can be swapped.',
    ),
    'DIFFERENT_TERM': (
      'Hai lớp phải thuộc cùng học kỳ.',
      'Both classes must be in the same semester.',
    ),
    'OFFICIAL_ENROLLMENT_REQUIRED': (
      'Bạn cần đang đăng ký chính thức đúng lớp này.',
      'You must have an official enrollment in this class.',
    ),
    'SCHEDULE_CONFLICT': (
      'Lớp muốn nhận bị trùng lịch với lớp khác.',
      'The incoming class conflicts with another class.',
    ),
    'PREREQUISITE_MISSING': (
      'Chưa đáp ứng điều kiện học phần tiên quyết.',
      'Course prerequisites have not been met.',
    ),
    'NOT_IN_CURRICULUM': (
      'Học phần không thuộc chương trình đào tạo của bạn.',
      'This course is not in your curriculum.',
    ),
    'DUPLICATE_COURSE': (
      'Đã có một đăng ký khác cùng học phần.',
      'Another enrollment in the same course already exists.',
    ),
    'SCHEDULE_UNAVAILABLE': (
      'Lớp chưa có lịch sắp tới hợp lệ để đổi.',
      'The class has no valid upcoming timetable.',
    ),
    'SECTION_UNAVAILABLE': (
      'Lớp đã hủy, kết thúc hoặc chưa được công bố.',
      'The class is cancelled, completed or unpublished.',
    ),
    'SECTION_MISSING': (
      'Lớp không còn tồn tại.',
      'The class no longer exists.',
    ),
    'COURSE_UNAVAILABLE': (
      'Học phần không còn hoạt động.',
      'This course is no longer active.',
    ),
    'TERM_ENDED': (
      'Học kỳ đã kết thúc hoặc thiếu thời hạn.',
      'The semester has ended or its dates are missing.',
    ),
    'LECTURER_UNAVAILABLE': (
      'Giảng viên của lớp không còn hoạt động.',
      'The assigned lecturer is unavailable.',
    ),
    'ACCOUNT_UNAVAILABLE': (
      'Tài khoản sinh viên không còn hoạt động.',
      'The student account is unavailable.',
    ),
    'PROFILE_MISSING': (
      'Chưa có hồ sơ sinh viên.',
      'Student profile is missing.',
    ),
    'POST_CLOSED': (
      'Bài đăng đã đóng hoặc hết hạn.',
      'This post is closed or expired.',
    ),
    'POST_MISSING': ('Không tìm thấy bài đăng.', 'Post not found.'),
    'OWN_POST': ('Đây là bài do bạn đăng.', 'This is your own post.'),
    'ALREADY_PROPOSED': (
      'Bạn đã gửi đề nghị cho bài này.',
      'You have already proposed a swap for this post.',
    ),
    'ACTIVE_POST_EXISTS': (
      'Bạn đã có bài đăng hoặc đề nghị nhận được cho lớp này. Hãy xử lý hoặc hủy bài cũ trước.',
      'This class already has a post or received proposal. Resolve or cancel it first.',
    ),
    'TOO_MANY_PENDING': (
      'Có quá nhiều đề nghị đang chờ xử lý. Hãy xử lý đề nghị cũ trước.',
      'Too many pending proposals. Resolve existing proposals first.',
    ),
    'ENROLLMENT_CHANGED': (
      'Lớp đăng ký đã thay đổi. Không thể tiếp tục đề nghị cũ.',
      'An enrollment changed. This proposal can no longer proceed.',
    ),
    'CAPACITY_INVALID': (
      'Sĩ số hoặc sức chứa lớp chưa hợp lệ. Hãy liên hệ admin.',
      'Class capacity data is invalid. Contact an administrator.',
    ),
    'SESSION_EXPIRED': ('Hãy đăng nhập lại.', 'Please sign in again.'),
    'ACCESS_DENIED': (
      'Chỉ sinh viên được sử dụng sàn đổi lớp.',
      'Only students can use the class swap board.',
    ),
    'RESULT_TOO_LARGE': (
      'Dữ liệu vượt giới hạn xử lý. Vui lòng liên hệ quản trị.',
      'Data exceeds the processing limit. Contact support.',
    ),
    'RESPONSE_EXPIRED': (
      'Đã hết 7 ngày xác nhận. Đề nghị bị hủy, lớp học không thay đổi.',
      'The 7-day response period has expired. Enrollments are unchanged.',
    ),
    'POSTED': ('Đã đăng yêu cầu đổi lớp.', 'Class swap request posted.'),
    'PROPOSED': (
      'Đã gửi đề nghị. Người đăng có 7 ngày để xác nhận.',
      'Proposal sent. The author has 7 days to confirm.',
    ),
    'COMPLETED': (
      'Đổi lớp hoàn tất. Thời khóa biểu đã cập nhật.',
      'Class swap completed. Timetables updated.',
    ),
    'DECLINED': ('Đề nghị đã bị từ chối.', 'The proposal was declined.'),
    'CANCELLED': (
      'Đã hủy yêu cầu. Lớp học không thay đổi.',
      'Cancelled. Enrollments are unchanged.',
    ),
    'EXPIRED': ('Yêu cầu đã hết hạn.', 'This request has expired.'),
    'INVALIDATED': (
      'Điều kiện đã thay đổi. Không có lớp nào được đổi.',
      'Conditions have changed. Neither enrollment was changed.',
    ),
  };
  final text =
      messages[code] ??
      (
        'Không thể xử lý. Vui lòng thử lại.',
        'Could not complete the request. Please try again.',
      );
  return prefix + (language == 'en' ? text.$2 : text.$1);
}
