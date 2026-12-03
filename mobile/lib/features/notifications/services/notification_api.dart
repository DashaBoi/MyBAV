import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/notification_models.dart';

typedef Auth = FirebaseAuth;
String get notificationError => AppLanguage.tr(
  'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
  'Something went wrong. Please try again later.',
);

class NotificationException implements Exception {
  final String message;
  NotificationException(this.message);
  @override
  String toString() => message;
}

class NotificationApi {
  final String ownerUid;
  NotificationApi(this.ownerUid);
  Future<NoticePage> list({
    String category = 'all',
    bool unread = false,
    String? cursor,
  }) async => NoticePage(
    await _request(
      '',
      query: {
        'category': category,
        'unread': unread.toString(),
        if (cursor != null) 'cursor': cursor,
      },
    ),
  );
  Future<int> count() async =>
      (await _request('/summary'))['unreadCount'] as int;
  Future<NoticeDetail> detail(String id) async =>
      NoticeDetail(await _request('/${Uri.encodeComponent(id)}'));
  Future<void> read(String id) async {
    await _request('/${Uri.encodeComponent(id)}/read', post: true);
  }

  Future<Map<String, dynamic>> readAll({String? before}) => _request(
    '/read-all',
    post: true,
    query: {if (before != null) 'before': before},
  );
  Future<Map<String, dynamic>> _request(
    String path, {
    bool post = false,
    Map<String, String>? query,
  }) async {
    try {
      final user = Auth.instance.currentUser;
      if (user == null || user.uid != ownerUid)
        throw NotificationException(
          AppLanguage.tr('Vui lòng đăng nhập lại.', 'Please sign in again.'),
        );
      final token = await user.getIdToken();
      if (token == null)
        throw NotificationException(
          AppLanguage.tr('Vui lòng đăng nhập lại.', 'Please sign in again.'),
        );
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/notifications$path',
      ).replace(queryParameters: query);
      final headers = {
        'Accept-Language': AppLanguage.code,
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };
      final r =
          await (post
                  ? http.post(uri, headers: headers)
                  : http.get(uri, headers: headers))
              .timeout(const Duration(seconds: 45));
      final j = Map<String, dynamic>.from(jsonDecode(utf8.decode(r.bodyBytes)));
      if (r.statusCode != 200)
        throw NotificationException(
          {400, 401, 404}.contains(r.statusCode)
              ? j['message'] ?? notificationError
              : notificationError,
        );
      return j;
    } on NotificationException {
      rethrow;
    } catch (_) {
      throw NotificationException(notificationError);
    }
  }
}
