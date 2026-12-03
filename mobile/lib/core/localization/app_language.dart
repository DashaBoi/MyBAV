import 'package:flutter/foundation.dart';

/// Shared display language. Account preferences remain authoritative on sign-in.
class AppLanguage {
  AppLanguage._();
  static final ValueNotifier<String> current = ValueNotifier<String>('vi');
  static String get code => current.value;
  static bool get english => code == 'en';
  static String tr(String vi, String en) => english ? en : vi;
  static String weekday(int day, {bool short = false}) {
    const longEn = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const shortEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (day < 1 || day > 7) return '—';
    if (english) return (short ? shortEn : longEn)[day - 1];
    return day == 7
        ? (short ? 'CN' : 'Chủ nhật')
        : (short ? 'T${day + 1}' : 'Thứ ${day + 1}');
  }

  static void set(String language) {
    current.value = language == 'en' ? 'en' : 'vi';
  }
}
