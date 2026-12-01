import 'package:firebase_auth/firebase_auth.dart'
    show FirebaseAuth, FirebaseAuthException, EmailAuthProvider;

typedef Auth = FirebaseAuth;
typedef AuthException = FirebaseAuthException;
class AccountService {
  final String ownerUid;
  AccountService(this.ownerUid);
  Future<void> changePassword(String current, String next) async {
    final user = Auth.instance.currentUser;
    if (user == null || user.uid != ownerUid || user.email == null) throw StateError('Account changed');
    final credential = EmailAuthProvider.credential(email: user.email!, password: current);
    await user.reauthenticateWithCredential(credential);
    if (Auth.instance.currentUser?.uid != ownerUid) throw StateError('Account changed');
    await user.updatePassword(next);
  }
  Future<void> resetPassword() async {
    final user = Auth.instance.currentUser;
    if (user == null || user.uid != ownerUid || user.email == null) throw StateError('Account changed');
    await Auth.instance.sendPasswordResetEmail(email: user.email!);
  }
}
