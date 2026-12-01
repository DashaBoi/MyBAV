/// Normalize for comparisons only. Never changes the TextEditingController value or IME composing range.
String lecturerSearchKey(String value) {
  var text = value.toLowerCase().replaceAll(RegExp(r'[\u0300-\u036f]'), '');
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  groups.forEach((plain, accents) {
    for (final rune in accents.runes) {
      text = text.replaceAll(String.fromCharCode(rune), plain);
    }
  });
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool lecturerMatches(String query, Iterable<String> fields) {
  final tokens = lecturerSearchKey(query).split(' ').where((s) => s.isNotEmpty);
  final searchable = lecturerSearchKey(fields.join(' '));
  return tokens.every(searchable.contains);
}
