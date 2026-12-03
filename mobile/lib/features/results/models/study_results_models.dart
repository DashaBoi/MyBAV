import 'package:mybav/core/localization/localized_value.dart';

class StudySummary {
  final double? gpa4, gpa10;
  final String classification, curriculumName;
  final int completedCredits, requiredCredits;
  final bool sample;
  StudySummary(Map<String, dynamic> j)
    : gpa4 = (j['gpa4'] as num?)?.toDouble(),
      gpa10 = (j['gpa10'] as num?)?.toDouble(),
      classification = j['classification'] as String? ?? 'unknown',
      curriculumName = j['curriculumName'] as String? ?? '',
      completedCredits = (j['completedCredits'] as num?)?.toInt() ?? 0,
      requiredCredits = (j['requiredCredits'] as num?)?.toInt() ?? 0,
      sample = j['sample'] == true;
}

class StudyTerm {
  final String id, academicYear;
  final int semester, studyYear, completedCredits;
  final double? gpa4;
  StudyTerm(Map<String, dynamic> j)
    : id = j['id'] as String,
      academicYear = j['academicYear'] as String,
      semester = (j['semester'] as num).toInt(),
      studyYear = (j['studyYear'] as num).toInt(),
      completedCredits = (j['completedCredits'] as num).toInt(),
      gpa4 = (j['gpa4'] as num?)?.toDouble();
}

class StudyCourse {
  final String courseId, name, nameEn, termId, status;
  final String? letterGrade;
  final int credits, studyYear, semester;
  final double? totalScore, gradePoint;
  final bool countsTowardGpa;
  final List<Map<String, dynamic>> componentScores;
  StudyCourse(Map<String, dynamic> j)
    : courseId = j['courseId'] as String,
      name = j['name'] as String,
      nameEn = translatedValue(j, 'name'),
      termId = j['termId'] as String,
      status = j['status'] as String,
      letterGrade = j['letterGrade'] as String?,
      credits = (j['credits'] as num).toInt(),
      studyYear = (j['studyYear'] as num).toInt(),
      semester = (j['semester'] as num).toInt(),
      totalScore = (j['totalScore'] as num?)?.toDouble(),
      gradePoint = (j['gradePoint'] as num?)?.toDouble(),
      countsTowardGpa = j['countsTowardGpa'] == true,
      componentScores = (j['componentScores'] as List? ?? [])
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
}

class StudyResults {
  final StudySummary summary;
  final List<StudyTerm> terms;
  final List<StudyCourse> courses;
  final String defaultTermId;
  StudyResults(Map<String, dynamic> j)
    : summary = StudySummary(Map<String, dynamic>.from(j['summary'] as Map)),
      terms = (j['terms'] as List)
          .map((v) => StudyTerm(Map<String, dynamic>.from(v as Map)))
          .toList(),
      courses = (j['courses'] as List)
          .map((v) => StudyCourse(Map<String, dynamic>.from(v as Map)))
          .toList(),
      defaultTermId = j['defaultTermId'] as String;
}
