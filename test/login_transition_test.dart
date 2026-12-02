import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_transition_screen.dart';

void main() {
  group('Account Entry Animation (LoginTransitionScreen)', () {
    testWidgets(
      'renders greeting and navigates to target route after animation completes',
      (tester) async {
        final router = GoRouter(
          initialLocation: AppRoutes.authTransition,
          routes: [
            GoRoute(
              path: AppRoutes.authTransition,
              builder: (context, state) => const LoginTransitionScreen(
                args: LoginTransitionArgs(
                  targetRoute: AppRoutes.customer,
                  userName: 'Aisyah Demo',
                  role: UserRole.customer,
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.customer,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('CUSTOMER_HOME_OK'))),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Selamat Datang, Aisyah Demo'), findsOneWidget);
        expect(find.text('Member VELOURA'), findsOneWidget);
        expect(find.text('Menyiapkan koleksi VELOURA untukmu...'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pumpAndSettle();

        expect(find.text('CUSTOMER_HOME_OK'), findsOneWidget);
      },
    );

    testWidgets(
      'displays role-specific copy for Admin Toko and Super Admin without overflow on 320dp',
      (tester) async {
        tester.view.physicalSize = const Size(320 * 2, 640 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final adminRouter = GoRouter(
          initialLocation: AppRoutes.authTransition,
          routes: [
            GoRoute(
              path: AppRoutes.authTransition,
              builder: (context, state) => const LoginTransitionScreen(
                args: LoginTransitionArgs(
                  targetRoute: AppRoutes.admin,
                  userName: 'Siti Kasir',
                  role: UserRole.admin,
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.admin,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('ADMIN_PANEL_OK'))),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: adminRouter,
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Admin Toko'), findsOneWidget);
        expect(find.text('Selamat Datang, Siti Kasir'), findsOneWidget);
        expect(
          find.text('Membuka panel Admin Toko VELOURA...'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(milliseconds: 1100));
        await tester.pumpAndSettle();
        expect(find.text('ADMIN_PANEL_OK'), findsOneWidget);
      },
    );

    testWidgets(
      'LoginScreen demo role tap routes through account entry animation to destination',
      (tester) async {
        final router = GoRouter(
          initialLocation: AppRoutes.login,
          routes: [
            GoRoute(
              path: AppRoutes.login,
              builder: (context, state) => const LoginScreen(),
            ),
            GoRoute(
              path: AppRoutes.authTransition,
              builder: (context, state) {
                final args = state.extra! as LoginTransitionArgs;
                return LoginTransitionScreen(args: args);
              },
            ),
            GoRoute(
              path: AppRoutes.superAdmin,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('SUPER_ADMIN_OK'))),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );

        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Super Admin'));
        await tester.tap(find.text('Super Admin'));
        // Allow mock auth delay (400ms) and route fade-in (280ms) to complete
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(LoginTransitionScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(LoginTransitionScreen),
            matching: find.text('Super Admin'),
          ),
          findsOneWidget,
        );
        expect(
          find.text('Membuka Owner Monitoring Panel VELOURA...'),
          findsOneWidget,
        );

        // Allow transition animation timer (1450ms) to finish
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pumpAndSettle();

        expect(find.text('SUPER_ADMIN_OK'), findsOneWidget);
      },
    );
  });
}
