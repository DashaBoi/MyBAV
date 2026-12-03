import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../widgets/auth_widgets.dart';
import 'forgot_pasword_page.dart';

class LoginPage extends StatefulWidget {
  final String roleGroup;
  final ValueChanged<AppUser> onAuthenticated;

  const LoginPage({
    super.key,
    required this.roleGroup,
    required this.onAuthenticated,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _service = AuthService();

  bool _loading = false;
  bool _hidden = true;
  String? _error;

  void _clearError(String _) {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  Future<void> _login() async {
    if (_loading) return;

    final email = _email.text.trim();

    if (email.isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Vui lòng nhập email và mật khẩu.');
      return;
    }

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Email không hợp lệ.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await _service.signIn(
        email: email,
        password: _password.text,
      );

      final matchesRole = widget.roleGroup == 'student'
          ? profile.role == 'student'
          : {'lecturer', 'admin'}.contains(profile.role);

      if (!matchesRole) {
        await _service.signOut();
        throw const AuthServiceException(
          'Tài khoản không thuộc vai trò đã chọn.',
        );
      }

      if (!mounted) return;

      _password.clear();
      widget.onAuthenticated(profile);
    } on AuthServiceException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.message == 'Email hoặc mật khẩu không đúng.'
            ? 'Sai email hoặc mật khẩu'
            : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không đăng nhập được. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      buttonLabel: 'Đăng nhập',
      loading: _loading,
      onPressed: _login,
      bottom: TextButton(
        onPressed: _loading ? null : () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 32),
        ),
        child: Text(
          'Quay lại',
          style: AppTheme.text(14, weight: FontWeight.w600).copyWith(
            color: Colors.white,
            decoration: TextDecoration.underline,
            decorationColor: Colors.white,
          ),
        ),
      ),
      children: [
        const AuthLogo(),
        const SizedBox(height: 10),
        const AuthHeading(
          title: 'Đăng nhập',
          subtitle: 'Dùng email để đăng nhập',
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              AuthField(
                label: 'Email',
                hint: 'email@hvnh.edu.vn',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                trailing: const AuthIcon('email'),
                enabled: !_loading,
                invalid: _error != null,
                onChanged: _clearError,
              ),
              const SizedBox(height: 17),
              AuthField(
                label: 'Mật khẩu',
                hint: 'Nhập mật khẩu',
                controller: _password,
                enabled: !_loading,
                obscure: _hidden,
                invalid: _error != null,
                onChanged: _clearError,
                trailing: IconButton(
                  tooltip: _hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  onPressed: _loading
                      ? null
                      : () => setState(() => _hidden = !_hidden),
                  icon: _hidden
                      ? const AuthIcon('lock')
                      : const Icon(
                          Icons.visibility_outlined,
                          size: 22,
                          color: AppTheme.navy,
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ForgotPasswordPage(
                                initialEmail: _email.text.trim(),
                              ),
                            ),
                          );
                        },
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                  ),
                  child: Text(
                    'Quên mật khẩu?',
                    style:
                        AppTheme.text(
                          13,
                          color: AppTheme.yellow,
                          weight: FontWeight.w600,
                        ).copyWith(
                          decoration: TextDecoration.underline,
                          decorationColor: AppTheme.yellow,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 22),
          AuthError(
            message: _error!,
            detail: _error == 'Sai email hoặc mật khẩu'
                ? 'Vui lòng kiểm tra lại thông tin và thử lại.'
                : null,
          ),
        ],
      ],
    );
  }
}
