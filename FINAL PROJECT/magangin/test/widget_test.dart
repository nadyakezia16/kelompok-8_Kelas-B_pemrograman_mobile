import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:magangin/features/auth/splash_screen.dart';
import 'package:magangin/repositories/interfaces/auth_repository.dart';
import 'package:magangin/repositories/mock/mock_auth_repository.dart';

void main() {
  testWidgets('Magangin menampilkan SplashScreen', (
    WidgetTester tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) =>
              const Scaffold(body: Text('Halaman Login')),
        ),
        GoRoute(
          path: '/home',
          builder: (context, state) =>
              const Scaffold(body: Text('Halaman Home')),
        ),
      ],
    );

    await tester.pumpWidget(
      Provider<AuthRepository>(
        create: (_) => MockAuthRepository(),
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Informasi Magang Mahasiswa'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('Halaman Login'), findsOneWidget);

    router.dispose();
  });
}