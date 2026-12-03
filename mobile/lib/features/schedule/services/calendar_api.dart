import 'package:mybav/core/localization/app_language.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:http/http.dart' as http;
import 'package:mybav/core/config/api_config.dart';
import '../models/calendar_models.dart';

typedef Auth = FirebaseAuth;

class CalendarApi {
  Future<CalendarOptions> getOptions() async =>
      CalendarOptions.fromJson(await _get('/api/calendar/options'));

  Future<CalendarWeek> getWeek(CalendarSelection selection) async {
    if (selection.isEmptyTerm) {
      throw ArgumentError('No available week for this semester');
    }
    final result = CalendarWeek.fromJson(
      await _get('/api/calendar/week', {
        'startDate': selection.startDate,
        'termId': selection.termId,
        'round': selection.round.toString(),
      }),
    );
    if (dateKey(result.start) != selection.startDate ||
        result.termId != selection.termId ||
        result.round != selection.round) {
      throw Exception(calendarErrorMessage);
    }
    return result;
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String>? query,
  ]) async {
    try {
      final user = Auth.instance.currentUser;
      if (user == null) throw Exception(calendarErrorMessage);
      final token = await user.getIdToken();
      if (token == null) throw Exception(calendarErrorMessage);
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}$path',
      ).replace(queryParameters: query);
      final response = await http
          .get(
            uri,
            headers: {
              'Accept-Language': AppLanguage.code,
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) throw Exception(calendarErrorMessage);
      return calendarObject(jsonDecode(utf8.decode(response.bodyBytes)));
    } catch (_) {
      throw Exception(calendarErrorMessage);
    }
  }
}
