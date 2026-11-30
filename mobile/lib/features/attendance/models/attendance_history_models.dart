class HistorySection {
  final String id,code,name,classes,term;
  HistorySection(Map<String,dynamic> j):id=j['id'],code=j['sectionCode'],name=j['courseName'],classes=j['cohortClasses'],term=j['termLabel'];
  String get title => '$code · $name';
}
class HistoryLesson {
  final String id,date,state;
  final int shift,checkedIn,total;
  final bool confirmed,sample;
  HistoryLesson(Map<String,dynamic> j):id=j['id'],date=j['date'],state=j['state'],shift=j['shift'],checkedIn=j['checkedIn'],total=j['total'],confirmed=j['confirmed'],sample=j['sample'];
  String get shortDate {final d=DateTime.parse(date);return '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}';}
}
class HistoryStudent {
  final String uid,name,code,cohort,status;
  final bool sample;
  HistoryStudent(Map<String,dynamic> j):uid=j['uid'],name=j['fullName'],code=j['studentCode'],cohort=j['cohortClass'],status=j['status'],sample=j['sample'];
}
class HistoryRoster {
  final String lessonId,name,date,revision;
  final int shift;
  final bool canEdit,confirmed;
  final List<HistoryStudent> students;
  HistoryRoster(Map<String,dynamic> j):lessonId=j['lessonId'],name=j['courseName'],date=j['date'],revision=j['revision'],shift=j['shift'],canEdit=j['canEdit'],confirmed=j['confirmed'],students=(j['students'] as List).map((e)=>HistoryStudent(Map<String,dynamic>.from(e))).toList();
}
