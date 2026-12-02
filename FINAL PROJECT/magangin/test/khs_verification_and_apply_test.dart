import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:magangin/core/theme/app_theme.dart';
import 'package:magangin/core/utils/khs_verification_helper.dart';
import 'package:magangin/features/home/detail_job_screen.dart';
import 'package:magangin/features/home/job_view_mapper.dart';
import 'package:magangin/features/student_apply/apply_form_screen.dart';
import 'package:magangin/features/student_apply/documents_screen.dart';
import 'package:magangin/features/student_apply/submitted_application_screen.dart';
import 'package:magangin/models/company.dart';
import 'package:magangin/models/document_item.dart';
import 'package:magangin/models/job.dart';
import 'package:magangin/models/profile.dart';
import 'package:magangin/models/sign_up_result.dart';
import 'package:magangin/repositories/interfaces/application_repository.dart';
import 'package:magangin/repositories/interfaces/auth_repository.dart';
import 'package:magangin/repositories/interfaces/document_repository.dart';
import 'package:magangin/repositories/interfaces/job_repository.dart';
import 'package:magangin/repositories/interfaces/saved_job_repository.dart';
import 'package:magangin/repositories/mock/mock_application_repository.dart';
import 'package:magangin/repositories/mock/mock_document_repository.dart';
import 'package:magangin/repositories/mock/mock_job_repository.dart';
import 'package:magangin/repositories/mock/mock_saved_job_repository.dart';

class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository(this.profile);

  final Profile? profile;

  @override
  Future<Profile?> currentProfile() async => profile;

  @override
  Future<void> resetPasswordForEmail({required String email}) async {}

  @override
  Future<Profile> signIn({
    required String email,
    required String password,
  }) async {
    return profile!;
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? university,
    String? major,
  }) async {
    return SignUpResult(profile: profile, requiresEmailConfirmation: false);
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {}
}

class _FailingJobRepository implements JobRepository {
  _FailingJobRepository({this.throwError = false});

  final bool throwError;

  @override
  Future<Company?> getCompany(String id) async => null;

  @override
  Future<Job?> getJob(String id) async {
    if (throwError) {
      throw Exception('Koneksi gagal');
    }
    return null;
  }

  @override
  Future<List<Job>> getJobsByCompany(String companyId) async => [];

  @override
  Future<List<Job>> getLatestJobs() async => [];

  @override
  Future<List<Job>> getRecommendedJobs() async => [];

  @override
  Future<List<Job>> searchJobs({
    String? query,
    String? category,
    String? location,
    String? workType,
    int? durationMonths,
    bool? isPaid,
  }) async => [];
}

Job _makeJob({required String id, required List<String> requiredDocuments}) {
  return Job(
    id: id,
    companyId: 'company-001',
    company: const Company(
      id: 'company-001',
      name: 'PT Uji Magangin',
      location: 'Makassar',
      industry: 'Technology',
    ),
    title: 'Software Engineer Intern',
    category: 'Technology',
    location: 'Makassar',
    workType: 'hybrid',
    durationMonths: 3,
    isPaid: true,
    allowance: 1500000,
    description: 'Lowongan pengujian.',
    qualifications: const ['Mahasiswa aktif'],
    benefits: const ['Mentor'],
    requiredDocuments: requiredDocuments,
    status: 'open',
    createdAt: DateTime(2026, 11, 1),
  );
}

void main() {
  const verifiedProfile = Profile(
    id: 'student-001',
    role: 'student',
    fullName: 'Andi Pratama',
    email: 'student@magangin.com',
    university: 'Universitas Hasanuddin',
    major: 'Teknik Informatika',
    semester: 5,
    verificationStatus: 'verified',
  );

  const pendingProfile = Profile(
    id: 'student-001',
    role: 'student',
    fullName: 'Andi Pratama',
    email: 'student@magangin.com',
    university: 'Universitas Hasanuddin',
    major: 'Teknik Informatika',
    semester: 5,
    verificationStatus: 'pending',
  );

  final oldVerifiedCv = DocumentItem(
    id: 'doc-cv-1',
    ownerId: 'student-001',
    type: 'cv',
    name: 'CV Andi.pdf',
    filePath: 'mock/cv.pdf',
    createdAt: DateTime(2026, 11, 20),
    verificationStatus: 'verified',
  );

  final newerVerifiedCv = DocumentItem(
    id: 'doc-cv-2',
    ownerId: 'student-001',
    type: 'cv',
    name: 'CV Andi Terbaru.pdf',
    filePath: 'mock/cv_latest.pdf',
    createdAt: DateTime(2026, 11, 26),
    verificationStatus: 'verified',
  );

  final newerPendingCv = DocumentItem(
    id: 'doc-cv-pending',
    ownerId: 'student-001',
    type: 'cv',
    name: 'CV Baru.pdf',
    filePath: 'mock/cv_new.pdf',
    createdAt: DateTime(2026, 11, 26),
    verificationStatus: 'pending',
  );

  final newerRejectedCv = DocumentItem(
    id: 'doc-cv-rejected',
    ownerId: 'student-001',
    type: 'cv',
    name: 'CV Ditolak.pdf',
    filePath: 'mock/cv_bad.pdf',
    createdAt: DateTime(2026, 11, 26),
    verificationStatus: 'rejected',
    rejectionReason: 'CV tidak lengkap',
  );

  final oldRejectedCv = DocumentItem(
    id: 'doc-cv-old-rejected',
    ownerId: 'student-001',
    type: 'cv',
    name: 'CV Lama Ditolak.pdf',
    filePath: 'mock/cv_old_bad.pdf',
    createdAt: DateTime(2026, 11, 18),
    verificationStatus: 'rejected',
    rejectionReason: 'Buram',
  );

  final oldVerifiedKhs = DocumentItem(
    id: 'doc-khs-old-verified',
    ownerId: 'student-001',
    type: 'khs',
    name: 'KHS Semester 4.pdf',
    filePath: 'mock/khs_old.pdf',
    createdAt: DateTime(2026, 11, 19),
    verificationStatus: 'verified',
  );

  final oldRejectedKhs = DocumentItem(
    id: 'doc-khs-old-rejected',
    ownerId: 'student-001',
    type: 'khs',
    name: 'KHS Lama Ditolak.pdf',
    filePath: 'mock/khs_old_bad.pdf',
    createdAt: DateTime(2026, 11, 18),
    verificationStatus: 'rejected',
    rejectionReason: 'Scan terpotong',
  );

  final verifiedKhs = DocumentItem(
    id: 'doc-khs-verified',
    ownerId: 'student-001',
    type: 'khs',
    name: 'KHS Semester 5.pdf',
    filePath: 'mock/khs.pdf',
    createdAt: DateTime(2026, 11, 25),
    verificationStatus: 'verified',
  );

  final pendingKhs = DocumentItem(
    id: 'doc-khs-pending',
    ownerId: 'student-001',
    type: 'khs',
    name: 'KHS Semester 5.pdf',
    filePath: 'mock/khs.pdf',
    createdAt: DateTime(2026, 11, 25),
    verificationStatus: 'pending',
  );

  final rejectedKhs = DocumentItem(
    id: 'doc-khs-rejected',
    ownerId: 'student-001',
    type: 'khs',
    name: 'KHS Buram.pdf',
    filePath: 'mock/khs_bad.pdf',
    createdAt: DateTime(2026, 11, 25),
    verificationStatus: 'rejected',
    rejectionReason: 'Dokumen tidak terbaca',
  );

  final oldVerifiedLetter = DocumentItem(
    id: 'doc-letter-old-verified',
    ownerId: 'student-001',
    type: 'internship_letter',
    name: 'Surat Lama.pdf',
    filePath: 'mock/letter_old.pdf',
    createdAt: DateTime(2026, 11, 18),
    verificationStatus: 'verified',
  );

  final oldRejectedLetter = DocumentItem(
    id: 'doc-letter-old-rejected',
    ownerId: 'student-001',
    type: 'internship_letter',
    name: 'Surat Lama Ditolak.pdf',
    filePath: 'mock/letter_old_bad.pdf',
    createdAt: DateTime(2026, 11, 17),
    verificationStatus: 'rejected',
    rejectionReason: 'Nomor surat kosong',
  );

  final verifiedLetter = DocumentItem(
    id: 'doc-letter-verified',
    ownerId: 'student-001',
    type: 'internship_letter',
    name: 'Surat Pengantar.pdf',
    filePath: 'mock/letter.pdf',
    createdAt: DateTime(2026, 11, 24),
    verificationStatus: 'verified',
  );

  final pendingLetter = DocumentItem(
    id: 'doc-letter-pending',
    ownerId: 'student-001',
    type: 'internship_letter',
    name: 'Surat Pengantar Pending.pdf',
    filePath: 'mock/letter_pending.pdf',
    createdAt: DateTime(2026, 11, 24),
    verificationStatus: 'pending',
  );

  final oldVerifiedProposal = DocumentItem(
    id: 'doc-proposal-old-verified',
    ownerId: 'student-001',
    type: 'internship_proposal',
    name: 'Proposal Lama.pdf',
    filePath: 'mock/proposal_old.pdf',
    createdAt: DateTime(2026, 11, 18),
    verificationStatus: 'verified',
  );

  final verifiedProposal = DocumentItem(
    id: 'doc-proposal-verified',
    ownerId: 'student-001',
    type: 'internship_proposal',
    name: 'Proposal Magang.pdf',
    filePath: 'mock/proposal_ok.pdf',
    createdAt: DateTime(2026, 11, 24),
    verificationStatus: 'verified',
  );

  final rejectedProposal = DocumentItem(
    id: 'doc-proposal-rejected',
    ownerId: 'student-001',
    type: 'internship_proposal',
    name: 'Proposal Ditolak.pdf',
    filePath: 'mock/proposal.pdf',
    createdAt: DateTime(2026, 11, 24),
    verificationStatus: 'rejected',
    rejectionReason: 'Format tidak sesuai',
  );

  Widget buildDetailHarness({
    required Profile? profile,
    required List<DocumentItem> documents,
    String jobId = 'job-002',
    Job? customJob,
    JobRepository? customJobRepo,
    MockApplicationRepository? customAppRepo,
  }) {
    final jobRepo =
        customJobRepo ??
        MockJobRepository(sharedJobs: customJob != null ? [customJob] : null);
    final docRepo = MockDocumentRepository(initialDocuments: documents);
    final authRepo = _StubAuthRepository(profile);
    final appRepo =
        customAppRepo ??
        MockApplicationRepository(
          documentRepository: docRepo,
          authRepository: authRepo,
          jobRepository: jobRepo,
        );

    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepo),
        Provider<DocumentRepository>.value(value: docRepo),
        Provider<JobRepository>.value(value: jobRepo),
        Provider<SavedJobRepository>(create: (_) => MockSavedJobRepository()),
        Provider<ApplicationRepository>.value(value: appRepo),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: FutureBuilder<Job?>(
          future: customJobRepo != null
              ? Future.value(
                  customJob ?? _makeJob(id: jobId, requiredDocuments: const []),
                )
              : jobRepo.getJob(jobId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return DetailJobScreen(
              job: JobViewMapper.toDetailMap(snapshot.data!),
            );
          },
        ),
      ),
    );
  }

  Widget buildApplyFormHarness({
    required Profile profile,
    required List<DocumentItem> documents,
    required Job job,
    MockApplicationRepository? customAppRepo,
  }) {
    final jobRepo = MockJobRepository(sharedJobs: [job]);
    final docRepo = MockDocumentRepository(initialDocuments: documents);
    final authRepo = _StubAuthRepository(profile);
    final appRepo =
        customAppRepo ??
        MockApplicationRepository(
          documentRepository: docRepo,
          authRepository: authRepo,
          jobRepository: jobRepo,
        );

    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepo),
        Provider<DocumentRepository>.value(value: docRepo),
        Provider<JobRepository>.value(value: jobRepo),
        Provider<ApplicationRepository>.value(value: appRepo),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ApplyFormScreen(job: job, profile: profile),
      ),
    );
  }

  Widget buildDocumentsHarness({
    required Profile? profile,
    required List<DocumentItem> documents,
  }) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _StubAuthRepository(profile)),
        Provider<DocumentRepository>.value(
          value: MockDocumentRepository(initialDocuments: documents),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const DocumentsScreen(),
      ),
    );
  }

  Future<void> submitApplyFormWithCvName(
    WidgetTester tester,
    String cvName,
  ) async {
    final cvDropdown = find.byType(DropdownButtonFormField<String?>);
    await tester.scrollUntilVisible(
      cvDropdown,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(cvDropdown);
    await tester.tap(cvDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text(cvName).last);
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kirim Lamaran'));
    await tester.pumpAndSettle();
  }

  Future<void> submitApplyFormWithoutSelectingCv(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kirim Lamaran'));
    await tester.pumpAndSettle();
  }

  group('CV Opsional & Wajib', () {
    test('Lowongan tanpa persyaratan CV: tanpa CV, CV pending, dan CV rejected tetap berhasil dan tidak melampirkan CV tidak valid', () async {
      final noDocJob = _makeJob(id: 'job-no-doc', requiredDocuments: const []);
      final khsOnlyJob = _makeJob(
        id: 'job-khs-only',
        requiredDocuments: const ['khs'],
      );
      final jobRepo = MockJobRepository(sharedJobs: [noDocJob, khsOnlyJob]);
      final authRepo = _StubAuthRepository(verifiedProfile);

      for (final docs in [
        <DocumentItem>[verifiedKhs],
        <DocumentItem>[verifiedKhs, newerPendingCv],
        <DocumentItem>[verifiedKhs, newerRejectedCv],
      ]) {
        final appRepo = MockApplicationRepository(
          documentRepository: MockDocumentRepository(initialDocuments: docs),
          authRepository: authRepo,
          jobRepository: jobRepo,
        );

        final appNoDoc = await appRepo.apply(
          jobId: noDocJob.id,
          cvDocumentId: docs.length > 1 ? docs.last.id : null,
        );
        expect(appNoDoc.cvDocumentId, isNull);

        final appKhsOnly = await appRepo.apply(
          jobId: khsOnlyJob.id,
          cvDocumentId: docs.length > 1 ? docs.last.id : null,
        );
        expect(appKhsOnly.cvDocumentId, isNull);
        expect(appKhsOnly.khsDocumentId, verifiedKhs.id);
      }
    });

    testWidgets(
      'UI DetailJobScreen & ApplyFormScreen: lowongan tanpa CV (job-004: []) -> tanpa CV / CV pending / CV rejected tetap berhasil submit tanpa memilih CV',
      (WidgetTester tester) async {
        for (final docs in [
          const <DocumentItem>[],
          <DocumentItem>[newerPendingCv],
          <DocumentItem>[newerRejectedCv],
        ]) {
          final sharedApps = <dynamic>[];
          final docRepo = MockDocumentRepository(initialDocuments: docs);
          final jobRepo = MockJobRepository();
          final appRepo = MockApplicationRepository(
            documentRepository: docRepo,
            authRepository: _StubAuthRepository(verifiedProfile),
            jobRepository: jobRepo,
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            buildDetailHarness(
              profile: verifiedProfile,
              documents: docs,
              jobId: 'job-004',
              customAppRepo: appRepo,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.textContaining('Unggah CV'), findsNothing);
          await tester.tap(find.text('Apply Now  →'));
          await tester.pumpAndSettle();

          expect(find.byType(ApplyFormScreen), findsOneWidget);
          expect(find.text('Pilih CV (Opsional)'), findsOneWidget);
          expect(find.text('KHS terlampir otomatis'), findsNothing);

          await submitApplyFormWithoutSelectingCv(tester);
          expect(find.byType(SubmittedApplicationScreen), findsOneWidget);
          expect(appRepo.applications, hasLength(1));
          expect(appRepo.applications.first.cvDocumentId, isNull);
          sharedApps.add(appRepo.applications.first);
        }
      },
    );

    testWidgets(
      'Lowongan dengan persyaratan CV (job-001: [cv]): CV tidak ada -> arahkan ke Dokumen Saya; CV pending/rejected -> blokir',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: const [],
            jobId: 'job-001',
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Unggah CV terlebih dahulu untuk melamar'),
          findsOneWidget,
        );
        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentsScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [newerPendingCv],
            jobId: 'job-001',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(ApplyFormScreen), findsNothing);
        expect(
          find.text('CV kamu masih menunggu verifikasi sebelum dapat melamar.'),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [newerRejectedCv],
            jobId: 'job-001',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(ApplyFormScreen), findsNothing);
        expect(
          find.text(
            'CV kamu ditolak (CV tidak lengkap). Silakan unggah ulang CV di Dokumen Saya.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Lowongan dengan persyaratan CV: CV terbaru verified boleh digunakan di UI & MockApplicationRepository',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv],
            jobId: 'job-001',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(ApplyFormScreen), findsOneWidget);

        await submitApplyFormWithCvName(tester, 'CV Andi.pdf');
        expect(find.byType(SubmittedApplicationScreen), findsOneWidget);
      },
    );
  });

  group('KHS Opsional & Wajib', () {
    test('KHS tidak diwajibkan: tidak ada KHS, KHS pending, dan KHS rejected tidak memblokir dan tidak dilampirkan', () async {
      final jobRepo = MockJobRepository();
      final authRepo = _StubAuthRepository(verifiedProfile);

      for (final docs in [
        [oldVerifiedCv],
        [oldVerifiedCv, pendingKhs],
        [oldVerifiedCv, rejectedKhs],
      ]) {
        final appRepo = MockApplicationRepository(
          documentRepository: MockDocumentRepository(initialDocuments: docs),
          authRepository: authRepo,
          jobRepository: jobRepo,
        );

        final app = await appRepo.apply(
          jobId: 'job-001',
          cvDocumentId: oldVerifiedCv.id,
        );
        expect(app.khsDocumentId, isNull);
      }
    });

    testWidgets(
      'KHS diwajibkan (job-002: [cv, khs]): tidak ada KHS mengarahkan ke DocumentsScreen; pending/rejected blokir; verified berhasil',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv],
            jobId: 'job-002',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentsScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, pendingKhs],
            jobId: 'job-002',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'KHS kamu masih menunggu verifikasi sebelum dapat melamar.',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, rejectedKhs],
            jobId: 'job-002',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'KHS kamu ditolak (Dokumen tidak terbaca). Silakan unggah ulang KHS di Dokumen Saya.',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, verifiedKhs],
            jobId: 'job-002',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(ApplyFormScreen), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('KHS terlampir otomatis'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('KHS terlampir otomatis'), findsOneWidget);

        await submitApplyFormWithCvName(tester, 'CV Andi.pdf');
        expect(find.byType(SubmittedApplicationScreen), findsOneWidget);
      },
    );
  });

  group('Aturan Dokumen Terbaru & Anti-Bypass ID Lama', () {
    test('Dokumen lama verified + terbaru pending/rejected memblokir (CV, KHS, Surat Pengantar, Proposal), dan lama rejected + terbaru verified berhasil', () async {
      final jobCv = _makeJob(id: 'j-cv', requiredDocuments: const ['cv']);
      final jobKhs = _makeJob(id: 'j-khs', requiredDocuments: const ['khs']);
      final jobLetter = _makeJob(
        id: 'j-letter',
        requiredDocuments: const ['internship_letter'],
      );
      final jobProposal = _makeJob(
        id: 'j-proposal',
        requiredDocuments: const ['internship_proposal'],
      );
      final jobRepo = MockJobRepository(
        sharedJobs: [jobCv, jobKhs, jobLetter, jobProposal],
      );
      final authRepo = _StubAuthRepository(verifiedProfile);

      // 1. CV lama verified + CV terbaru pending -> blokir (termasuk jika coba bypass pakai ID CV lama!)
      final cvPendingRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedCv, newerPendingCv],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => cvPendingRepo.apply(
          jobId: jobCv.id,
          cvDocumentId: oldVerifiedCv.id,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('CV kamu masih menunggu verifikasi'),
          ),
        ),
      );

      // 2. CV lama verified + CV terbaru rejected -> blokir (meski pass oldVerifiedCv.id)
      final cvRejectedRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedCv, newerRejectedCv],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => cvRejectedRepo.apply(
          jobId: jobCv.id,
          cvDocumentId: oldVerifiedCv.id,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('CV kamu ditolak (CV tidak lengkap)'),
          ),
        ),
      );

      // 3. CV lama verified + CV terbaru verified -> passing ID CV lama harus ditolak!
      final cvStaleIdRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedCv, newerVerifiedCv],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => cvStaleIdRepo.apply(
          jobId: jobCv.id,
          cvDocumentId: oldVerifiedCv.id,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Hanya CV terbaru yang terverifikasi'),
          ),
        ),
      );

      final cvValidApp = await cvStaleIdRepo.apply(
        jobId: jobCv.id,
        cvDocumentId: newerVerifiedCv.id,
      );
      expect(cvValidApp.cvDocumentId, newerVerifiedCv.id);

      // 4. CV lama rejected + CV terbaru verified -> berhasil
      final cvRecoveredRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldRejectedCv, newerVerifiedCv],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      final recoveredCvApp = await cvRecoveredRepo.apply(
        jobId: jobCv.id,
        cvDocumentId: newerVerifiedCv.id,
      );
      expect(recoveredCvApp.cvDocumentId, newerVerifiedCv.id);

      // 5. KHS lama verified + KHS terbaru rejected -> blokir; KHS lama rejected + terbaru verified -> berhasil
      final khsBlockedRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedKhs, rejectedKhs],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => khsBlockedRepo.apply(jobId: jobKhs.id),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('KHS kamu ditolak (Dokumen tidak terbaca)'),
          ),
        ),
      );

      final khsRecoveredRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldRejectedKhs, verifiedKhs],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      final khsApp = await khsRecoveredRepo.apply(jobId: jobKhs.id);
      expect(khsApp.khsDocumentId, verifiedKhs.id);

      // 6. Surat Pengantar lama verified + terbaru pending (termasuk bypass ID lama) -> blokir
      final letterBlockedRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedLetter, pendingLetter],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => letterBlockedRepo.apply(
          jobId: jobLetter.id,
          internshipLetterDocumentId: oldVerifiedLetter.id,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Surat Pengantar Magang kamu masih menunggu verifikasi'),
          ),
        ),
      );

      // Surat Pengantar lama verified + terbaru verified + pass ID lama -> blokir anti-bypass
      final letterStaleRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedLetter, verifiedLetter],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => letterStaleRepo.apply(
          jobId: jobLetter.id,
          internshipLetterDocumentId: oldVerifiedLetter.id,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Hanya Surat Pengantar Magang terbaru yang terverifikasi'),
          ),
        ),
      );

      // Surat Pengantar lama rejected + terbaru verified -> berhasil
      final letterRecoveredRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldRejectedLetter, verifiedLetter],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      final letterApp = await letterRecoveredRepo.apply(
        jobId: jobLetter.id,
        internshipLetterDocumentId: verifiedLetter.id,
      );
      expect(letterApp.internshipLetterDocumentId, verifiedLetter.id);

      // 7. Proposal lama verified + terbaru rejected -> blokir; terbaru verified -> berhasil
      final proposalBlockedRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedProposal, rejectedProposal],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      expect(
        () => proposalBlockedRepo.apply(
          jobId: jobProposal.id,
          internshipProposalDocumentId: oldVerifiedProposal.id,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Proposal Magang kamu ditolak (Format tidak sesuai)'),
          ),
        ),
      );

      final proposalOkRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedProposal, verifiedProposal],
        ),
        authRepository: authRepo,
        jobRepository: jobRepo,
      );
      final proposalApp = await proposalOkRepo.apply(
        jobId: jobProposal.id,
        internshipProposalDocumentId: verifiedProposal.id,
      );
      expect(proposalApp.internshipProposalDocumentId, verifiedProposal.id);
    });

    testWidgets(
      'ApplyFormScreen menolak penggunaan CV lama jika CV terbaru pending & hanya menampilkan CV terbaru bila verified',
      (WidgetTester tester) async {
        final jobCv = _makeJob(id: 'j-cv-ui', requiredDocuments: const ['cv']);

        // CV lama verified + CV terbaru pending -> dropdown tidak menawarkan CV lama!
        await tester.pumpWidget(
          buildApplyFormHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, newerPendingCv],
            job: jobCv,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CV Andi.pdf'), findsNothing);
        expect(
          find.textContaining(
            'CV terbaru (CV Baru.pdf) masih menunggu verifikasi',
          ),
          findsOneWidget,
        );

        await submitApplyFormWithoutSelectingCv(tester);
        expect(find.byType(SubmittedApplicationScreen), findsNothing);
        expect(
          find.textContaining(
            'CV kamu masih menunggu verifikasi sebelum dapat melamar.',
          ),
          findsOneWidget,
        );

        // CV lama verified + CV terbaru verified -> dropdown menawarkan CV terbaru saja
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          buildApplyFormHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, newerVerifiedCv],
            job: jobCv,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(DropdownButtonFormField<String?>));
        await tester.pumpAndSettle();
        expect(find.text('CV Andi.pdf'), findsNothing);
        expect(find.text('CV Andi Terbaru.pdf'), findsWidgets);
      },
    );

    test(
      'Tie-breaker deterministik saat createdAt sama menggunakan ID terbesar',
      () {
        final sameTime = DateTime(2026, 11, 25, 10, 0);
        final docA = DocumentItem(
          id: 'doc-a',
          ownerId: 'student-001',
          type: 'cv',
          name: 'CV A.pdf',
          filePath: 'mock/a.pdf',
          createdAt: sameTime,
          verificationStatus: 'verified',
        );
        final docB = DocumentItem(
          id: 'doc-b',
          ownerId: 'student-001',
          type: 'cv',
          name: 'CV B.pdf',
          filePath: 'mock/b.pdf',
          createdAt: sameTime,
          verificationStatus: 'pending',
        );

        final latest = KhsVerificationHelper.findLatestByType([
          docA,
          docB,
        ], 'cv');
        expect(latest?.id, 'doc-b');
        expect(
          KhsVerificationHelper.resolveDocumentStatus(latest),
          KhsStatus.pending,
        );
      },
    );
  });

  group('Fail-Closed, Profil Terpisah & Konsistensi Helper-Mock-Supabase', () {
    testWidgets(
      'DetailJobScreen & MockApplicationRepository fail closed saat Job tidak ditemukan / gagal dimuat',
      (WidgetTester tester) async {
        final fallbackDummyJob = _makeJob(
          id: 'missing-job',
          requiredDocuments: const [],
        );

        await tester.pumpWidget(
          buildDetailHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, verifiedKhs],
            jobId: 'missing-job',
            customJob: fallbackDummyJob,
            customJobRepo: _FailingJobRepository(throwError: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Data lowongan gagal dimuat.'), findsOneWidget);
        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(ApplyFormScreen), findsNothing);

        final repo = MockApplicationRepository(
          documentRepository: MockDocumentRepository(
            initialDocuments: [oldVerifiedCv, verifiedKhs],
          ),
          authRepository: _StubAuthRepository(verifiedProfile),
          jobRepository: _FailingJobRepository(),
        );
        expect(
          () => repo.apply(jobId: 'missing-job'),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Lowongan tidak ditemukan atau gagal dimuat'),
            ),
          ),
        );
      },
    );

    test('Jenis dokumen wajib tidak dikenal & status verifikasi tidak dikenal gagal secara aman (fail closed)', () async {
      final unknownDocJob = _makeJob(
        id: 'job-unknown-doc',
        requiredDocuments: const ['portfolio_certificate'],
      );
      final jobRepo = MockJobRepository(sharedJobs: [unknownDocJob]);
      final appRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedCv],
        ),
        authRepository: _StubAuthRepository(verifiedProfile),
        jobRepository: jobRepo,
      );

      expect(
        () => appRepo.apply(jobId: unknownDocJob.id),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('belum didukung oleh sistem verifikasi'),
          ),
        ),
      );

      final corruptedStatusCv = DocumentItem(
        id: 'doc-cv-corrupt',
        ownerId: 'student-001',
        type: 'cv',
        name: 'CV Corrupt.pdf',
        filePath: 'mock/corrupt.pdf',
        createdAt: DateTime(2026, 11, 28),
        verificationStatus: 'archived_weird',
      );
      final cvJob = _makeJob(
        id: 'job-cv-only',
        requiredDocuments: const ['cv'],
      );
      final badStatusRepo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedCv, corruptedStatusCv],
        ),
        authRepository: _StubAuthRepository(verifiedProfile),
        jobRepository: MockJobRepository(sharedJobs: [cvJob]),
      );

      expect(
        () => badStatusRepo.apply(jobId: cvJob.id),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Status verifikasi CV tidak valid'),
          ),
        ),
      );

      expect(
        KhsVerificationHelper.getRawDocumentBlockingMessage(
          type: 'portfolio_certificate',
          exists: true,
          verificationStatus: 'verified',
        ),
        contains('belum didukung'),
      );
      expect(
        KhsVerificationHelper.getRawDocumentBlockingMessage(
          type: 'cv',
          exists: true,
          verificationStatus: 'archived_weird',
        ),
        contains('Status verifikasi CV tidak valid'),
      );
    });

    testWidgets(
      'Verifikasi profil tetap diperiksa secara terpisah meskipun seluruh dokumen wajib sudah lengkap & verified',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDetailHarness(
            profile: pendingProfile,
            documents: [oldVerifiedCv, verifiedKhs],
            jobId: 'job-002',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Apply Now  →'));
        await tester.pumpAndSettle();
        expect(find.byType(ApplyFormScreen), findsNothing);
        expect(
          find.text(
            'Akun mahasiswa belum terverifikasi. Kamu belum dapat melamar magang.',
          ),
          findsOneWidget,
        );

        final jobRepo = MockJobRepository();
        final repo = MockApplicationRepository(
          documentRepository: MockDocumentRepository(
            initialDocuments: [oldVerifiedCv, verifiedKhs],
          ),
          authRepository: _StubAuthRepository(pendingProfile),
          jobRepository: jobRepo,
        );
        expect(
          () => repo.apply(jobId: 'job-002', cvDocumentId: oldVerifiedCv.id),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Akun mahasiswa belum terverifikasi'),
            ),
          ),
        );
      },
    );

    test('Konsistensi pesan validasi Helper, MockApplicationRepository, dan jalur SupabaseApplicationRepository', () async {
      final helperValidation =
          KhsVerificationHelper.validateApplicationRequirements(
            requiredDocuments: const ['cv', 'khs', 'internship_proposal'],
            documents: [oldVerifiedCv, rejectedKhs],
            profile: verifiedProfile,
            selectedDocumentIds: {'cv': oldVerifiedCv.id},
          );
      final rawSupabaseMsg =
          KhsVerificationHelper.getRawDocumentBlockingMessage(
            type: 'khs',
            exists: true,
            verificationStatus: rejectedKhs.verificationStatus,
            rejectionReason: rejectedKhs.rejectionReason,
          );
      expect(helperValidation.documentBlockingMessage, rawSupabaseMsg);

      final repo = MockApplicationRepository(
        documentRepository: MockDocumentRepository(
          initialDocuments: [oldVerifiedCv, rejectedKhs],
        ),
        authRepository: _StubAuthRepository(verifiedProfile),
        jobRepository: MockJobRepository(),
      );
      try {
        await repo.apply(jobId: 'job-002', cvDocumentId: oldVerifiedCv.id);
        fail('Harus melempar Exception saat KHS wajib ditolak');
      } catch (e) {
        expect(e.toString(), 'Exception: $rawSupabaseMsg');
      }
    });
  });

  group('DocumentsScreen Ringkasan Dokumen Terbaru', () {
    testWidgets('Semua dokumen terbaru verified -> ringkasan Terverifikasi', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildDocumentsHarness(
          profile: verifiedProfile,
          documents: [oldVerifiedCv, verifiedKhs],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Status Verifikasi Dokumen'), findsOneWidget);
      expect(find.text('Terverifikasi'), findsWidgets);
    });

    testWidgets(
      'Dokumen lama verified + dokumen terbaru pending -> ringkasan Menunggu Verifikasi (tidak tertutup dokumen lama)',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDocumentsHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedCv, newerPendingCv, verifiedKhs],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Verifikasi Dokumen'), findsOneWidget);
        expect(find.text('Menunggu Verifikasi'), findsWidgets);
        expect(find.textContaining('CV'), findsWidgets);
        // Kedua CV (lama & baru) tetap tampil di daftar riwayat dokumen
        expect(find.text('CV Baru.pdf'), findsOneWidget);
        expect(find.text('CV Andi.pdf'), findsOneWidget);
      },
    );

    testWidgets(
      'Dokumen lama verified + dokumen terbaru rejected -> ringkasan Ditolak beserta alasan',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDocumentsHarness(
            profile: verifiedProfile,
            documents: [oldVerifiedKhs, rejectedKhs, oldVerifiedCv],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Verifikasi Dokumen'), findsOneWidget);
        expect(find.text('Ditolak'), findsWidgets);
        expect(find.textContaining('Dokumen tidak terbaca'), findsOneWidget);
      },
    );

    testWidgets(
      'Dokumen lama rejected + dokumen terbaru verified -> ringkasan Terverifikasi dan riwayat lama tetap tampil',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDocumentsHarness(
            profile: verifiedProfile,
            documents: [oldRejectedKhs, verifiedKhs, oldVerifiedCv],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Verifikasi Dokumen'), findsOneWidget);
        expect(find.text('Terverifikasi'), findsWidgets);

        await tester.scrollUntilVisible(
          find.text('KHS Lama Ditolak.pdf'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('KHS Lama Ditolak.pdf'), findsOneWidget);
        expect(find.text('KHS Semester 5.pdf'), findsOneWidget);
      },
    );

    testWidgets(
      'Tidak ada dokumen -> Belum Diunggah, dan status profil berbeda ditampilkan terpisah',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildDocumentsHarness(profile: pendingProfile, documents: const []),
        );
        await tester.pumpAndSettle();

        expect(find.text('Belum Diunggah'), findsOneWidget);
        expect(
          find.text('Status Verifikasi Profil Akun: Menunggu Verifikasi'),
          findsOneWidget,
        );
      },
    );
  });
}
