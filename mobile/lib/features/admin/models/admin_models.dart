import 'package:mybav/core/localization/localized_value.dart';
import '../../schedule/models/calendar_models.dart';

class AdminTerm {
  final String id, year, name;
  final int semester;
  AdminTerm(Map<String, dynamic> j)
    : id = j['id'],
      year = j['academicYear'],
      name = j['name'],
      semester = (j['semester'] as num).toInt();
}

class AdminLecturer {
  final String id, name;
  AdminLecturer(Map<String, dynamic> j) : id = j['id'], name = j['name'];
}

class AdminSection {
  final String id,
      code,
      courseCode,
      courseName,
      courseNameEn,
      lecturerId,
      lecturerName,
      status;
  final int credits, capacity, enrolled;
  final List<int> rounds;
  AdminSection(Map<String, dynamic> j)
    : id = j['id'],
      code = j['sectionCode'],
      courseCode = j['courseCode'],
      courseName = j['courseName'],
      courseNameEn = translatedValue(j, 'courseName'),
      lecturerId = j['lecturerId'],
      lecturerName = j['lecturerName'],
      status = j['status'],
      credits = (j['credits'] as num).toInt(),
      capacity = (j['capacity'] as num).toInt(),
      enrolled = (j['enrolled'] as num).toInt(),
      rounds = (j['rounds'] as List).map((n) => (n as num).toInt()).toList();
  String name(String language) =>
      language == 'en' && courseNameEn.isNotEmpty ? courseNameEn : courseName;
}

class AdminCatalog {
  final String fullName, language, today, termId;
  final List<AdminTerm> terms;
  final List<AdminLecturer> lecturers;
  final List<AdminSection> sections;
  final List<CalendarLesson> todayLessons;
  AdminCatalog(Map<String, dynamic> j)
    : fullName = j['fullName'],
      language = j['language'] == 'en' ? 'en' : 'vi',
      today = j['today'],
      termId = j['selectedTermId'],
      terms = (j['terms'] as List)
          .map((v) => AdminTerm(Map<String, dynamic>.from(v)))
          .toList(),
      lecturers = (j['lecturers'] as List)
          .map((v) => AdminLecturer(Map<String, dynamic>.from(v)))
          .toList(),
      sections = (j['sections'] as List)
          .map((v) => AdminSection(Map<String, dynamic>.from(v)))
          .toList(),
      todayLessons = (j['todayLessons'] as List)
          .map((v) => CalendarLesson.fromJson(Map<String, dynamic>.from(v)))
          .toList();
}

class AdminStudent {
  final String id, code, name, cohort, status;
  final bool active;
  AdminStudent(Map<String, dynamic> j)
    : id = j['id'],
      code = j['studentCode'],
      name = j['fullName'],
      cohort = j['cohortClassCode'],
      status = j['enrollmentStatus'],
      active = j['active'] == true;
}

class AdminRoster {
  final String sectionId, sectionCode;
  final int capacity;
  final List<AdminStudent> students;
  AdminRoster(Map<String, dynamic> j)
    : sectionId = j['sectionId'],
      sectionCode = j['sectionCode'],
      capacity = (j['capacity'] as num).toInt(),
      students = (j['students'] as List)
          .map((v) => AdminStudent(Map<String, dynamic>.from(v)))
          .toList();
}

String adminSearchKey(String text) {
  const groups = <String, String>{
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  var s = text.toLowerCase();
  for (final group in groups.entries) {
    for (final rune in group.value.runes) {
      s = s.replaceAll(String.fromCharCode(rune), group.key);
    }
  }
  return s.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
}
