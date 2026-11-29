import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

class TestLoginPage extends StatefulWidget {
  const TestLoginPage({super.key});

  @override
  State<TestLoginPage> createState() => _TestLoginPageState();
}

class _TestLoginPageState extends State<TestLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  String _result = '';

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _result = '';
    });

    try {
      final credential =
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );

      final token = await credential.user?.getIdToken();

      if (token == null) {
        throw Exception('Không lấy được token đăng nhập.');
      }

      final response = await http.get(
        Uri.parse('http://10.0.2.2:8080/api/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      final body = utf8.decode(response.bodyBytes);

      if (!mounted) return;

      setState(() {
        _result = 'HTTP ${response.statusCode}\n$body';
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _result = 'Lỗi đăng nhập Firebase: ${e.code}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _result = 'Lỗi gọi backend: $e';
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
      appBar: AppBar(title: const Text('Thử đăng nhập MyBAV')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Mật khẩu'),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _login,
            child: Text(_loading ? 'Đang kiểm tra...' : 'Đăng nhập'),
          ),
          const SizedBox(height: 20),
          SelectableText(_result),
        ],
      ),
    );
  }
}