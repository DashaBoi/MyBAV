import 'package:mybav/core/localization/app_language.dart';

class NoticeItem {
  final String id, notificationId, title, summary, type, category, source;
  final DateTime createdAt;
  final DateTime? readAt;
  NoticeItem(Map<String, dynamic> j)
    : id = j['id'],
      notificationId = j['notificationId'],
      title = j['title'],
      summary = j['summary'],
      type = j['type'],
      category = j['category'],
      source = j['source'],
      createdAt = DateTime.parse(j['createdAt']),
      readAt = DateTime.tryParse(j['readAt'] ?? '');
  bool get unread => readAt == null;
  bool get urgent =>
      type == 'lesson_cancelled' ||
      title.startsWith('[Khẩn]') ||
      title.startsWith('[Urgent]');
}

class NoticePage {
  final List<NoticeItem> items;
  final String? nextCursor;
  NoticePage(Map<String, dynamic> j)
    : items = (j['items'] as List)
          .map((e) => NoticeItem(Map<String, dynamic>.from(e)))
          .toList(),
      nextCursor = j['nextCursor'];
}

class NoticeAttachment {
  final String name, url, mimeType;
  NoticeAttachment(Map<String, dynamic> j)
    : name = j['name'],
      url = j['url'],
      mimeType = j['mimeType'];
  bool get image => mimeType.startsWith('image/');
}

class NoticeLesson {
  final String id,
      termId,
      date,
      sectionCode,
      courseName,
      lecturerName,
      room,
      status,
      note;
  final int shift;
  final List<int> rounds;
  NoticeLesson(Map<String, dynamic> j)
    : id = j['id'],
      termId = j['termId'],
      date = j['date'],
      sectionCode = j['sectionCode'],
      courseName = j['courseName'],
      lecturerName = j['lecturerName'],
      room = j['room'],
      status = j['status'],
      note = j['note'],
      shift = j['shift'],
      rounds = (j['rounds'] as List).map((n) => (n as num).toInt()).toList();
}

class NoticeDetail {
  final NoticeItem item;
  final String content;
  final List<NoticeAttachment> attachments;
  final NoticeLesson? lesson;
  NoticeDetail(Map<String, dynamic> j)
    : item = NoticeItem(Map<String, dynamic>.from(j['item'])),
      content = j['content'],
      attachments = (j['attachments'] as List)
          .map((e) => NoticeAttachment(Map<String, dynamic>.from(e)))
          .toList(),
      lesson = j['lesson'] == null
          ? null
          : NoticeLesson(Map<String, dynamic>.from(j['lesson']));
}

DateTime noticeVietnamTime(DateTime value) =>
    value.toUtc().add(const Duration(hours: 7));
String noticeDate(DateTime value) {
  final d = noticeVietnamTime(value);
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String noticeTime(DateTime value) {
  final d = noticeVietnamTime(value);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

bool noticeToday(DateTime value) {
  final d = noticeVietnamTime(value), now = noticeVietnamTime(DateTime.now());
  return d.year == now.year && d.month == now.month && d.day == now.day;
}
