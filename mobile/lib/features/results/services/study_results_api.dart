import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';

import '../models/study_results_models.dart';

class StudyResultsApi {
  final String ownerUid;
  StudyResultsApi(this.ownerUid);
  Future<StudyResults> get() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid)
      throw StateError('Account changed');
    final token = await user.getIdToken();
    if (token == null) throw StateError('Missing token');
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/api/study-results'),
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
      throw StateError('Study results HTTP ${response.statusCode}');
    return StudyResults(
      Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      ),
    );
  }
}
