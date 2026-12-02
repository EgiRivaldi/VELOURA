import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/repositories/order_repository.dart';
import 'package:twinslady_kedaton/data/repositories/payment_repository.dart';
import 'package:twinslady_kedaton/features/admin/admin_dashboard_page.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/features/customer/providers/order_provider.dart';

void main() {
  group('Final Auth Simplification & QRIS-Only Payment Tests', () {
    testWidgets('LoginScreen only shows Google button (no Facebook or Phone)', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const LoginScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
      expect(find.text('Lanjutkan dengan Facebook'), findsNothing);
      expect(find.text('Lanjutkan dengan No. HP'), findsNothing);
    });

    test('PaymentRepository exposes only QRIS for new transactions and rejects inactive methods', () async {
      final repo = MockPaymentRepository();

      final activeMethods = await repo.getPaymentMethods();
      expect(activeMethods.length, 1);
      expect(activeMethods.first.idPaymentMethod, 'pm_qris');
      expect(activeMethods.first.methodType, 'qris');
      expect(activeMethods.first.isActive, isTrue);

      // Historical methods remain readable with isActive == false
      final historicalDana = await repo.getPaymentMethodById('pm_dana');
      expect(historicalDana, isNotNull);
      expect(historicalDana!.isActive, isFalse);

      // New payment with inactive method is rejected
      expect(
        () => repo.createPayment(
          idOrder: 'ord_test_1',
          idPaymentMethod: 'pm_dana',
          amountToPay: 100000,
        ),
        throwsException,
      );

      // New payment with QRIS succeeds
      final qrisPayment = await repo.createPayment(
        idOrder: 'ord_test_2',
        idPaymentMethod: 'pm_qris',
        amountToPay: 100000,
      );
      expect(qrisPayment.paymentCode.startsWith('NMID-VELOURA-QRIS-'), isTrue);
      expect(qrisPayment.paymentStatus, 'unpaid');
    });

    testWidgets('AdminDashboardPage renders Total Uang Masuk Toko and recent incoming payments', (tester) async {
      final orderRepo = MockOrderRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            orderRepositoryProvider.overrideWithValue(orderRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AdminDashboardPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Total Uang Masuk Toko'), findsOneWidget);
      expect(find.text('Riwayat Uang Masuk Terbaru'), findsOneWidget);
      expect(find.text('LUNAS'), findsWidgets);
    });
  });
}
