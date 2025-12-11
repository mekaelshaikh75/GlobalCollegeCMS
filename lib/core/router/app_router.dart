// lib/core/router/router.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Public
import '../../features/splash/splash_page.dart';
import '../../features/auth/admin_login_page.dart';
import '../../features/auth/reset_password_page.dart';

// App
import '../../features/dashboard/dashboard_page.dart';

// Admissions (separate pages)
import '../../features/admissions/admission_page.dart';
import '../../features/admissions/admission_details_page.dart';

// Campuses
import '../../features/campus/campuses_page.dart';

bool _isLoggedIn() => Supabase.instance.client.auth.currentSession != null;

/// Notify GoRouter when auth state changes (prevents stale guards).
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream stream) {
    _sub = stream.asBroadcastStream().listen((_) => notifyListeners());
  }
  late final StreamSubscription _sub;
  @override
  void dispose() { _sub.cancel(); super.dispose(); }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = Supabase.instance.client.auth;

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: GoRouterRefreshStream(auth.onAuthStateChange),

    // ⚠️ Keep every route name unique across the whole app
    routes: [
      // ── Public
      GoRoute(path: '/splash',        name: 'splash',         builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login',         name: 'login',          builder: (_, __) => const AdminLoginPage()),
      GoRoute(path: '/auth-callback', name: 'authCallback',   builder: (_, __) => const ResetPasswordPage()),

      // ── Protected
      GoRoute(path: '/',              name: 'dashboard',      builder: (_, __) => const DashboardPage()),

      // ── Admissions (FLAT, not nested → avoids common assertions)
      GoRoute(path: '/admissions',            name: 'admissionsList',   builder: (_, __) => const AdmissionsPage()),
      GoRoute(path: '/admissions/new',        name: 'admissionsNew',    builder: (_, __) => const AdmissionDetailPage()),
      // GoRoute(
      //   path: '/admissions/new',
      //   name: 'admissionsDetail',
      //   builder: (_, st) => AdmissionDetailPage(appId: st.pathParameters['id']!),
      // ),

      // ── Campuses
      GoRoute(path: '/campuses',      name: 'campuses',       builder: (_, __) => const CampusesPage()),
    ],

    // Auth guard
    redirect: (ctx, state) {
      final loggedIn = _isLoggedIn();
      final loc = state.matchedLocation;

      if (loc == '/splash') return null;

      const publicRoutes = {'/login', '/auth-callback'};
      final isPublic = publicRoutes.contains(loc);

      if (!loggedIn && !isPublic) return '/login';
      if (loggedIn && isPublic) return '/';
      return null;
    },

    debugLogDiagnostics: kDebugMode,
  );
});
