import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_config.dart';
import '../../models/application.dart';
import '../../models/status_history.dart';
import '../interfaces/application_repository.dart';

class SupabaseApplicationRepository implements ApplicationRepository {
  SupabaseClient get _client => SupabaseConfig.client;

  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    return user.id;
  }

  static const String _applicationSelect =
      '*, job:jobs(*, company:companies(*))';

  @override
  Future<Application> apply({
    required String jobId,
    required String cvDocumentId,
    String? coverLetterDocumentId,
    String? message,
  }) async {
    final userId = _userId;

    // 1. Periksa status verifikasi mahasiswa.
    final profile = await _client
        .from('profiles')
        .select('verification_status')
        .eq('id', userId)
        .maybeSingle();

    if (profile == null || profile['verification_status'] != 'verified') {
      throw Exception(
        'Akun mahasiswa belum terverifikasi. '
        'Kamu belum dapat melamar magang.',
      );
    }

    // 2. Pastikan lowongan tersedia dan sudah dipublikasikan.
    final job = await _client
        .from('jobs')
        .select('id, status')
        .eq('id', jobId)
        .maybeSingle();

    if (job == null || job['status'] != 'published') {
      throw Exception('Lowongan tidak tersedia atau sudah ditutup.');
    }

    // 3. Pastikan CV milik mahasiswa dan bertipe CV.
    final cv = await _client
        .from('documents')
        .select('id')
        .eq('id', cvDocumentId)
        .eq('profile_id', userId)
        .eq('document_type', 'cv')
        .maybeSingle();

    if (cv == null) {
      throw Exception('CV tidak ditemukan atau bukan milikmu.');
    }

    // 4. Cari KHS terbaru milik mahasiswa.
    // KHS bersifat opsional jika belum tersedia.
    final khs = await _client
        .from('documents')
        .select('id')
        .eq('profile_id', userId)
        .eq('document_type', 'khs')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    // 5. Cegah mahasiswa melamar lowongan yang sama dua kali.
    final existingApplication = await _client
        .from('applications')
        .select('id')
        .eq('student_id', userId)
        .eq('job_id', jobId)
        .maybeSingle();

    if (existingApplication != null) {
      throw Exception('Kamu sudah pernah mengirim lamaran untuk lowongan ini.');
    }

    // 6. Simpan lamaran sesuai kolom database.
    // cover_letter_document_id tidak dikirim karena
    // kolom tersebut belum tersedia di database.
    final response = await _client
        .from('applications')
        .insert({
          'job_id': jobId,
          'student_id': userId,
          'cv_document_id': cvDocumentId,
          'khs_document_id': khs?['id'],
          'cover_letter': message,
          'status': 'submitted',
        })
        .select(_applicationSelect)
        .single();

    final application = Application.fromJson(response);

    // 7. Catat status awal lamaran.
    await _client.from('application_status_history').insert({
      'application_id': application.id,
      'status': 'submitted',
    });

    return application;
  }

  @override
  Future<List<Application>> getMyApplications() async {
    final response = await _client
        .from('applications')
        .select(_applicationSelect)
        .eq('student_id', _userId)
        .order('applied_at', ascending: false);

    return (response as List)
        .map((item) => Application.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<StatusHistory>> getHistory(String applicationId) async {
    final response = await _client
        .from('application_status_history')
        .select()
        .eq('application_id', applicationId)
        .order('changed_at', ascending: true);

    return (response as List)
        .map((item) => StatusHistory.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> cancelApplication(String id) async {
    final userId = _userId;

    // 1. Pastikan lamaran milik mahasiswa yang login.
    final application = await _client
        .from('applications')
        .select('id, status')
        .eq('id', id)
        .eq('student_id', userId)
        .maybeSingle();

    if (application == null) {
      throw Exception('Lamaran tidak ditemukan.');
    }

    // 2. Hanya lamaran berstatus submitted yang dapat dibatalkan.
    if (application['status'] != 'submitted') {
      throw Exception(
        'Lamaran hanya dapat dibatalkan ketika '
        'status masih submitted.',
      );
    }

    // 3. Ubah status menjadi withdrawn.
    final updatedApplication = await _client
        .from('applications')
        .update({
          'status': 'withdrawn',
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', id)
        .eq('student_id', userId)
        .select('id')
        .maybeSingle();

    if (updatedApplication == null) {
      throw Exception('Gagal membatalkan lamaran.');
    }

    // 4. Catat pembatalan pada riwayat.
    await _client.from('application_status_history').insert({
      'application_id': id,
      'status': 'withdrawn',
    });
  }
}
