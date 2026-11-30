import '../../models/profile.dart';
import '../../models/sign_up_result.dart';

abstract class AuthRepository {
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? university,
    String? major,
  });

  Future<Profile> signIn({required String email, required String password});

  Future<void> resetPasswordForEmail({
    required String email,
  });

  Future<void> updatePassword({
    required String newPassword,
  });

  Future<void> signOut();

  Future<Profile?> currentProfile();
}
