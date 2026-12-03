import 'package:mybav/core/localization/localized_value.dart';

class CurriculumProgress {
  final String curriculumId,
      curriculumName,
      curriculumNameEn,
      department,
      departmentEn,
      currentTermId;
  final int completedCredits, requiredCredits, remainingCredits;
  final List<ProgressSemester> semesters;
  CurriculumProgress(Map<String, dynamic> j)
    : curriculumId = j['curriculumId'] as String? ?? '',
      curriculumName = j['curriculumName'] as String? ?? '',
      curriculumNameEn = translatedValue(j, 'curriculumName'),
      department = j['department'] as String? ?? '',
      departmentEn = translatedValue(j, 'department'),
      currentTermId = j['currentTermId'] as String? ?? '',
      completedCredits = (j['completedCredits'] as num?)?.toInt() ?? 0,
      requiredCredits = (j['requiredCredits'] as num?)?.toInt() ?? 0,
      remainingCredits = (j['remainingCredits'] as num?)?.toInt() ?? 0,
      semesters = (j['semesters'] as List? ?? [])
          .map((v) => ProgressSemester(Map<String, dynamic>.from(v as Map)))
          .toList();
}

class ProgressSemester {
  final String id, academicYear;
  final int studyYear, semester, completedCredits, requiredCredits, failedCount;
  final List<ProgressGroup> groups;
  ProgressSemester(Map<String, dynamic> j)
    : id = j['id'] as String,
      academicYear = j['academicYear'] as String? ?? '',
      studyYear = (j['studyYear'] as num).toInt(),
      semester = (j['semester'] as num).toInt(),
      completedCredits = (j['completedCredits'] as num).toInt(),
      requiredCredits = (j['requiredCredits'] as num).toInt(),
      failedCount = (j['failedCount'] as num?)?.toInt() ?? 0,
      groups = (j['groups'] as List)
          .map((v) => ProgressGroup(Map<String, dynamic>.from(v as Map)))
          .toList();
}

class ProgressGroup {
  final String id, requirementType, name, nameEn;
  final int completedCredits, requiredCredits;
  final List<ProgressCourse> courses;
  ProgressGroup(Map<String, dynamic> j)
    : id = j['id'] as String,
      requirementType = j['requirementType'] as String,
      name = j['name'] as String? ?? '',
      nameEn = translatedValue(j, 'name'),
      completedCredits = (j['completedCredits'] as num).toInt(),
      requiredCredits = (j['requiredCredits'] as num).toInt(),
      courses = (j['courses'] as List)
          .map((v) => ProgressCourse(Map<String, dynamic>.from(v as Map)))
          .toList();
}

class ProgressCourse {
  final String courseId, name, nameEn, status, department, departmentEn;
  final String? letterGrade;
  final int credits;
  final int? lecturePeriods, practicalPeriods;
  final bool countsTowardCredits;
  final double? totalScore;
  final List<ProgressDependency> precedingCourses, prerequisites;
  ProgressCourse(Map<String, dynamic> j)
    : courseId = j['courseId'] as String,
      name = j['name'] as String,
      nameEn = translatedValue(j, 'name'),
      status = j['status'] as String,
      department = j['department'] as String? ?? '',
      departmentEn = translatedValue(j, 'department'),
      letterGrade = j['letterGrade'] as String?,
      credits = (j['credits'] as num).toInt(),
      lecturePeriods = (j['lecturePeriods'] as num?)?.toInt(),
      practicalPeriods = (j['practicalPeriods'] as num?)?.toInt(),
      countsTowardCredits = j['countsTowardCredits'] != false,
      totalScore = (j['totalScore'] as num?)?.toDouble(),
      precedingCourses = (j['precedingCourses'] as List? ?? [])
          .map((v) => ProgressDependency(Map<String, dynamic>.from(v as Map)))
          .toList(),
      prerequisites = (j['prerequisites'] as List? ?? [])
          .map((v) => ProgressDependency(Map<String, dynamic>.from(v as Map)))
          .toList();
}

class ProgressDependency {
  final String courseId, name, nameEn;
  final bool passed;
  ProgressDependency(Map<String, dynamic> j)
    : courseId = j['courseId'] as String,
      name = j['name'] as String,
      nameEn = translatedValue(j, 'name'),
      passed = j['passed'] == true;
}
