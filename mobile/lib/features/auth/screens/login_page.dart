import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _TestLoginPageState();
}

class _TestLoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _authService = AuthService();

  bool _loading = false;
  String _result = '';

  Future<void> _login() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() {
        _result = 'Vui lòng nhập email và mật khẩu.';
      });
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _result = '';
    });

    try {
      final user = await _authService.signIn(
        email: _email.text,
        password: _password.text,
      );

      if (!mounted) return;

      _password.clear();

      setState(() {
        _result = 'Đăng nhập thành công — HTTP 200\n'
            'Tên: ${user.fullName}\n'
            'Email: ${user.email}\n'
            'Vai trò: ${user.role}';
      });
    } on AuthServiceException catch (e) {
      if (!mounted) return;

      setState(() {
        _result = e.message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _result = 'Có lỗi xảy ra. Vui lòng thử lại.';
      });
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thử đăng nhập MyBAV'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _email,
            enabled: !_loading,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            enabled: !_loading,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Mật khẩu',
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _login,
            child: Text(
              _loading ? 'Đang đăng nhập...' : 'Đăng nhập',
            ),
          ),
          const SizedBox(height: 20),
          SelectableText(_result),
        ],
      ),
    );
  }
}