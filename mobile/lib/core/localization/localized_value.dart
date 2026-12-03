/// Uses the original value when a translated database field is absent or blank.
String translatedValue(Map<String, dynamic> json, String key) {
  final translated = json['${key}En'];
  if (translated is String && translated.trim().isNotEmpty) return translated;
  final original = json[key];
  return original is String ? original : '';
}
