class AccountSettings {
  final String language;
  final bool generalNotifications, scheduleReminders, classChanges;
  const AccountSettings({this.language = 'vi', this.generalNotifications = true,
    this.scheduleReminders = false, this.classChanges = true});
  factory AccountSettings.fromJson(Map<String, dynamic> j) => AccountSettings(
    language: j['language'] == 'en' ? 'en' : 'vi',
    generalNotifications: j['generalNotifications'] as bool? ?? true,
    scheduleReminders: j['scheduleReminders'] as bool? ?? false,
    classChanges: j['classChanges'] as bool? ?? true);
  AccountSettings copyWith({String? language, bool? generalNotifications,
    bool? scheduleReminders, bool? classChanges}) => AccountSettings(
    language: language ?? this.language,
    generalNotifications: generalNotifications ?? this.generalNotifications,
    scheduleReminders: scheduleReminders ?? this.scheduleReminders,
    classChanges: classChanges ?? this.classChanges);
  Map<String, dynamic> toJson() => {'language': language,
    'generalNotifications': generalNotifications, 'scheduleReminders': scheduleReminders,
    'classChanges': classChanges};
}

class AccountProfile {
  final String uid, fullName, email, role;
  final String? studentCode, cohortClassCode, programCode, department, position,
    curriculumName, curriculumStatus;
  final int? requiredCredits, completedCredits;
  final AccountSettings settings;
  AccountProfile(Map<String, dynamic> j)
    : uid = j['uid'] as String, fullName = j['fullName'] as String,
      email = j['email'] as String, role = j['role'] as String,
      studentCode = j['studentCode'] as String?, cohortClassCode = j['cohortClassCode'] as String?,
      programCode = j['programCode'] as String?, department = j['department'] as String?,
      position = j['position'] as String?, curriculumName = j['curriculumName'] as String?,
      curriculumStatus = j['curriculumStatus'] as String?,
      requiredCredits = (j['requiredCredits'] as num?)?.toInt(),
      completedCredits = (j['completedCredits'] as num?)?.toInt(),
      settings = AccountSettings.fromJson(Map<String, dynamic>.from(j['settings'] as Map));
}
