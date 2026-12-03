import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';

import '../models/registration_models.dart';

class RegistrationFailure implements Exception {
  final String code;
  const RegistrationFailure(this.code);
}

class RegistrationApi {
  final String ownerUid;
  RegistrationApi(this.ownerUid);
  Future<RegistrationPageData> get(String? term) async =>
      RegistrationPageData(await _request(term: term));
  Future<String> command(
    String section,
    String action, {
    bool? continueStudying,
    String? reason,
    String? reasonText,
  }) async =>
      (await _request(
            body: {
              'sectionId': section,
              'action': action,
              if (continueStudying != null)
                'continueStudying': continueStudying,
              if (reason != null) 'reason': reason,
              if (reasonText != null) 'reasonText': reasonText,
            },
          ))['code']
          as String;
  Future<Map<String, dynamic>> _request({
    String? term,
    Map<String, dynamic>? body,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.uid != ownerUid)
        throw RegistrationFailure('ACCESS_DENIED');
      final token = await user.getIdToken();
      if (token == null) throw RegistrationFailure('ACCESS_DENIED');
      var uri = Uri.parse('${ApiConfig.baseUrl}/api/registration');
      if (term != null) uri = uri.replace(queryParameters: {'termId': term});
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
              .timeout(const Duration(seconds: 60));
      if (FirebaseAuth.instance.currentUser?.uid != ownerUid)
        throw RegistrationFailure('ACCESS_DENIED');
      final data = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
      if (response.statusCode != 200)
        throw RegistrationFailure(data['code'] as String? ?? 'SYSTEM_ERROR');
      return data;
    } on RegistrationFailure {
      rethrow;
    } catch (_) {
      throw RegistrationFailure('SYSTEM_ERROR');
    }
  }
}
