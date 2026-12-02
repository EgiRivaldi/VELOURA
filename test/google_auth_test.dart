import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'package:twinslady_kedaton/features/auth/google_auth_service.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_transition_screen.dart';
import 'package:twinslady_kedaton/features/auth/register_screen.dart';
import 'package:twinslady_kedaton/features/auth/splash_screen.dart';

class _FakeGoogleAuthService extends GoogleAuthService {
  final Future<GoogleAuthOutcome> Function()? onSignIn;
  UserModel? sessionUser;
  bool signedOutCalled = false;

  _FakeGoogleAuthService({
    this.onSignIn,
    this.sessionUser,
  });

  @override
  UserModel? restoreCurrentSession() => sessionUser;

  @override
  Stream<UserModel?> authStateChanges() => const Stream<UserModel?>.empty();

  @override
  Future<GoogleAuthOutcome> signInWithGoogle() async {
    if (onSignIn != null) return onSignIn!();
    throw const GoogleAuthFailure(
      code: 'popup-closed-by-user',
      message: 'Proses masuk dengan Google dibatalkan.',
      isCancelled: true,
    );
  }

  @override
  Future<void> signOut() async {
    signedOutCalled = true;
    sessionUser = null;
  }
}

void main() {
  group('Real Google Authentication Integration Tests', () {
    testWidgets('Google Login succeeds, sets customer session, and transitions to customer home', (tester) async {
      const googleUser = UserModel(
        id: 'fb_uid_12345',
        name: 'Putri Veloura',
        email: 'putri@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_12345',
        isBackendSynced: false,
      );

      final fakeService = _FakeGoogleAuthService(
        onSignIn: () async => const GoogleAuthOutcome(
          user: googleUser,
          isNewUser: false,
          backendSynced: false,
          syncNotice: 'Autentikasi Google berhasil. Sinkronisasi ke database Laravel belum aktif.',
        ),
      );

      final router = GoRouter(
        initialLocation: AppRoutes.login,
        routes: [
          GoRoute(
            path: AppRoutes.login,
            builder: (_, _) => const LoginScreen(),
          ),
          GoRoute(
            path: AppRoutes.authTransition,
            builder: (_, state) => LoginTransitionScreen(
              args: state.extra! as LoginTransitionArgs,
            ),
          ),
          GoRoute(
            path: AppRoutes.customer,
            builder: (_, _) => const Scaffold(body: Text('CUSTOMER_DASHBOARD')),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(fakeService),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lanjutkan dengan Google'));
      await tester.tap(find.text('Lanjutkan dengan Google'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final user = container.read(currentUserProvider);
      expect(user, isNotNull);
      expect(user!.firebaseUid, 'uid_12345');
      expect(user.role, UserRole.customer);
      expect(user.isGoogleUser, isTrue);

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      expect(find.text('CUSTOMER_DASHBOARD'), findsOneWidget);
    });

    testWidgets('Google Login handles user cancellation without falling back to mock user', (tester) async {
      final fakeService = _FakeGoogleAuthService(
        onSignIn: () async => throw const GoogleAuthFailure(
          code: 'popup-closed-by-user',
          message: 'Proses masuk dengan Google dibatalkan.',
          isCancelled: true,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(fakeService),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const LoginScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lanjutkan dengan Google'));
      await tester.tap(find.text('Lanjutkan dengan Google'));
      await tester.pumpAndSettle();

      expect(find.text('Proses masuk dengan Google dibatalkan.'), findsOneWidget);
      expect(container.read(currentUserProvider), isNull);
      expect(container.read(authLoadingProvider), isFalse);
    });

    testWidgets('Google Register creates customer session and navigates to customer home', (tester) async {
      const newGoogleUser = UserModel(
        id: 'fb_uid_999',
        name: 'Sari Baru',
        email: 'sari@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_999',
        isBackendSynced: false,
      );

      final fakeService = _FakeGoogleAuthService(
        onSignIn: () async => const GoogleAuthOutcome(
          user: newGoogleUser,
          isNewUser: true,
          backendSynced: false,
        ),
      );

      final router = GoRouter(
        initialLocation: AppRoutes.register,
        routes: [
          GoRoute(
            path: AppRoutes.register,
            builder: (_, _) => const RegisterScreen(),
          ),
          GoRoute(
            path: AppRoutes.authTransition,
            builder: (_, state) => LoginTransitionScreen(
              args: state.extra! as LoginTransitionArgs,
            ),
          ),
          GoRoute(
            path: AppRoutes.customer,
            builder: (_, _) => const Scaffold(body: Text('CUSTOMER_HOME_REG')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            googleAuthServiceProvider.overrideWithValue(fakeService),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daftar dengan Google'));
      await tester.tap(find.text('Daftar dengan Google'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1800));
      await tester.pumpAndSettle();

      expect(find.text('CUSTOMER_HOME_REG'), findsOneWidget);
    });

    testWidgets('SplashScreen restores existing Firebase Google session directly to customer home', (tester) async {
      const restoredUser = UserModel(
        id: 'fb_uid_restored',
        name: 'Rina Restored',
        email: 'rina@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_restored',
      );

      final fakeService = _FakeGoogleAuthService(sessionUser: restoredUser);

      final router = GoRouter(
        initialLocation: AppRoutes.splash,
        routes: [
          GoRoute(
            path: AppRoutes.splash,
            builder: (_, _) => const SplashScreen(),
          ),
          GoRoute(
            path: AppRoutes.login,
            builder: (_, _) => const Scaffold(body: Text('LOGIN_PAGE')),
          ),
          GoRoute(
            path: AppRoutes.customer,
            builder: (_, _) => const Scaffold(body: Text('RESTORED_CUSTOMER')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            googleAuthServiceProvider.overrideWithValue(fakeService),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('RESTORED_CUSTOMER'), findsOneWidget);
    });

    test('AuthSessionController.logout signs out from Firebase and clears currentUserProvider', () async {
      const activeUser = UserModel(
        id: 'fb_uid_out',
        name: 'User Logout',
        email: 'logout@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_out',
      );
      final fakeService = _FakeGoogleAuthService(sessionUser: activeUser);
      final container = ProviderContainer(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(fakeService),
        ],
      );
      addTearDown(container.dispose);

      container.read(currentUserProvider.notifier).state = activeUser;
      await container.read(authSessionControllerProvider).logout();

      expect(fakeService.signedOutCalled, isTrue);
      expect(container.read(currentUserProvider), isNull);
    });
  });
}
