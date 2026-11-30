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

  Future<Map<String, dynamic>?> _findOwnedDocument({
    required String documentId,
    required String userId,
    required String type,
  }) {
    return _client
        .from('documents')
        .select('id')
        .eq('id', documentId)
        .eq('profile_id', userId)
        .eq('document_type', type)
        .maybeSingle();
  }

  @override
  Future<Application> apply({
    required String jobId,
    required String cvDocumentId,
    String? coverLetterDocumentId,
    String? internshipLetterDocumentId,
    String? internshipProposalDocumentId,
    String? message,
  }) async {
    final userId = _userId;

    // 1. Pastikan akun mahasiswa sudah terverifikasi.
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

    // 2. Ambil status dan persyaratan dokumen lowongan.
    final job = await _client
        .from('jobs')
        .select('id, status, required_documents')
        .eq('id', jobId)
        .maybeSingle();

    if (job == null || job['status'] != 'published') {
      throw Exception('Lowongan tidak tersedia atau sudah ditutup.');
    }

    final requiredDocuments = List<String>.from(
      job['required_documents'] as List? ?? [],
    );

    // 3. CV selalu wajib dan harus milik mahasiswa.
    final cv = await _findOwnedDocument(
      documentId: cvDocumentId,
      userId: userId,
      type: 'cv',
    );

    if (cv == null) {
      throw Exception('CV tidak ditemukan atau bukan milikmu.');
    }

    // 4. Ambil KHS terbaru milik mahasiswa.
    final khs = await _client
        .from('documents')
        .select('id')
        .eq('profile_id', userId)
        .eq('document_type', 'khs')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (requiredDocuments.contains('khs') && khs == null) {
      throw Exception('KHS wajib dilampirkan untuk lowongan ini.');
    }

    // 5. Validasi surat pengantar jika dipilih.
    if (internshipLetterDocumentId != null) {
      final letter = await _findOwnedDocument(
        documentId: internshipLetterDocumentId,
        userId: userId,
        type: 'internship_letter',
      );

      if (letter == null) {
        throw Exception('Surat pengantar tidak ditemukan atau bukan milikmu.');
      }
    }

    if (requiredDocuments.contains('internship_letter') &&
        internshipLetterDocumentId == null) {
      throw Exception('Surat pengantar wajib dilampirkan.');
    }

    // 6. Validasi proposal jika dipilih.
    if (internshipProposalDocumentId != null) {
      final proposal = await _findOwnedDocument(
        documentId: internshipProposalDocumentId,
        userId: userId,
        type: 'internship_proposal',
      );

      if (proposal == null) {
        throw Exception('Proposal tidak ditemukan atau bukan milikmu.');
      }
    }

    if (requiredDocuments.contains('internship_proposal') &&
        internshipProposalDocumentId == null) {
      throw Exception('Proposal magang wajib dilampirkan.');
    }

    // 7. Cegah pengiriman lamaran ganda.
    final existingApplication = await _client
        .from('applications')
        .select('id')
        .eq('student_id', userId)
        .eq('job_id', jobId)
        .maybeSingle();

    if (existingApplication != null) {
      throw Exception('Kamu sudah pernah mengirim lamaran untuk lowongan ini.');
    }

    // 8. Simpan lamaran beserta referensi dokumennya.
    final response = await _client
        .from('applications')
        .insert({
          'job_id': jobId,
          'student_id': userId,
          'cv_document_id': cvDocumentId,
          'khs_document_id': khs?['id'],
          'internship_letter_document_id': internshipLetterDocumentId,
          'internship_proposal_document_id': internshipProposalDocumentId,
          'cover_letter': message,
          'status': 'submitted',
        })
        .select(_applicationSelect)
        .single();

    final application = Application.fromJson(response);

    // 9. Catat status awal lamaran.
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

    final application = await _client
        .from('applications')
        .select('id, status')
        .eq('id', id)
        .eq('student_id', userId)
        .maybeSingle();

    if (application == null) {
      throw Exception('Lamaran tidak ditemukan.');
    }

    if (application['status'] != 'submitted') {
      throw Exception(
        'Lamaran hanya dapat dibatalkan ketika '
        'status masih submitted.',
      );
    }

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

    await _client.from('application_status_history').insert({
      'application_id': id,
      'status': 'withdrawn',
    });
  }
}
