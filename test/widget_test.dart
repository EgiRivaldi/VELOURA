import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/constants/app_constants.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'package:twinslady_kedaton/main.dart';

void main() {
  testWidgets('App renders splash screen with brand title smoke test',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
        ],
        child: const VelouraApp(),
      ),
    );

    // Initial pump to render the splash screen
    await tester.pump();

    // Verify splash brand title and tagline are rendered
    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text('VELOURA'), findsOneWidget);
    expect(find.text(AppConstants.appTagline), findsOneWidget);

    // Advance time past the 3-second splash delay to navigate to login cleanly
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // Verify navigation landed on Login screen without Mode Demo panel
    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(find.text('Mode Demo (Development Only)'), findsNothing);
  });
}
