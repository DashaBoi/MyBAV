class LeaveSlot {
  final String lessonId, date, room, deliveryMode, status;
  final int shift;
  LeaveSlot(Map<String, dynamic> j)
    : lessonId = j['lessonId'] as String,
      date = j['date'] as String,
      room = j['room'] as String,
      deliveryMode = j['deliveryMode'] as String,
      status = j['status'] as String,
      shift = (j['shift'] as num).toInt();
}

class TeachingLeaveRequest {
  final String id,
      status,
      reasonCode,
      reasonDetail,
      suggestedDate,
      submittedAt,
      scheduledAt;
  final int suggestedShift;
  final LeaveSlot? makeup;
  TeachingLeaveRequest(Map<String, dynamic> j)
    : id = j['id'] as String,
      status = j['status'] as String,
      reasonCode = j['reasonCode'] as String,
      reasonDetail = j['reasonDetail'] as String,
      suggestedDate = j['suggestedDate'] as String,
      suggestedShift = (j['suggestedShift'] as num).toInt(),
      submittedAt = j['submittedAt'] as String,
      scheduledAt = j['scheduledAt'] as String,
      makeup = j['makeup'] == null
          ? null
          : LeaveSlot(Map<String, dynamic>.from(j['makeup'] as Map));
}

class TeachingLeaveDetail {
  final String lessonId, sectionCode, courseName, lecturerName, language;
  final LeaveSlot original;
  final TeachingLeaveRequest? request;
  final bool canReport, canSchedule;
  TeachingLeaveDetail(Map<String, dynamic> j)
    : lessonId = j['lessonId'] as String,
      sectionCode = j['sectionCode'] as String,
      courseName = j['courseName'] as String,
      lecturerName = j['lecturerName'] as String,
      language = j['language'] == 'en' ? 'en' : 'vi',
      original = LeaveSlot(Map<String, dynamic>.from(j['original'] as Map)),
      request = j['request'] == null
          ? null
          : TeachingLeaveRequest(
              Map<String, dynamic>.from(j['request'] as Map),
            ),
      canReport = j['canReport'] == true,
      canSchedule = j['canSchedule'] == true;
}

class TeachingLeavePageData {
  final List<TeachingLeaveDetail> items;
  final bool hasMore;
  final String language;
  TeachingLeavePageData(Map<String, dynamic> j)
    : items = (j['items'] as List)
          .map((v) => TeachingLeaveDetail(Map<String, dynamic>.from(v as Map)))
          .toList(),
      hasMore = j['hasMore'] == true,
      language = j['language'] == 'en' ? 'en' : 'vi';
}
