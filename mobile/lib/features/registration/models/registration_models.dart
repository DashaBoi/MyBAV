import 'package:mybav/core/localization/localized_value.dart';

class RegistrationTerm {
  final String id, name, academicYear;
  final int semester;
  RegistrationTerm(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      academicYear = j['academicYear'] as String,
      semester = (j['semester'] as num).toInt();
}

class RegistrationPolicy {
  final String phase;
  final int? minCredits, maxCredits;
  final DateTime? trialClosesAt,
      supplementalClosesAt,
      feedbackOpensAt,
      feedbackClosesAt;
  RegistrationPolicy(Map<String, dynamic> j)
    : phase = j['phase'] as String,
      minCredits = (j['minCredits'] as num?)?.toInt(),
      maxCredits = (j['maxCredits'] as num?)?.toInt(),
      trialClosesAt = DateTime.tryParse(j['trialClosesAt'] as String? ?? ''),
      supplementalClosesAt = DateTime.tryParse(
        j['supplementalClosesAt'] as String? ?? '',
      ),
      feedbackOpensAt = DateTime.tryParse(
        j['feedbackOpensAt'] as String? ?? '',
      ),
      feedbackClosesAt = DateTime.tryParse(
        j['feedbackClosesAt'] as String? ?? '',
      );
}

class RegistrationLesson {
  final String id, date, room, mode;
  final int shift;
  RegistrationLesson(Map<String, dynamic> j)
    : id = j['id'] as String,
      date = j['date'] as String,
      shift = (j['shift'] as num).toInt(),
      room = j['room'] as String? ?? '',
      mode = j['mode'] as String? ?? '';
}

class RegistrationPrerequisite {
  final String courseId, courseCode, name, nameEn;
  final int credits;
  final bool passed;
  RegistrationPrerequisite(Map<String, dynamic> j)
    : courseId = j['courseId'] as String? ?? '',
      courseCode = j['courseCode'] as String? ?? j['courseId'] as String? ?? '',
      name = j['name'] as String? ?? '',
      nameEn = translatedValue(j, 'name'),
      credits = (j['credits'] as num?)?.toInt() ?? 0,
      passed = j['passed'] == true;
}

class RegistrationConflict {
  final String sectionId, sectionCode, courseName, courseNameEn;
  final List<RegistrationLesson> lessons;
  RegistrationConflict(Map<String, dynamic> j)
    : sectionId = j['sectionId'] as String? ?? '',
      sectionCode = j['sectionCode'] as String? ?? '',
      courseName = j['courseName'] as String? ?? '',
      courseNameEn = translatedValue(j, 'courseName'),
      lessons = (j['lessons'] as List? ?? [])
          .map((v) => RegistrationLesson(Map<String, dynamic>.from(v as Map)))
          .toList();
}

class RegistrationSection {
  final String id,
      sectionCode,
      courseId,
      courseCode,
      courseName,
      courseNameEn,
      requirementType,
      lecturerName,
      department,
      publicEmail,
      description,
      descriptionEn;
  final String enrollmentId,
      enrollmentStatus,
      continuationResponse,
      blockedReason;
  final int credits, enrolled, capacity;
  final List<int> rounds;
  final List<RegistrationLesson> lessons;
  final bool canRegister, canWithdraw, canRespond;
  final List<RegistrationPrerequisite> prerequisites;
  final List<RegistrationConflict> conflicts;
  bool get holds =>
      {'trial', 'pending_allocation', 'official'}.contains(enrollmentStatus);
  RegistrationSection(Map<String, dynamic> j)
    : id = j['id'] as String,
      sectionCode = j['sectionCode'] as String,
      courseId = j['courseId'] as String,
      courseCode = j['courseCode'] as String,
      courseName = j['courseName'] as String,
      courseNameEn = translatedValue(j, 'courseName'),
      requirementType = j['requirementType'] as String,
      lecturerName = j['lecturerName'] as String? ?? '',
      department = j['department'] as String? ?? '',
      publicEmail = j['publicEmail'] as String? ?? '',
      description = j['description'] as String? ?? '',
      descriptionEn = translatedValue(j, 'description'),
      enrollmentId = j['enrollmentId'] as String? ?? '',
      enrollmentStatus = j['enrollmentStatus'] as String? ?? '',
      continuationResponse = j['continuationResponse'] as String? ?? '',
      blockedReason = j['blockedReason'] as String? ?? '',
      credits = (j['credits'] as num).toInt(),
      enrolled = (j['enrolled'] as num).toInt(),
      capacity = (j['capacity'] as num).toInt(),
      rounds = (j['rounds'] as List? ?? [])
          .map((v) => (v as num).toInt())
          .toList(),
      lessons = (j['lessons'] as List? ?? [])
          .map((v) => RegistrationLesson(Map<String, dynamic>.from(v as Map)))
          .toList(),
      canRegister = j['canRegister'] == true,
      canWithdraw = j['canWithdraw'] == true,
      canRespond = j['canRespond'] == true,
      prerequisites = (j['prerequisites'] as List? ?? [])
          .map(
            (v) =>
                RegistrationPrerequisite(Map<String, dynamic>.from(v as Map)),
          )
          .toList(),
      conflicts = (j['conflicts'] as List? ?? [])
          .map((v) => RegistrationConflict(Map<String, dynamic>.from(v as Map)))
          .toList();
}

class RegistrationAllocation {
  final String enrollmentId, sectionId, outcome, runId;
  final bool lottery;
  RegistrationAllocation(Map<String, dynamic> j)
    : enrollmentId = j['enrollmentId'] as String? ?? '',
      sectionId = j['sectionId'] as String? ?? '',
      outcome = j['outcome'] as String? ?? '',
      runId = j['runId'] as String? ?? '',
      lottery = j['lottery'] == true;
}

class RegistrationPageData {
  final List<RegistrationTerm> terms;
  final String selectedTermId;
  final RegistrationPolicy policy;
  final int selectedCredits, missingCredits;
  final List<RegistrationSection> sections;
  final List<RegistrationAllocation> allocationResults;
  RegistrationPageData(Map<String, dynamic> j)
    : terms = (j['terms'] as List)
          .map((v) => RegistrationTerm(Map<String, dynamic>.from(v as Map)))
          .toList(),
      selectedTermId = j['selectedTermId'] as String,
      policy = RegistrationPolicy(
        Map<String, dynamic>.from(j['policy'] as Map),
      ),
      selectedCredits = (j['selectedCredits'] as num).toInt(),
      missingCredits = (j['missingCredits'] as num).toInt(),
      allocationResults = (j['allocationResults'] as List? ?? [])
          .map(
            (v) => RegistrationAllocation(Map<String, dynamic>.from(v as Map)),
          )
          .toList(),
      sections = (j['sections'] as List)
          .map((v) => RegistrationSection(Map<String, dynamic>.from(v as Map)))
          .toList();
}
