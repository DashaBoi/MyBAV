import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/auth_widgets.dart';

class ForgotPasswordPage extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  late final TextEditingController _email;
  final _service = AuthService();

  bool _loading = false;
  bool _sent = false;
  String? _error;

  int _seconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  void _startCooldown() {
    _timer?.cancel();
    _seconds = 30;

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() => _seconds--);

      if (_seconds <= 0) {
        timer.cancel();
      }
    });
  }

  Future<void> _send() async {
    if (_loading || _seconds > 0) return;

    final email = _email.text.trim();

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Vui lòng nhập email hợp lệ.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _service.sendResetEmail(email);

      if (!mounted) return;

      setState(() {
        _sent = true;
        _startCooldown();
      });
    } on AuthServiceException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không gửi được yêu cầu. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      buttonLabel: _seconds > 0
          ? 'Gửi lại sau ${_seconds}s'
          : _sent
          ? 'Gửi lại'
          : 'Tiếp theo',
      loading: _loading,
      onPressed: _seconds > 0 ? null : _send,
      bottom: AuthBackLink(
        onPressed: _loading ? null : () => Navigator.of(context).pop(),
      ),
      children: [
        const SizedBox(height: 87),
        const AuthHeading(
          title: 'Quên mật khẩu',
          subtitle:
              'Nhập email của bạn, bạn sẽ nhận được link '
              'xác nhận qua email để đặt lại mật khẩu.',
        ),
        const SizedBox(height: 56),
        AuthField(
          label: 'Email',
          hint: 'email@hvnh.edu.vn',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          trailing: const AuthIcon('reset_email'),
          enabled: !_loading && _seconds == 0,
          highlighted: false,
          invalid: _error != null,
          onChanged: (_) {
            setState(() {
              _sent = false;
              _error = null;
            });
          },
        ),
        if (_sent) ...[
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.pale,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gửi liên kết thành công',
                  style: AppTheme.text(
                    11,
                    color: AppTheme.muted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hãy kiểm tra trong email của bạn',
                  style: AppTheme.text(
                    13,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          AuthError(message: _error!),
        ],
      ],
    );
  }
}
