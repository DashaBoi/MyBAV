import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/auth_widgets.dart';

class ResetPasswordPage extends StatefulWidget {
  final String code;

  const ResetPasswordPage({
    super.key,
    required this.code,
  });

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _service = AuthService();

  bool _checking = true;
  bool _validCode = false;
  bool _loading = false;
  bool _success = false;
  bool _hidePassword = true;
  bool _hideConfirm = true;

  String? _error;
  String? _passwordError;
  String? _confirmError;

  @override
  void initState() {
    super.initState();
    _checkCode();
  }

  Future<void> _checkCode() async {
    try {
      await _service.verifyResetCode(widget.code);

      if (!mounted) return;
      setState(() => _validCode = true);
    } on AuthServiceException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không kiểm tra được liên kết. Thử lại sau.');
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  void _backToLogin() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _submit() async {
    if (_loading || !_validCode) return;

    final password = _password.text;

    final strongEnough = password.length >= 8 &&
        RegExp(r'[a-zA-Z]').hasMatch(password) &&
        RegExp(r'[0-9]').hasMatch(password);

    setState(() {
      _error = null;
      _passwordError = strongEnough
          ? null
          : 'Mật khẩu cần tối thiểu 8 ký tự, gồm cả chữ và số.';
      _confirmError = password == _confirm.text
          ? null
          : 'Mật khẩu xác nhận không khớp.';
    });

    if (_passwordError != null || _confirmError != null) return;

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    try {
      await _service.resetPassword(
        code: widget.code,
        password: password,
      );

      if (!mounted) return;

      _password.clear();
      _confirm.clear();

      setState(() => _success = true);
    } on AuthServiceException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không đổi được mật khẩu. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Widget _visibilityButton({
    required bool hidden,
    required VoidCallback toggle,
  }) {
    return IconButton(
      tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
      onPressed: _loading ? null : toggle,
      icon: hidden
          ? const AuthIcon('eye_off')
          : const Icon(
        Icons.visibility_outlined,
        size: 22,
        color: AppTheme.navy,
      ),
    );
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_success) {
      return AuthPage(
        buttonLabel: 'Quay lại',
        onPressed: _backToLogin,
        children: [
          const SizedBox(height: 149.5),
          Center(
            child: Container(
              width: 96,
              height: 96,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: AppTheme.yellow,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: AuthIcon('success', size: 36),
                ),
              ),
            ),
          ),
          const SizedBox(height: 25),
          const AuthHeading(
            title: 'Đổi mật khẩu thành công',
            subtitle: 'Bạn có thể dùng mật khẩu mới để '
                'đăng nhập vào ứng dụng.',
          ),
        ],
      );
    }

    final hasValidationError =
        _passwordError != null || _confirmError != null;

    return AuthPage(
      buttonLabel: 'Đổi mật khẩu',
      loading: _checking || _loading,
      onPressed: _validCode ? _submit : null,
      bottom: AuthBackLink(
        onPressed: _loading ? null : _backToLogin,
      ),
      children: [
        const SizedBox(height: 87),
        const AuthHeading(
          title: 'Đặt mật khẩu mới',
          subtitle: 'Nhập mật khẩu mới cho tài khoản của bạn.',
        ),
        SizedBox(height: hasValidationError ? 37 : 77),
        AuthField(
          label: 'Mật khẩu mới',
          hint: 'Nhập mật khẩu mới',
          controller: _password,
          obscure: _hidePassword,
          enabled: _validCode && !_loading,
          invalid: _passwordError != null,
          trailing: _visibilityButton(
            hidden: _hidePassword,
            toggle: () {
              setState(() => _hidePassword = !_hidePassword);
            },
          ),
          onChanged: (_) {
            if (_passwordError != null) {
              setState(() => _passwordError = null);
            }
          },
        ),
        const SizedBox(height: 7),
        if (_passwordError != null)
          AuthError(message: _passwordError!, compact: true)
        else
          Text(
            'Tối thiểu 8 ký tự, gồm cả chữ và số.',
            style: AppTheme.text(
              12,
              color: const Color(0xFFE33639),
              weight: FontWeight.w600,
            ),
          ),
        const SizedBox(height: 20),
        AuthField(
          label: 'Xác nhận mật khẩu',
          hint: 'Nhập lại mật khẩu mới',
          controller: _confirm,
          obscure: _hideConfirm,
          enabled: _validCode && !_loading,
          invalid: _confirmError != null,
          trailing: _visibilityButton(
            hidden: _hideConfirm,
            toggle: () {
              setState(() => _hideConfirm = !_hideConfirm);
            },
          ),
          onChanged: (_) {
            if (_confirmError != null) {
              setState(() => _confirmError = null);
            }
          },
        ),
        if (_confirmError != null) ...[
          const SizedBox(height: 7),
          AuthError(message: _confirmError!, compact: true),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          AuthError(message: _error!),
        ],
      ],
    );
  }
}