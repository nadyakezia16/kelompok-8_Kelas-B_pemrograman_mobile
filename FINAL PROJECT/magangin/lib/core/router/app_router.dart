import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../features/auth/splash_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/home/home_screen.dart';

import '../../features/home/recommendations_screen.dart';
import '../../features/discover/notification_screen.dart';

import '../../features/home/saved_jobs_screen.dart';

import '../../repositories/interfaces/auth_repository.dart';
import '../../features/student_apply/profile_screen.dart';
import '../../features/student_apply/applications_screen.dart';
import '../../features/home/search_result_screen.dart';
import 'placeholder_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',

  redirect: (context, state) async {
    if (state.matchedLocation == '/splash' ||
        state.matchedLocation == '/reset-password') {
      return null;
    }

    final authRepository = context.read<AuthRepository>();
    final profile = await authRepository.currentProfile();
    final currentPath = state.matchedLocation;

    final isLoginPage = currentPath == '/login';
    final isRegisterPage = currentPath == '/register';

    // Pengguna belum login.
    if (profile == null) {
      if (isLoginPage || isRegisterPage) {
        return null;
      }

      return '/login';
    }

    // Tentukan halaman utama berdasarkan role.
    String homePath;

    switch (profile.role) {
      case 'student':
        homePath = '/home';
        break;
      case 'company':
        homePath = '/company-panel';
        break;
      case 'admin':
        homePath = '/admin';
        break;
      default:
        return '/login';
    }

    // Pengguna yang sudah login tidak perlu kembali ke login/register.
    if (isLoginPage ||
        isRegisterPage ||
        currentPath == '/') {
      return homePath;
    }

    // Pembatasan halaman berdasarkan role.
    if (profile.role == 'student') {
      if (currentPath == '/company-panel' ||
          currentPath == '/admin') {
        return '/home';
      }
    }

    if (profile.role == 'company') {
      if (currentPath == '/admin' ||
          _isStudentRoute(currentPath)) {
        return '/company-panel';
      }
    }

    if (profile.role == 'admin') {
      if (currentPath != '/admin' &&
          currentPath != '/notifications') {
        return '/admin';
      }
    }

    return null;
  },

  routes: [
    GoRoute(
      path: '/',
      redirect: (context, state) => '/login',
    ),

    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),

    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),

    GoRoute(
      path: '/reset-password',
      builder: (context, state) => const ResetPasswordScreen(),
    ),

    GoRoute(
      path: '/home',
      builder: (context, state) => const HomeScreen(),
    ),

    GoRoute(
      path: '/recommendations',
      builder: (context, state) =>
      const RecommendationScreen(),
    ),

    GoRoute(
      path: '/explore',
      builder: (context, state) =>
          const PlaceholderScreen(title: 'Jelajahi Lowongan'),
    ),

    GoRoute(
      path: '/search',
      builder: (context, state) =>
          state.extra as SearchResultScreen? ?? const SearchResultScreen(),
    ),

    GoRoute(
      path: '/job/:id',
      builder: (context, state) => PlaceholderScreen(
        title: 'Detail Lowongan ${state.pathParameters['id']}',
      ),
    ),

    GoRoute(
      path: '/company/:id',
      builder: (context, state) => PlaceholderScreen(
        title: 'Detail Perusahaan ${state.pathParameters['id']}',
      ),
    ),

    GoRoute(
      path: '/saved',
      builder: (context, state) => const SavedJobsScreen(),
    ),

    GoRoute(
      path: '/preferences',
      builder: (context, state) =>
          const PlaceholderScreen(title: 'Preferensi'),
    ),

    GoRoute(
      path: '/documents',
      builder: (context, state) =>
          const PlaceholderScreen(title: 'Dokumen'),
    ),

    GoRoute(
      path: '/apply/:jobId',
      builder: (context, state) => PlaceholderScreen(
        title: 'Formulir Lamaran ${state.pathParameters['jobId']}',
      ),
    ),

    GoRoute(
      path: '/applications',
      builder: (context, state) => const ApplicationsScreen(),
    ),

    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),

    GoRoute(
      path: '/edit-profile',
      builder: (context, state) =>
          const PlaceholderScreen(title: 'Edit Profil'),
    ),

    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationScreen(),
    ),

    GoRoute(
      path: '/company-panel',
      builder: (context, state) =>
          const PlaceholderScreen(title: 'Panel Perusahaan'),
    ),

    GoRoute(
      path: '/admin',
      builder: (context, state) =>
          const PlaceholderScreen(title: 'Panel Admin'),
    ),

    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
  ],

  errorBuilder: (context, state) => Scaffold(
    body: Center(
      child: Text(
        'Halaman tidak ditemukan: ${state.error}',
      ),
    ),
  ),
);

bool _isStudentRoute(String path) {
  const studentRoutes = [
    '/home',
    '/recommendations',
    '/explore',
    '/search',
    '/saved',
    '/preferences',
    '/documents',
    '/applications',
    '/profile',
    '/edit-profile',
  ];

  return studentRoutes.contains(path) ||
      path.startsWith('/job/') ||
      path.startsWith('/company/') ||
      path.startsWith('/apply/');
}
