import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../profile_ui.dart';
import '../services/account_service.dart';

class ChangePasswordForm extends StatefulWidget {
  final String ownerUid, language;
  final VoidCallback onBack;
  final ValueChanged<bool> onBusy;
  const ChangePasswordForm({super.key, required this.ownerUid, required this.language,
    required this.onBack, required this.onBusy});
  @override State<ChangePasswordForm> createState() => _ChangePasswordFormState();
}
class _ChangePasswordFormState extends State<ChangePasswordForm> {
  final _current = TextEditingController(), _next = TextEditingController(), _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _visible = [false, false, false];
  bool _busy = false;
  String? _currentError, _nextError;
  String tr(String vi, String en) => profileText(widget.language, vi, en);
  @override void dispose() { _current.dispose(); _next.dispose(); _confirm.dispose(); super.dispose(); }
  void _setBusy(bool value) { setState(() => _busy = value); widget.onBusy(value); }

  Future<void> _save() async {
    if (_busy) return;
    setState(() { _currentError = null; _nextError = null; });
    if (!_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _setBusy(true);
    var saved = false;
    try {
      await AccountService(widget.ownerUid).changePassword(_current.text, _next.text);
      saved = true;
    } on AuthException catch (e) {
      if (!mounted) return;
      final code = e.code;
      if ({'wrong-password', 'invalid-credential', 'INVALID_LOGIN_CREDENTIALS'}.contains(code)) {
        setState(() => _currentError = tr('Mật khẩu hiện tại không đúng.', 'The current password is incorrect.'));
      } else if (code == 'weak-password' || code == 'password-does-not-meet-requirements') {
        setState(() => _nextError = tr('Mật khẩu chưa đáp ứng yêu cầu bảo mật.', 'The password does not meet the security requirements.'));
      } else {
        profileNotice(context, code == 'too-many-requests'
          ? tr('Bạn thao tác quá nhiều lần. Vui lòng thử lại sau.', 'Too many attempts. Please try again later.')
          : tr('Không thể đổi mật khẩu. Vui lòng thử lại.', 'Could not change your password. Please try again.'));
      }
    } catch (_) {
      if (mounted) profileNotice(context, tr('Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.', 'Something went wrong. Please try again later.'));
    } finally {
      if (mounted) _setBusy(false);
    }
    if (!mounted || !saved) return;
    _current.clear(); _next.clear(); _confirm.clear();
    profileNotice(context, tr('Đổi mật khẩu thành công.', 'Password updated successfully.'));
    widget.onBack();
  }

  Future<void> _forgot() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('Quên mật khẩu hiện tại?', 'Forgot your current password?'),
        style: AppTheme.text(18, color: AppTheme.navy, weight: FontWeight.w700)),
      content: Text(tr('Gửi liên kết đặt lại mật khẩu đến email tài khoản của bạn?',
        'Send a password reset link to your account email?'), style: AppTheme.text(13, color: AppTheme.muted)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Hủy', 'Cancel'))),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Gửi liên kết', 'Send link')))]));
    if (!mounted || accepted != true) return;
    _setBusy(true);
    try {
      await AccountService(widget.ownerUid).resetPassword();
      if (mounted) profileNotice(context, tr('Đã gửi liên kết đặt lại mật khẩu qua email.', 'Password reset email sent.'));
    } catch (_) {
      if (mounted) profileNotice(context, tr('Không thể gửi email. Vui lòng thử lại sau.', 'Could not send the email. Please try again later.'));
    } finally { if (mounted) _setBusy(false); }
  }

  Widget _field(String label, String hint, TextEditingController controller, int index,
      {String? error, String? helper, String? Function(String?)? validator}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: AppTheme.text(12, color: AppTheme.navy, weight: FontWeight.w600)),
      const SizedBox(height: 6),
      TextFormField(controller: controller, enabled: !_busy, obscureText: !_visible[index],
        autocorrect: false, enableSuggestions: false, keyboardType: TextInputType.visiblePassword,
        textInputAction: index == 2 ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: index == 2 ? (_) => _save() : null,
        style: AppTheme.text(14, color: AppTheme.navy), validator: validator,
        onChanged: (_) { if (_currentError != null || _nextError != null) setState(() { _currentError = null; _nextError = null; }); },
        decoration: InputDecoration(hintText: hint, errorText: error, errorMaxLines: 3,
          hintStyle: AppTheme.text(14, color: AppTheme.hint), helperText: helper, helperMaxLines: 2,
          helperStyle: AppTheme.text(11, color: AppTheme.muted),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCDCE2))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCDCE2))),
          suffixIcon: IconButton(tooltip: tr('Ẩn/hiện mật khẩu', 'Show/hide password'),
            onPressed: _busy ? null : () => setState(() => _visible[index] = !_visible[index]),
            icon: _visible[index] ? const Icon(Icons.visibility_outlined, color: AppTheme.navy, size: 22)
              : SizedBox(width: 22, height: 22, child: Center(child: profileIcon('eye_off', 20.3333, height: 18.5)))))),
    ]);

  @override Widget build(BuildContext context) => Column(children: [
    ProfileHeader(tr('Đổi mật khẩu', 'Change password'), onBack: _busy ? null : widget.onBack),
    Expanded(child: SingleChildScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('Nhập mật khẩu hiện tại và mật khẩu mới của bạn.', 'Enter your current and new passwords.'),
          style: AppTheme.text(13, color: AppTheme.muted)),
        const SizedBox(height: 12),
        profileCard([Padding(padding: const EdgeInsets.all(16), child: Form(key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field(tr('Mật khẩu hiện tại', 'Current password'), tr('Nhập mật khẩu hiện tại', 'Enter current password'), _current, 0,
              error: _currentError, validator: (v) => v == null || v.isEmpty ? tr('Vui lòng nhập mật khẩu hiện tại.', 'Enter your current password.') : null),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _busy ? null : _forgot,
              child: Text(tr('Quên mật khẩu hiện tại?', 'Forgot your current password?'),
                style: AppTheme.text(12, color: AppTheme.navy, weight: FontWeight.w700).copyWith(decoration: TextDecoration.underline)))),
            _field(tr('Mật khẩu mới', 'New password'), tr('Nhập mật khẩu mới', 'Enter new password'), _next, 1,
              error: _nextError, helper: tr('Tối thiểu 8 ký tự, gồm cả chữ và số.', 'At least 8 characters, including letters and numbers.'),
              validator: (v) {
                if (v == null || v.length < 8 || !RegExp(r'[a-zA-ZÀ-ỹ]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
                  return tr('Mật khẩu cần ít nhất 8 ký tự, gồm chữ và số.', 'Use at least 8 characters with letters and numbers.');
                }
                return v == _current.text ? tr('Mật khẩu mới phải khác mật khẩu hiện tại.', 'Choose a different password.') : null;
              }),
            const SizedBox(height: 12),
            _field(tr('Xác nhận mật khẩu mới', 'Confirm new password'), tr('Nhập lại mật khẩu mới', 'Re-enter new password'), _confirm, 2,
              validator: (v) => v != _next.text || v == null || v.isEmpty ? tr('Mật khẩu xác nhận không khớp.', 'Passwords do not match.') : null),
          ])))]),
        const SizedBox(height: 12),
        profileAction(_busy ? tr('Đang xử lý…', 'Please wait…') : tr('Lưu mật khẩu mới', 'Save new password'), _busy ? null : _save),
      ]))),
  ]);
}
