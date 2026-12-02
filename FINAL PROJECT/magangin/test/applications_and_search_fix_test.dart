import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:magangin/core/theme/app_theme.dart';
import 'package:magangin/core/utils/job_search_matcher.dart';
import 'package:magangin/features/home/search_result_screen.dart';
import 'package:magangin/features/student_apply/applications_screen.dart';
import 'package:magangin/models/application.dart';
import 'package:magangin/models/company.dart';
import 'package:magangin/models/job.dart';
import 'package:magangin/models/status_history.dart';
import 'package:magangin/repositories/interfaces/application_repository.dart';
import 'package:magangin/repositories/interfaces/auth_repository.dart';
import 'package:magangin/repositories/interfaces/job_repository.dart';
import 'package:magangin/repositories/mock/mock_auth_repository.dart';
import 'package:magangin/repositories/mock/mock_job_repository.dart';

class _EmptyApplicationRepository implements ApplicationRepository {
  @override
  Future<Application> apply({
    required String jobId,
    String? cvDocumentId,
    String? coverLetterDocumentId,
    String? internshipLetterDocumentId,
    String? internshipProposalDocumentId,
    String? message,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> cancelApplication(String id) async {}

  @override
  Future<List<StatusHistory>> getHistory(String applicationId) async => [];

  @override
  Future<List<Application>> getMyApplications() async => [];
}

void main() {
  group('Bug 1 - ApplicationsScreen responsive empty state', () {
    Widget buildTestableApplications({
      required Size size,
      TextScaler textScaler = TextScaler.noScaling,
      EdgeInsets padding = EdgeInsets.zero,
    }) {
      return MultiProvider(
        providers: [
          Provider<AuthRepository>(create: (_) => MockAuthRepository()),
          Provider<ApplicationRepository>(
            create: (_) => _EmptyApplicationRepository(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: textScaler,
              padding: padding,
            ),
            child: const ApplicationsScreen(),
          ),
        ),
      );
    }

    testWidgets(
      'Empty state Lamaran tidak overflow pada layar Android pendek (360x560)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 560);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          buildTestableApplications(
            size: const Size(360, 560),
            padding: const EdgeInsets.only(top: 24, bottom: 16),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Belum Ada Lamaran'), findsOneWidget);
        expect(find.text('Cari Lowongan Magang'), findsOneWidget);

        // Pastikan konten dapat di-scroll jika tinggi layar terbatas.
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, -80),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Empty state Lamaran tetap aman tanpa overflow saat font user diperbesar (1.4x)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          buildTestableApplications(
            size: const Size(360, 640),
            textScaler: const TextScaler.linear(1.4),
            padding: const EdgeInsets.only(top: 24, bottom: 20),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Belum Ada Lamaran'), findsOneWidget);
        expect(find.text('Cari Lowongan Magang'), findsOneWidget);
      },
    );
  });

  group('Bug 2 - JobSearchMatcher & SearchResultScreen', () {
    final sampleDataAnalyst = Job(
      id: 'job-data-1',
      companyId: 'comp-1',
      company: const Company(
        id: 'comp-1',
        name: 'Inovasi Data Indonesia',
        location: 'Bandung',
        industry: 'Data Science',
      ),
      title: 'Data Analyst',
      category: 'Data Science',
      location: 'Bandung',
      workType: 'onsite',
      durationMonths: 6,
      isPaid: true,
      description: 'Mengolah dan memvisualisasikan data bisnis.',
      qualifications: const ['SQL', 'Python'],
      benefits: const ['Uang saku'],
      status: 'published',
      createdAt: DateTime(2026, 12, 1),
    );

    test('JobSearchMatcher case-insensitive dan menormalkan spasi ekstra', () {
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, 'Data Analyst'),
        isTrue,
      );
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, 'data analyst'),
        isTrue,
      );
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, 'DATA ANALYST'),
        isTrue,
      );
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, '  data   analyst  '),
        isTrue,
      );
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, 'Inovasi Data'),
        isTrue,
      );
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, 'Bandung'),
        isTrue,
      );
      expect(
        JobSearchMatcher.matchesQuery(sampleDataAnalyst, 'Flutter Developer'),
        isFalse,
      );
    });

    test(
      'JobSearchMatcher filter bidang, lokasi, dan workType case-insensitive',
      () {
        expect(
          JobSearchMatcher.matchesAll(
            job: sampleDataAnalyst,
            query: 'Data Analyst',
            fields: const {'Data'},
            locations: const {'bandung'},
            workTypes: const {'Onsite'},
            durations: const {'6 bulan'},
            onlyPaid: true,
          ),
          isTrue,
        );
      },
    );

    test(
      'MockJobRepository.searchJobs menemukan Data Analyst dengan spasi ekstra',
      () async {
        final repo = MockJobRepository();
        final results = await repo.searchJobs(query: '  data   analyst  ');

        expect(results, isNotEmpty);
        expect(
          results.any(
            (job) => job.title.toLowerCase().contains('data analyst'),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'SearchResultScreen menemukan Data Analyst dari JobRepository secara case-insensitive',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          Provider<JobRepository>(
            create: (_) => MockJobRepository(),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SearchResultScreen(query: '  data   analyst  '),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Data Analyst Intern'), findsOneWidget);
        expect(find.text('1 lowongan ditemukan'), findsOneWidget);
        expect(find.text('0 Filter Aktif'), findsOneWidget);
        expect(find.text('Lowongan tidak ditemukan'), findsNothing);

        // Uji perubahan keyword menjadi huruf besar semua.
        await tester.enterText(find.byType(TextField), 'DATA ANALYST');
        await tester.pumpAndSettle();
        expect(find.text('Data Analyst Intern'), findsOneWidget);

        // Uji keyword yang memang tidak tersedia menampilkan empty state.
        await tester.enterText(find.byType(TextField), 'Astronaut Intern');
        await tester.pumpAndSettle();
        expect(find.text('Lowongan tidak ditemukan'), findsOneWidget);
        expect(find.text('0 lowongan ditemukan'), findsOneWidget);
      },
    );
  });
}
