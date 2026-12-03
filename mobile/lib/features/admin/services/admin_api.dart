import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/admin_models.dart';
import '../../schedule/models/calendar_models.dart';

class AdminException implements Exception {
  final String code;
  const AdminException(this.code);
}

class AdminApi {
  final String ownerUid;
  AdminApi(this.ownerUid);
  Future<AdminCatalog> catalog({String? termId}) async => AdminCatalog(
    await request(
      '/catalog',
      query: {if (termId != null && termId.isNotEmpty) 'termId': termId},
    ),
  );
  Future<AdminRoster> roster(String id) async => AdminRoster(
    await request('/sections/${Uri.encodeComponent(id)}/students'),
  );
  Future<CalendarWeek> week({
    required String termId,
    required String startDate,
    String sectionId = '',
    String lecturerId = '',
  }) async => CalendarWeek.fromJson(
    await request(
      '/week',
      query: {
        'termId': termId,
        'startDate': startDate,
        if (sectionId.isNotEmpty) 'sectionId': sectionId,
        if (lecturerId.isNotEmpty) 'lecturerId': lecturerId,
      },
    ),
  );
  Future<int> publish({
    required String title,
    required String body,
    required String audience,
    String? sectionId,
  }) async =>
      (await request(
            '/notices',
            body: {
              'title': title,
              'body': body,
              'audience': audience,
              'sectionId': sectionId,
            },
          ))['recipients']
          as int;
  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid)
      throw AdminException('SESSION_EXPIRED');
    final token = await user.getIdToken();
    if (token == null) throw AdminException('SESSION_EXPIRED');
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/admin/mobile$path',
    ).replace(queryParameters: query);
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
            .timeout(const Duration(seconds: 45));
    if (FirebaseAuth.instance.currentUser?.uid != ownerUid)
      throw AdminException('SESSION_EXPIRED');
    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw AdminException('SYSTEM_ERROR');
    }
    if (response.statusCode != 200)
      throw AdminException(data['code'] as String? ?? 'SYSTEM_ERROR');
    return data;
  }
}

String adminError(Object error, String language) {
  final code = error is AdminException ? error.code : '';
  final messages = <String, (String, String)>{
    'SESSION_EXPIRED': (
      'Phiên đăng nhập đã hết hạn. Hãy đăng nhập lại.',
      'Your session has expired. Please sign in again.',
    ),
    'ACCESS_DENIED': (
      'Chỉ tài khoản admin được sử dụng chức năng này.',
      'Only administrators can use this feature.',
    ),
    'NOT_FOUND': (
      'Không tìm thấy lớp hoặc dữ liệu đã thay đổi.',
      'The class was not found or its data has changed.',
    ),
    'INVALID_REQUEST': (
      'Thông tin chưa hợp lệ. Kiểm tra nội dung và nhóm nhận.',
      'Invalid information. Check the content and recipients.',
    ),
    'RESULT_TOO_LARGE': (
      'Dữ liệu vượt giới hạn xử lý trên ứng dụng. Hãy chọn học kỳ khác hoặc liên hệ kỹ thuật.',
      'This result exceeds the mobile processing limit. Select another semester or contact support.',
    ),
  };
  final m =
      messages[code] ??
      (
        'Không thể tải hoặc lưu dữ liệu. Vui lòng thử lại.',
        'Could not load or save data. Please try again.',
      );
  return language == 'en' ? m.$2 : m.$1;
}
