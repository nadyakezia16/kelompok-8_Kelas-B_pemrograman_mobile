
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/fcm_service.dart';
import '../../core/supabase/avatar_url_helper.dart';
import '../../core/supabase/supabase_config.dart';
import '../../models/profile.dart';
import '../../models/sign_up_result.dart';
import '../interfaces/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  final FcmService _fcmService;

  SupabaseAuthRepository(this._fcmService);

  SupabaseClient get _client => SupabaseConfig.client;

  // Inisialisasi FCM tanpa menghalangi autentikasi Supabase.
  Future<void> _initializeFcmSafely() async {
    try {
      await _fcmService.initialize();
    } catch (_) {
      // Kegagalan FCM tidak boleh menghalangi autentikasi.
    }
  }

  // Unregister FCM tanpa menghalangi proses logout Supabase.
  Future<void> _unregisterFcmSafely() async {
    try {
      await _fcmService.unregister();
    } catch (_) {
      // Logout Supabase tetap dilanjutkan meskipun FCM gagal.
    }
  }

  Future<Profile> _profileFromResponse(
    Map<String, dynamic> response,
  ) async {
    final profile = Profile.fromJson(response);
    final avatarUrl = await AvatarUrlHelper.resolve(profile.avatarUrl);

    return Profile(
      id: profile.id,
      role: profile.role,
      fullName: profile.fullName,
      email: profile.email,
      phone: profile.phone,
      avatarUrl: avatarUrl,
      university: profile.university,
      major: profile.major,
      semester: profile.semester,
      bio: profile.bio,
      verificationStatus: profile.verificationStatus,
      verificationNote: profile.verificationNote,
    );
  }

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? university,
    String? major,
  }) async {
    if (role != 'student') {
      throw Exception('Registrasi hanya tersedia untuk mahasiswa.');
    }

    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: 'com.magangin.magangin://login-callback',
      data: {
        'full_name': fullName,
        'role': 'student',
        'university': university,
        'major': major,
      },
    );

    final user = response.user;

    if (user == null) {
      throw Exception('Registrasi gagal. Silakan coba kembali.');
    }

    // Pengguna harus mengonfirmasi email jika session belum tersedia.
    if (response.session == null) {
      return const SignUpResult(
        requiresEmailConfirmation: true,
      );
    }

    final profileResponse = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (profileResponse == null) {
      throw Exception(
        'Akun berhasil dibuat, tetapi profil belum tersedia.',
      );
    }

    final profile = await _profileFromResponse(profileResponse);

    if (profile.role == 'student') {
      await _initializeFcmSafely();
    }

    return SignUpResult(
      profile: profile,
      requiresEmailConfirmation: false,
    );
  }

  @override
  Future<Profile> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;

    if (user == null) {
      throw Exception('Login gagal. Pengguna tidak ditemukan.');
    }

    final profileResponse = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (profileResponse == null) {
      throw Exception('Profil pengguna tidak ditemukan.');
    }

    final profile = await _profileFromResponse(profileResponse);

    if (profile.role == 'student') {
      await _initializeFcmSafely();
    }

    return profile;
  }

  @override
  Future<void> resetPasswordForEmail({
    required String email,
  }) async {
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: 'com.magangin.magangin://login-callback',
    );
  }

  @override
  Future<void> updatePassword({
    required String newPassword,
  }) async {
    await _client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  @override
  Future<void> signOut() async {
    await _unregisterFcmSafely();
    await _client.auth.signOut();
  }

  @override
  Future<Profile?> currentProfile() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return null;
    }

    final response = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (response == null) {
      return null;
    }

    final profile = await _profileFromResponse(response);

    if (profile.role == 'student') {
      await _initializeFcmSafely();
    }

    return profile;
  }
}
