import 'package:mybav/core/localization/localized_value.dart';

class LecturerCard {
  final String uid,
      fullName,
      avatarUrl,
      department,
      departmentEn,
      position,
      positionEn;
  final DateTime? updatedAt;
  LecturerCard(Map<String, dynamic> j)
    : uid = j['uid'] as String,
      fullName = j['fullName'] as String,
      avatarUrl = j['avatarUrl'] as String? ?? '',
      department = j['department'] as String? ?? '',
      departmentEn = translatedValue(j, 'department'),
      position = j['position'] as String? ?? '',
      positionEn = translatedValue(j, 'position'),
      updatedAt = DateTime.tryParse(j['updatedAt'] as String? ?? '');
}

class LecturerCourse {
  final String courseId, courseCode, name, nameEn;
  final int credits;
  LecturerCourse(Map<String, dynamic> j)
    : courseId = j['courseId'] as String,
      courseCode = j['courseCode'] as String,
      name = j['name'] as String,
      nameEn = translatedValue(j, 'name'),
      credits = (j['credits'] as num).toInt();
}

class LecturerQualification {
  final String abbreviation, abbreviationEn, degree, degreeEn, field, fieldEn;
  LecturerQualification(Map<String, dynamic> j)
    : abbreviation = j['abbreviation'] as String? ?? '',
      abbreviationEn = translatedValue(j, 'abbreviation'),
      degree = j['degree'] as String? ?? '',
      degreeEn = translatedValue(j, 'degree'),
      field = j['field'] as String? ?? '',
      fieldEn = translatedValue(j, 'field');
}

class LecturerDetail {
  final LecturerCard profile;
  final String bio,
      bioEn,
      academicTitle,
      academicTitleEn,
      researchUrl,
      publicEmail,
      publicPhoneNumber,
      office,
      officeEn;
  final List<LecturerCourse> courses;
  final List<LecturerQualification> qualifications;
  final List<String> specializations, specializationsEn;
  LecturerDetail(Map<String, dynamic> j)
    : profile = LecturerCard(Map<String, dynamic>.from(j['profile'] as Map)),
      bio = j['bio'] as String? ?? '',
      bioEn = translatedValue(j, 'bio'),
      academicTitle = j['academicTitle'] as String? ?? '',
      academicTitleEn = translatedValue(j, 'academicTitle'),
      researchUrl = j['researchUrl'] as String? ?? '',
      publicEmail = j['publicEmail'] as String? ?? '',
      publicPhoneNumber = j['publicPhoneNumber'] as String? ?? '',
      office = j['office'] as String? ?? '',
      officeEn = translatedValue(j, 'office'),
      courses = (j['courses'] as List? ?? [])
          .map((v) => LecturerCourse(Map<String, dynamic>.from(v as Map)))
          .toList(),
      qualifications = (j['qualifications'] as List? ?? [])
          .map(
            (v) => LecturerQualification(Map<String, dynamic>.from(v as Map)),
          )
          .toList(),
      specializations = (j['specializations'] as List? ?? []).cast<String>(),
      specializationsEn = (j['specializationsEn'] as List? ?? [])
          .cast<String>();
}
