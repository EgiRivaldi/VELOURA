import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/features/auth/register_screen.dart';

void main() {
  testWidgets('RegisterScreen renders form fields and social register buttons', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun Baru'), findsOneWidget);
    expect(find.text('Nama Lengkap'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Konfirmasi Password'), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);

    // Only Google social registration option should be shown
    expect(find.text('Daftar dengan Google'), findsOneWidget);
    expect(find.text('Daftar dengan Facebook'), findsNothing);
    expect(find.text('Daftar dengan No. HP'), findsNothing);
    expect(find.text('Sudah punya akun? '), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);

    // Tap Google register button on non-web VM test: triggers real GoogleAuthService
    // which safely reports web-only Firebase configuration without falling back to mock
    await tester.ensureVisible(find.text('Daftar dengan Google'));
    await tester.tap(find.text('Daftar dengan Google'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Login Google saat ini baru dikonfigurasi untuk versi Web'),
      findsOneWidget,
    );
  });
}
