import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'package:twinslady_kedaton/features/auth/google_auth_service.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_transition_screen.dart';
import 'package:twinslady_kedaton/features/auth/register_screen.dart';
import 'package:twinslady_kedaton/features/auth/splash_screen.dart';

class _FakeGoogleAuthService extends GoogleAuthService {
  final Future<GoogleIdTokenPayload> Function()? onAcquireToken;
  bool signedOutCalled = false;

  _FakeGoogleAuthService({this.onAcquireToken});

  @override
  Future<GoogleIdTokenPayload> acquireGoogleIdToken() async {
    if (onAcquireToken != null) return onAcquireToken!();
    throw const GoogleAuthFailure(
      code: 'popup-closed-by-user',
      message: 'Proses masuk dengan Google dibatalkan.',
      isCancelled: true,
    );
  }

  @override
  Future<void> signOut() async {
    signedOutCalled = true;
  }
}

class _FakeBackendAuthRepository extends MockAuthRepository {
  UserModel? backendSessionUser;
  final Future<FirebaseBackendAuthResult> Function(String idToken)? onFirebaseLogin;
  bool logoutCalled = false;

  _FakeBackendAuthRepository({
    this.backendSessionUser,
    this.onFirebaseLogin,
  });

  @override
  Future<UserModel?> getCurrentUser() async => backendSessionUser;

  @override
  Future<FirebaseBackendAuthResult> loginWithFirebaseIdToken(
    String idToken,
  ) async {
    if (onFirebaseLogin != null) return onFirebaseLogin!(idToken);
    throw const AuthFailure(
      message: 'Token Google tidak valid.',
      statusCode: 401,
    );
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
    backendSessionUser = null;
  }
}

void main() {
  group('Phase 2 Firebase -> Laravel Backend Google Auth Integration Tests', () {
    testWidgets(
        'Google Login exchanges Firebase ID token with backend and transitions to customer home',
        (tester) async {
      const syncedUser = UserModel(
        id: '42',
        name: 'Putri Veloura',
        email: 'putri@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_12345',
        isBackendSynced: true,
      );

      final fakeGoogle = _FakeGoogleAuthService(
        onAcquireToken: () async => const GoogleIdTokenPayload(
          idToken: 'signed.firebase.idtoken',
          isNewFirebaseUser: false,
        ),
      );
      final fakeRepo = _FakeBackendAuthRepository(
        onFirebaseLogin: (token) async {
          expect(token, 'signed.firebase.idtoken');
          return const FirebaseBackendAuthResult(
            user: syncedUser,
            isNewUser: false,
          );
        },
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
          googleAuthServiceProvider.overrideWithValue(fakeGoogle),
          authRepositoryProvider.overrideWithValue(fakeRepo),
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
      expect(user!.id, '42');
      expect(user.firebaseUid, 'uid_12345');
      expect(user.isBackendSynced, isTrue);
      expect(user.role, UserRole.customer);

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      expect(find.text('CUSTOMER_DASHBOARD'), findsOneWidget);
    });

    testWidgets(
        'Google Login handles user cancellation without falling back to mock user',
        (tester) async {
      final fakeGoogle = _FakeGoogleAuthService();
      final fakeRepo = _FakeBackendAuthRepository();

      final container = ProviderContainer(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(fakeGoogle),
          authRepositoryProvider.overrideWithValue(fakeRepo),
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

    testWidgets(
        'Google Register verifies ID token with backend and navigates to customer home',
        (tester) async {
      const newGoogleUser = UserModel(
        id: '99',
        name: 'Sari Baru',
        email: 'sari@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_999',
        isBackendSynced: true,
      );

      final fakeGoogle = _FakeGoogleAuthService(
        onAcquireToken: () async => const GoogleIdTokenPayload(
          idToken: 'signed.firebase.regtoken',
          isNewFirebaseUser: true,
        ),
      );
      final fakeRepo = _FakeBackendAuthRepository(
        onFirebaseLogin: (_) async => const FirebaseBackendAuthResult(
          user: newGoogleUser,
          isNewUser: true,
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
            googleAuthServiceProvider.overrideWithValue(fakeGoogle),
            authRepositoryProvider.overrideWithValue(fakeRepo),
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

    testWidgets(
        'SplashScreen restores session via Laravel backend /auth/me directly to customer home',
        (tester) async {
      const restoredUser = UserModel(
        id: '55',
        name: 'Rina Restored',
        email: 'rina@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_restored',
        isBackendSynced: true,
      );

      final fakeRepo = _FakeBackendAuthRepository(
        backendSessionUser: restoredUser,
      );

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
            authRepositoryProvider.overrideWithValue(fakeRepo),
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

    test(
        'AuthSessionController.logout revokes backend session, signs out Firebase, and clears user',
        () async {
      const activeUser = UserModel(
        id: '77',
        name: 'User Logout',
        email: 'logout@gmail.com',
        role: UserRole.customer,
        authProvider: 'google',
        firebaseUid: 'uid_out',
        isBackendSynced: true,
      );
      final fakeGoogle = _FakeGoogleAuthService();
      final fakeRepo = _FakeBackendAuthRepository(
        backendSessionUser: activeUser,
      );
      final container = ProviderContainer(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(fakeGoogle),
          authRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      container.read(currentUserProvider.notifier).state = activeUser;
      await container.read(authSessionControllerProvider).logout();

      expect(fakeRepo.logoutCalled, isTrue);
      expect(fakeGoogle.signedOutCalled, isTrue);
      expect(container.read(currentUserProvider), isNull);
    });
  });
}
