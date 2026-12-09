import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/core/widgets/glass_search_bar.dart';
import 'package:twinslady_kedaton/data/repositories/category_repository.dart';
import 'package:twinslady_kedaton/data/repositories/product_repository.dart';
import 'package:twinslady_kedaton/features/customer/customer_shell.dart';
import 'package:twinslady_kedaton/features/customer/providers/product_provider.dart';

void main() {
  group('Beranda GlassSearchBar & In-Place Search', () {
    testWidgets(
      'tapping search bar stays on Beranda tab and filters products in place',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            productRepositoryProvider.overrideWithValue(MockProductRepository()),
            categoryRepositoryProvider.overrideWithValue(
              MockCategoryRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CustomerShell(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(container.read(customerTabProvider), 0);
        expect(find.byType(GlassSearchBar), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);

        // Tap the Beranda glass search bar: must stay on Beranda (tab index 0).
        await tester.tap(find.byType(GlassSearchBar));
        await tester.pumpAndSettle();
        expect(container.read(customerTabProvider), 0);

        // Type a query and verify results render right on Beranda.
        await tester.enterText(
          find.descendant(
            of: find.byType(GlassSearchBar),
            matching: find.byType(TextField),
          ),
          'Claire',
        );
        await tester.pumpAndSettle();

        expect(container.read(customerTabProvider), 0);
        expect(find.text('Hasil pencarian "Claire"'), findsOneWidget);
        expect(find.text('Claire Shoulder Bag Premium'), findsOneWidget);

        // Clear via clear button and verify normal Beranda sections return.
        await tester.tap(find.byTooltip('Hapus pencarian'));
        await tester.pumpAndSettle();

        expect(find.text('Hasil pencarian "Claire"'), findsNothing);
        expect(find.text('Kategori Pilihan'), findsOneWidget);
      },
    );

    testWidgets(
      'unmatched query shows empty state on Beranda and Escape clears query',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              productRepositoryProvider.overrideWithValue(
                MockProductRepository(),
              ),
              categoryRepositoryProvider.overrideWithValue(
                MockCategoryRepository(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CustomerShell(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final fieldFinder = find.descendant(
          of: find.byType(GlassSearchBar),
          matching: find.byType(TextField),
        );
        await tester.tap(fieldFinder);
        await tester.enterText(fieldFinder, 'zzztidakada999');
        await tester.pumpAndSettle();

        expect(find.text('Produk Tidak Ditemukan'), findsOneWidget);
        expect(find.text('Tampilkan Semua Beranda'), findsOneWidget);

        // Escape clears the query while focused.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Produk Tidak Ditemukan'), findsNothing);
        expect(find.text('Kategori Pilihan'), findsOneWidget);
      },
    );
  });
}
