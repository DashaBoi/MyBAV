import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';

import '../models/lecturer_models.dart';

class LecturerApi {
  final String ownerUid;
  LecturerApi(this.ownerUid);
  Future<List<LecturerCard>> list() async => ((await _get('')) as List)
      .map((v) => LecturerCard(Map<String, dynamic>.from(v as Map)))
      .toList();
  Future<LecturerDetail> detail(String uid) async => LecturerDetail(
    Map<String, dynamic>.from(
      await _get('/${Uri.encodeComponent(uid)}') as Map,
    ),
  );
  Future<dynamic> _get(String path) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid)
      throw StateError('Account changed');
    final token = await user.getIdToken();
    if (token == null) throw StateError('Missing token');
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/api/lecturers$path'),
          headers: {
            'Accept-Language': AppLanguage.code,
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 45));
    if (FirebaseAuth.instance.currentUser?.uid != ownerUid)
      throw StateError('Account changed');
    if (response.statusCode != 200)
      throw StateError('Lecturer HTTP ${response.statusCode}');
    return jsonDecode(utf8.decode(response.bodyBytes));
  }
}
