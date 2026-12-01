import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../profile_ui.dart';

class ProfilePolicyView extends StatelessWidget {
  final String language, version;
  final VoidCallback onBack;
  const ProfilePolicyView({super.key, required this.language, required this.version, required this.onBack});
  String tr(String vi, String en) => profileText(language, vi, en);
  Widget _part(String title, String part) => Row(children: [
    Container(width: 4, height: 20, decoration: BoxDecoration(color: AppTheme.yellow, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 8), Expanded(child: Text(title, style: AppTheme.text(16, color: AppTheme.navy, weight: FontWeight.w700))),
    Text(part, style: AppTheme.text(11, color: AppTheme.muted)),
  ]);
  Widget _paragraph(String title, String body) => Padding(padding: const EdgeInsets.only(top: 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: AppTheme.text(14, color: AppTheme.navy, weight: FontWeight.w700)),
      const SizedBox(height: 4), Text(body, style: AppTheme.text(13, color: AppTheme.muted, height: 1.55)),
    ]));
  @override Widget build(BuildContext context) => Column(children: [
    ProfileHeader(tr('Điều khoản & chính sách', 'Terms & policies'), onBack: onBack),
    Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        profileCard([Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _part(tr('Điều khoản sử dụng', 'Terms of use'), tr('Phần 1', 'Part 1')),
          _paragraph(tr('1. Phạm vi', '1. Scope'), tr('Ứng dụng hỗ trợ sinh viên xem lịch học, đăng ký học phần, điểm danh và nhận thông báo từ trường.',
            'The app helps students view schedules, register for courses, check in and receive school notices.')),
          _paragraph(tr('2. Quy định sử dụng', '2. Use of your account'), tr('Dùng tài khoản email trường cấp, không chia sẻ mật khẩu hoặc mã điểm danh, không điểm danh hộ.',
            'Use your school account. Do not share passwords or attendance codes, or check in for someone else.')),
          _paragraph(tr('3. Đăng ký và đổi lớp', '3. Registration and class exchange'), tr('Đăng ký bổ sung không được hủy. Đổi lớp chỉ hoàn thành khi cả hai bên xác nhận.',
            'Supplemental registrations cannot be cancelled. Class exchanges require confirmation from both parties.')),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: AppTheme.pale)),
          _part(tr('Chính sách bảo mật', 'Privacy policy'), tr('Phần 2', 'Part 2')),
          _paragraph(tr('4. Dữ liệu thu thập', '4. Data collected'), tr('Họ tên, mã sinh viên, lớp, lịch học, kết quả điểm danh và kết quả học tập.',
            'Name, student ID, class, schedules, attendance records and academic results.')),
          _paragraph(tr('5. Mục đích sử dụng', '5. Purpose'), tr('Dữ liệu được sử dụng để vận hành các chức năng học tập và thông báo trong MyBAV.',
            'Data is used to operate MyBAV study and notification features.')),
          _paragraph(tr('6. Quyền của bạn', '6. Your requests'), tr('Liên hệ đơn vị quản lý hệ thống để yêu cầu xem hoặc chỉnh sửa dữ liệu cá nhân.',
            'Contact the system administrator to request access to or correction of your personal information.')),
        ]))]),
      ]))),
  ]);
}
