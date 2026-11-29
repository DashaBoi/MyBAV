import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth, FirebaseAuthException;
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../models/app_user.dart';

typedef Auth = FirebaseAuth;
typedef AuthException = FirebaseAuthException;

class AuthService {
  final Auth _auth = Auth.instance;

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw const AuthServiceException(
          'Không lấy được tài khoản sau khi đăng nhập.',
        );
      }

      final token = await user.getIdToken();

      if (token == null || token.isEmpty) {
        throw const AuthServiceException(
          'Không lấy được thông tin xác thực.',
        );
      }

      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(ApiConfig.timeout);

      switch (response.statusCode) {
        case 200:
          final decoded = jsonDecode(
            utf8.decode(response.bodyBytes),
          );

          if (decoded is! Map<String, dynamic>) {
            throw const FormatException();
          }

          final profile = AppUser.fromJson(decoded);

          if (profile.uid != user.uid) {
            throw const AuthServiceException(
              'Hồ sơ trả về không khớp tài khoản đăng nhập.',
            );
          }

          return profile;

        case 401:
          throw const AuthServiceException(
            'Không xác thực được tài khoản. Hãy đăng nhập lại.',
          );

        case 403:
          throw const AuthServiceException(
            'Tài khoản chưa có hồ sơ hoặc đã bị khóa. '
                'Vui lòng liên hệ quản trị viên.',
          );

        default:
          throw AuthServiceException(
            'Backend đang gặp lỗi (${response.statusCode}). '
                'Vui lòng thử lại.',
          );
      }
    } on AuthException catch (e) {
      throw AuthServiceException(_firebaseErrorMessage(e.code));
    } on TimeoutException {
      throw const AuthServiceException(
        'Kết nối quá lâu. Kiểm tra mạng và backend.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'Không kết nối được backend. '
            'Kiểm tra backend đang chạy và địa chỉ kết nối.',
      );
    } on FormatException {
      throw const AuthServiceException(
        'Dữ liệu hồ sơ từ backend không hợp lệ.',
      );
    }
  }

  Future<void> signOut() {
    return _auth.signOut();
  }

  Future<void> sendResetEmail(String email) async {
    try {
      await _auth.setLanguageCode('vi');

      await _auth.sendPasswordResetEmail(
        email: email.trim(),
      );
    } on AuthException catch (e) {
      // Không xác nhận công khai email có tồn tại hay không.
      if (e.code == 'user-not-found') return;

      throw AuthServiceException(_resetErrorMessage(e.code));
    }
  }

  Future<void> verifyResetCode(String code) async {
    if (code.trim().isEmpty) {
      throw const AuthServiceException(
        'Liên kết không hợp lệ. Vui lòng yêu cầu liên kết mới.',
      );
    }

    try {
      await _auth.verifyPasswordResetCode(code);
    } on AuthException catch (e) {
      throw AuthServiceException(_resetErrorMessage(e.code));
    }
  }

  Future<void> resetPassword({
    required String code,
    required String password,
  }) async {
    try {
      await _auth.confirmPasswordReset(
        code: code,
        newPassword: password,
      );
    } on AuthException catch (e) {
      throw AuthServiceException(_resetErrorMessage(e.code));
    }
  }

  String _resetErrorMessage(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Email không hợp lệ.';

      case 'expired-action-code':
      case 'invalid-action-code':
        return 'Liên kết không hợp lệ hoặc đã hết hạn. '
            'Vui lòng yêu cầu liên kết mới.';

      case 'weak-password':
      case 'password-does-not-meet-requirements':
        return 'Mật khẩu chưa đáp ứng yêu cầu bảo mật.';

      case 'too-many-requests':
        return 'Bạn gửi yêu cầu quá nhiều lần. Vui lòng thử lại sau.';

      case 'network-request-failed':
        return 'Không kết nối được dịch vụ. Kiểm tra mạng.';

      default:
        return 'Không thực hiện được yêu cầu. Vui lòng thử lại.';
    }
  }
  String _firebaseErrorMessage(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Email không hợp lệ.';

      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'Email hoặc mật khẩu không đúng.';

      case 'user-disabled':
        return 'Tài khoản đã bị vô hiệu hóa.';

      case 'too-many-requests':
        return 'Bạn thử quá nhiều lần. Vui lòng đợi rồi thử lại.';

      case 'network-request-failed':
        return 'Không kết nối được Firebase. Kiểm tra mạng.';

      case 'operation-not-allowed':
        return 'Dự án chưa bật đăng nhập Email/Password.';

      default:
        return 'Không đăng nhập được. Vui lòng thử lại.';
    }
  }
}

class AuthServiceException implements Exception {
  final String message;

  const AuthServiceException(this.message);

  @override
  String toString() => message;
}

