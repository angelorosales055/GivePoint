import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/admin_shell.dart';
import '../../features/auth/google_role_screen.dart';
import '../../features/auth/sign_in_screen.dart';
import '../../features/auth/sign_up_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/donor/donor_shell.dart';
import '../../features/organization/org_shell.dart';
import '../../features/shared/terms_screen.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';

class AppRouter {
  AppRouter(this.authProvider);

  final AuthProvider authProvider;

  static String homePathForRole(UserRole role) {
    switch (role) {
      case UserRole.donor:
        return '/donor';
      case UserRole.organization:
        return '/org';
      case UserRole.admin:
        return '/admin';
    }
  }

  late final GoRouter router = GoRouter(
    initialLocation: '/welcome',
    refreshListenable: authProvider,
    errorBuilder: (context, state) => const WelcomeScreen(),
    redirect: (context, state) {
      // Intercept Google OAuth callback URIs on Mobile deep links (givepoint://login-callback) and Web.
      if (authProvider.user == null &&
          !authProvider.isLoading &&
          AuthProvider.hasOAuthPayload(state.uri)) {
        Future.microtask(() => authProvider.handleGoogleOAuthUri(state.uri));
        return '/splash';
      }

      if (authProvider.isInitializing) {
        return '/splash';
      }

      final path = state.matchedLocation;
      if (path == '/terms') {
        return null;
      }

      final isAuthRoute = path == '/welcome' ||
          path == '/signin' ||
          path == '/signup' ||
          path == '/google-role' ||
          path == '/splash';

      final user = authProvider.user;
      if (user == null) {
        if (authProvider.pendingGoogleSignIn != null) {
          return path == '/google-role' ? null : '/google-role';
        }
        if (path == '/splash' && authProvider.errorMessage != null) {
          return '/signin';
        }
        return (path == '/welcome' || path == '/signin' || path == '/signup')
            ? null
            : '/welcome';
      }

      final targetHome = homePathForRole(user.role);
      if (isAuthRoute) {
        return targetHome;
      }

      // Role guard: stop any role from visiting another role's root branch
      if (!path.startsWith(targetHome)) {
        return targetHome;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _BrandedSplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/signin',
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/google-role',
        builder: (context, state) => const GoogleRoleSelectionScreen(),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) => const TermsScreen(),
      ),
      GoRoute(
        path: '/donor',
        builder: (context, state) => const DonorShell(),
      ),
      GoRoute(
        path: '/org',
        builder: (context, state) => const OrgShell(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminShell(),
      ),
    ],
  );
}

class _BrandedSplashScreen extends StatelessWidget {
  const _BrandedSplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A2E1F),
              Color(0xFF11583B),
              Color(0xFF168A56),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'assets/images/givepoint_icon.png',
                    width: 78,
                    height: 78,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.volunteer_activism_rounded,
                      size: 54,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'GivePoint',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Davao City Donation Center Locator',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: 140,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 4,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF9EE48A),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
