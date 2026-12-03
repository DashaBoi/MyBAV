import 'package:mybav/core/localization/localized_value.dart';

class SwapSlot {
  final int weekday, shift;
  SwapSlot(Map<String, dynamic> j)
    : weekday = (j['weekday'] as num).toInt(),
      shift = (j['shift'] as num).toInt();
}

class SwapSection {
  final String id,
      code,
      courseId,
      courseCode,
      courseName,
      courseNameEn,
      termId,
      lecturerName;
  final int credits;
  final List<int> rounds;
  final List<SwapSlot> schedule;
  SwapSection(Map<String, dynamic> j)
    : id = j['id'],
      code = j['sectionCode'],
      courseId = j['courseId'],
      courseCode = j['courseCode'],
      courseName = j['courseName'],
      courseNameEn = translatedValue(j, 'courseName'),
      termId = j['termId'],
      credits = (j['credits'] as num).toInt(),
      lecturerName = j['lecturerName'],
      rounds = (j['rounds'] as List).map((n) => (n as num).toInt()).toList(),
      schedule = (j['schedule'] as List)
          .map((v) => SwapSlot(Map<String, dynamic>.from(v)))
          .toList();
  String name(String language) =>
      language == 'en' && courseNameEn.isNotEmpty ? courseNameEn : courseName;
}

SwapSection? swapSection(Object? j) =>
    j == null ? null : SwapSection(Map<String, dynamic>.from(j as Map));

class SwapPost {
  final String id, ownerId, ownerName, status, reason;
  final SwapSection? from, to;
  final DateTime createdAt, expiresAt;
  final DateTime? completedAt;
  final bool canPropose;
  final int pendingCount;
  SwapPost(Map<String, dynamic> j)
    : id = j['id'],
      ownerId = j['ownerId'],
      ownerName = j['ownerName'],
      status = j['status'],
      reason = j['reason'],
      from = swapSection(j['from']),
      to = swapSection(j['to']),
      createdAt = DateTime.parse(j['createdAt']),
      expiresAt = DateTime.parse(j['expiresAt']),
      completedAt = DateTime.tryParse(j['completedAt'] ?? ''),
      canPropose = j['canPropose'] == true,
      pendingCount = (j['pendingCount'] as num).toInt();
}

class SwapProposal {
  final String id, postId, ownerId, proposerId, proposerName, status, reason;
  final SwapSection? from, to;
  final DateTime createdAt, expiresAt;
  final DateTime? completedAt;
  final bool canConfirm;
  SwapProposal(Map<String, dynamic> j)
    : id = j['id'],
      postId = j['postId'],
      ownerId = j['ownerId'],
      proposerId = j['proposerId'],
      proposerName = j['proposerName'],
      status = j['status'],
      reason = j['reason'],
      from = swapSection(j['from']),
      to = swapSection(j['to']),
      createdAt = DateTime.parse(j['createdAt']),
      expiresAt = DateTime.parse(j['expiresAt']),
      completedAt = DateTime.tryParse(j['completedAt'] ?? ''),
      canConfirm = j['canConfirm'] == true;
}

class SwapPageData {
  final String language;
  final DateTime now;
  final List<SwapPost> posts;
  final List<SwapProposal> proposals;
  final List<SwapSection> sources, targets;
  SwapPageData(Map<String, dynamic> j)
    : language = j['language'] == 'en' ? 'en' : 'vi',
      now = DateTime.parse(j['now']),
      posts = (j['posts'] as List)
          .map((v) => SwapPost(Map<String, dynamic>.from(v)))
          .toList(),
      proposals = (j['proposals'] as List)
          .map((v) => SwapProposal(Map<String, dynamic>.from(v)))
          .toList(),
      sources = (j['sources'] as List)
          .map((v) => SwapSection(Map<String, dynamic>.from(v)))
          .toList(),
      targets = (j['targets'] as List)
          .map((v) => SwapSection(Map<String, dynamic>.from(v)))
          .toList();
}

class SwapEvaluation {
  final bool allowed;
  final String reason;
  final SwapSection? from, to;
  SwapEvaluation(Map<String, dynamic> j)
    : allowed = j['allowed'] == true,
      reason = j['reason'],
      from = swapSection(j['from']),
      to = swapSection(j['to']);
}

class SwapResult {
  final String id, code, reason;
  SwapResult(Map<String, dynamic> j)
    : id = j['id'],
      code = j['code'],
      reason = j['reason'];
}
