import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_config.dart';
import '../../core/utils/khs_verification_helper.dart';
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
        .select('id, verification_status, rejection_reason')
        .eq('id', documentId)
        .eq('profile_id', userId)
        .eq('document_type', type)
        .maybeSingle();
  }

  Future<Map<String, dynamic>?> _findLatestOwnedDocumentByType({
    required String userId,
    required String type,
  }) {
    return _client
        .from('documents')
        .select('id, verification_status, rejection_reason')
        .eq('profile_id', userId)
        .eq('document_type', type)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  Future<String?> _resolveDocumentIdForApply({
    required String userId,
    required String type,
    required bool isRequired,
    String? requestedDocumentId,
    bool autoAttachLatestWhenOptional = false,
  }) async {
    final label = KhsVerificationHelper.documentLabel(type);
    final latest = await _findLatestOwnedDocumentByType(
      userId: userId,
      type: type,
    );

    if (isRequired) {
      final error = KhsVerificationHelper.getRawDocumentBlockingMessage(
        type: type,
        exists: latest != null,
        verificationStatus: latest?['verification_status']?.toString(),
        rejectionReason: latest?['rejection_reason']?.toString(),
      );
      if (error != null) {
        throw Exception(error);
      }

      final latestId = latest!['id']?.toString();
      if (requestedDocumentId != null) {
        final trimmedId = requestedDocumentId.trim();
        if (trimmedId.isEmpty) {
          throw Exception(
            'Silakan pilih $label terbaru yang sudah terverifikasi.',
          );
        }

        if (trimmedId != latestId) {
          final owned = await _findOwnedDocument(
            documentId: trimmedId,
            userId: userId,
            type: type,
          );
          if (owned == null) {
            throw Exception('$label tidak ditemukan atau bukan milikmu.');
          }
          throw Exception(
            'Hanya $label terbaru yang terverifikasi yang dapat digunakan untuk melamar.',
          );
        }
      }

      return latestId;
    }

    // Dokumen opsional: tidak pernah memblokir, dan hanya dilampirkan bila merupakan dokumen terbaru yang verified.
    if (latest == null) {
      return null;
    }

    final latestStatus = KhsVerificationHelper.resolveRawDocumentStatus(
      latest['verification_status']?.toString(),
    );
    if (latestStatus != KhsStatus.verified) {
      return null;
    }

    final latestId = latest['id']?.toString();
    if (requestedDocumentId != null) {
      return requestedDocumentId.trim() == latestId ? latestId : null;
    }

    return autoAttachLatestWhenOptional ? latestId : null;
  }

  @override
  Future<Application> apply({
    required String jobId,
    String? cvDocumentId,
    String? coverLetterDocumentId,
    String? internshipLetterDocumentId,
    String? internshipProposalDocumentId,
    String? message,
  }) async {
    final userId = _userId;

    // 1. Pastikan akun mahasiswa sudah terverifikasi (terpisah dari dokumen lowongan).
    final profile = await _client
        .from('profiles')
        .select('verification_status')
        .eq('id', userId)
        .maybeSingle();

    final profileStatus = profile?['verification_status']
        ?.toString()
        .trim()
        .toLowerCase();

    if (profile == null || profileStatus != 'verified') {
      throw Exception(
        'Akun mahasiswa belum terverifikasi. '
        'Kamu belum dapat melamar magang.',
      );
    }

    // 2. Ambil status dan persyaratan dokumen lowongan (fail closed jika tidak ditemukan).
    final job = await _client
        .from('jobs')
        .select('id, status, required_documents')
        .eq('id', jobId)
        .maybeSingle();

    if (job == null || job['status'] != 'published') {
      throw Exception('Lowongan tidak tersedia atau sudah ditutup.');
    }

    final requiredDocuments = KhsVerificationHelper.normalizeRequiredDocuments(
      List<String>.from(job['required_documents'] as List? ?? []),
    );

    // Tolak jenis dokumen wajib yang tidak didukung secara fail-closed.
    for (final type in requiredDocuments) {
      if (!KhsVerificationHelper.isSupportedDocumentType(type)) {
        throw Exception(
          'Jenis dokumen wajib "$type" belum didukung oleh sistem verifikasi.',
        );
      }
    }

    // 3. Validasi seluruh jenis dokumen secara seragam berdasarkan dokumen terbaru.
    final resolvedCvId = await _resolveDocumentIdForApply(
      userId: userId,
      type: 'cv',
      isRequired: requiredDocuments.contains('cv'),
      requestedDocumentId: cvDocumentId,
    );

    final resolvedKhsId = await _resolveDocumentIdForApply(
      userId: userId,
      type: 'khs',
      isRequired: requiredDocuments.contains('khs'),
      autoAttachLatestWhenOptional: true,
    );

    final resolvedLetterId = await _resolveDocumentIdForApply(
      userId: userId,
      type: 'internship_letter',
      isRequired: requiredDocuments.contains('internship_letter'),
      requestedDocumentId: internshipLetterDocumentId,
    );

    final resolvedProposalId = await _resolveDocumentIdForApply(
      userId: userId,
      type: 'internship_proposal',
      isRequired: requiredDocuments.contains('internship_proposal'),
      requestedDocumentId: internshipProposalDocumentId,
    );

    // 4. Cegah pengiriman lamaran ganda.
    final existingApplication = await _client
        .from('applications')
        .select('id')
        .eq('student_id', userId)
        .eq('job_id', jobId)
        .maybeSingle();

    if (existingApplication != null) {
      throw Exception('Kamu sudah pernah mengirim lamaran untuk lowongan ini.');
    }

    // 5. Simpan lamaran beserta referensi dokumen terbaru yang valid.
    final response = await _client
        .from('applications')
        .insert({
          'job_id': jobId,
          'student_id': userId,
          'cv_document_id': resolvedCvId,
          'khs_document_id': resolvedKhsId,
          'internship_letter_document_id': resolvedLetterId,
          'internship_proposal_document_id': resolvedProposalId,
          'cover_letter': message,
          'status': 'submitted',
        })
        .select(_applicationSelect)
        .single();

    final application = Application.fromJson(response);

    // 6. Catat status awal lamaran.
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
