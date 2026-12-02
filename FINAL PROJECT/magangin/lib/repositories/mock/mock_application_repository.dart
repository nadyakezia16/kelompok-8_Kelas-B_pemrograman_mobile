import '../../core/utils/khs_verification_helper.dart';
import '../../models/application.dart';
import '../../models/profile.dart';
import '../../models/status_history.dart';
import '../interfaces/application_repository.dart';
import '../interfaces/auth_repository.dart';
import '../interfaces/document_repository.dart';
import '../interfaces/job_repository.dart';

class MockApplicationRepository implements ApplicationRepository {
  MockApplicationRepository({
    List<Application>? sharedApplications,
    List<StatusHistory>? sharedHistory,
    this._documentRepository,
    this._authRepository,
    this._jobRepository,
  }) : _applications = sharedApplications ?? [],
       _history = sharedHistory ?? [];

  final List<Application> _applications;
  final List<StatusHistory> _history;
  final DocumentRepository? _documentRepository;
  final AuthRepository? _authRepository;
  final JobRepository? _jobRepository;

  List<Application> get applications => _applications;

  @override
  Future<Application> apply({
    required String jobId,
    String? cvDocumentId,
    String? coverLetterDocumentId,
    String? internshipLetterDocumentId,
    String? internshipProposalDocumentId,
    String? message,
  }) async {
    Profile? profile;

    if (_authRepository != null) {
      profile = await _authRepository.currentProfile();
      final profileBlockingMessage =
          KhsVerificationHelper.getProfileBlockingMessage(profile);
      if (profileBlockingMessage != null) {
        throw Exception(profileBlockingMessage);
      }
    }

    var requiredDocuments = const <String>[];
    if (_jobRepository != null) {
      final job = await _jobRepository.getJob(jobId);
      if (job == null) {
        throw Exception('Lowongan tidak ditemukan atau gagal dimuat.');
      }
      requiredDocuments = KhsVerificationHelper.normalizeRequiredDocuments(
        job.requiredDocuments,
      );
    }

    String? resolvedCvDocumentId;
    String? resolvedKhsDocumentId;
    String? resolvedLetterDocumentId;
    String? resolvedProposalDocumentId;

    if (_documentRepository != null) {
      final documents = await _documentRepository.listMyDocuments();

      final selectedDocumentIds = <String, String?>{
        if (requiredDocuments.contains('cv') && cvDocumentId != null)
          'cv': cvDocumentId,
        if (requiredDocuments.contains('internship_letter') &&
            internshipLetterDocumentId != null)
          'internship_letter': internshipLetterDocumentId,
        if (requiredDocuments.contains('internship_proposal') &&
            internshipProposalDocumentId != null)
          'internship_proposal': internshipProposalDocumentId,
      };

      final validation = KhsVerificationHelper.validateApplicationRequirements(
        requiredDocuments: requiredDocuments,
        documents: documents,
        profile: profile,
        selectedDocumentIds: selectedDocumentIds,
      );

      if (validation.documentBlockingMessage != null) {
        throw Exception(validation.documentBlockingMessage);
      }

      resolvedCvDocumentId =
          KhsVerificationHelper.resolveVerifiedLatestOptionalDocumentId(
            documents: documents,
            type: 'cv',
            requestedDocumentId: cvDocumentId,
            autoAttachLatest: requiredDocuments.contains('cv'),
          );

      resolvedKhsDocumentId =
          KhsVerificationHelper.resolveVerifiedLatestOptionalDocumentId(
            documents: documents,
            type: 'khs',
            autoAttachLatest: true,
          );

      resolvedLetterDocumentId =
          KhsVerificationHelper.resolveVerifiedLatestOptionalDocumentId(
            documents: documents,
            type: 'internship_letter',
            requestedDocumentId: internshipLetterDocumentId,
            autoAttachLatest: requiredDocuments.contains('internship_letter'),
          );

      resolvedProposalDocumentId =
          KhsVerificationHelper.resolveVerifiedLatestOptionalDocumentId(
            documents: documents,
            type: 'internship_proposal',
            requestedDocumentId: internshipProposalDocumentId,
            autoAttachLatest: requiredDocuments.contains('internship_proposal'),
          );
    } else if (requiredDocuments.isNotEmpty) {
      throw Exception(
        'Repositori dokumen tidak tersedia untuk memvalidasi persyaratan.',
      );
    }

    final alreadyApplied = _applications.any(
      (application) =>
          application.jobId == jobId &&
          application.studentId == 'student-001' &&
          application.status != 'cancelled',
    );

    if (alreadyApplied) {
      throw Exception('Kamu sudah pernah melamar lowongan ini.');
    }

    final now = DateTime.now();

    final application = Application(
      id: 'application-${now.microsecondsSinceEpoch}',
      jobId: jobId,
      studentId: 'student-001',
      cvDocumentId: resolvedCvDocumentId,
      khsDocumentId: resolvedKhsDocumentId,
      coverLetterDocumentId: coverLetterDocumentId,
      internshipLetterDocumentId: resolvedLetterDocumentId,
      internshipProposalDocumentId: resolvedProposalDocumentId,
      message: message,
      status: 'sent',
      createdAt: now,
      updatedAt: now,
    );

    _applications.add(application);

    _history.add(
      StatusHistory(
        id: 'history-${now.microsecondsSinceEpoch}',
        applicationId: application.id,
        status: 'sent',
        changedAt: now,
      ),
    );

    return application;
  }

  @override
  Future<List<Application>> getMyApplications() async {
    return List.unmodifiable(
      _applications.where(
        (application) => application.studentId == 'student-001',
      ),
    );
  }

  @override
  Future<List<StatusHistory>> getHistory(String applicationId) async {
    return List.unmodifiable(
      _history.where((item) => item.applicationId == applicationId),
    );
  }

  @override
  Future<void> cancelApplication(String id) async {
    final index = _applications.indexWhere(
      (application) => application.id == id,
    );

    if (index == -1) {
      throw Exception('Lamaran tidak ditemukan.');
    }

    final old = _applications[index];

    if (old.status != 'sent') {
      throw Exception(
        'Lamaran hanya dapat dibatalkan ketika status masih terkirim.',
      );
    }

    _applications[index] = Application(
      id: old.id,
      jobId: old.jobId,
      job: old.job,
      studentId: old.studentId,
      student: old.student,
      cvDocumentId: old.cvDocumentId,
      khsDocumentId: old.khsDocumentId,
      coverLetterDocumentId: old.coverLetterDocumentId,
      internshipLetterDocumentId: old.internshipLetterDocumentId,
      internshipProposalDocumentId: old.internshipProposalDocumentId,
      message: old.message,
      status: 'cancelled',
      companyNote: old.companyNote,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
    );

    _history.add(
      StatusHistory(
        id: 'history-${DateTime.now().microsecondsSinceEpoch}',
        applicationId: id,
        status: 'cancelled',
        changedAt: DateTime.now(),
      ),
    );
  }
}
