import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/profile_models.dart';

typedef Auth = FirebaseAuth;

class ProfileApi {
  final String ownerUid;
  ProfileApi(this.ownerUid);
  Future<AccountProfile> get() async => AccountProfile(await _request(''));
  Future<AccountSettings> save(AccountSettings settings) async =>
      AccountSettings.fromJson(
        await _request('/settings', data: settings.toJson()),
      );
  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    final user = Auth.instance.currentUser;
    if (user == null || user.uid != ownerUid)
      throw StateError('Account changed');
    final token = await user.getIdToken();
    if (token == null) throw StateError('Missing token');
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/profile$path');
    final headers = {
      'Accept-Language': AppLanguage.code,
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
    };
    final response =
        await (data == null
                ? http.get(uri, headers: headers)
                : http.put(uri, headers: headers, body: jsonEncode(data)))
            .timeout(const Duration(seconds: 45));
    if (Auth.instance.currentUser?.uid != ownerUid)
      throw StateError('Account changed');
    if (response.statusCode != 200)
      throw StateError('Profile HTTP ${response.statusCode}');
    return Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
  }
}
