import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:mybav/core/config/api_config.dart';

typedef Auth = FirebaseAuth;

class ScheduleApi {
  static String get _errorMessage => AppLanguage.tr(
    'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
    'Something went wrong. Please try again later.',
  );

  Future<Map<String, dynamic>> getSchedule({String? date}) async {
    try {
      final user = Auth.instance.currentUser;

      if (user == null) {
        throw Exception(_errorMessage);
      }

      final token = await user.getIdToken();

      if (token == null) {
        throw Exception(_errorMessage);
      }

      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/schedule',
      ).replace(queryParameters: date == null ? null : {'date': date});

      final response = await http
          .get(
            uri,
            headers: {
              'Accept-Language': AppLanguage.code,
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      debugPrint('Schedule API HTTP ${response.statusCode}');

      if (response.statusCode != 200) {
        throw Exception(_errorMessage);
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));

      if (decoded is! Map<String, dynamic>) {
        throw Exception(_errorMessage);
      }

      return decoded;
    } catch (_) {
      throw Exception(_errorMessage);
    }
  }
}
