class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final String role;

  const AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.role,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final uid = json['uid'];
    final fullName = json['fullName'];
    final email = json['email'];
    final role = json['role'];

    if (uid is! String ||
        uid.isEmpty ||
        fullName is! String ||
        email is! String ||
        role is! String ||
        !{'student', 'lecturer', 'admin'}.contains(role)) {
      throw const FormatException(
        'Hồ sơ tài khoản thiếu thông tin hoặc không hợp lệ.',
      );
    }

    return AppUser(
      uid: uid,
      fullName: fullName,
      email: email,
      role: role,
    );
  }
}