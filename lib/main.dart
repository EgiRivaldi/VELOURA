import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twinslady_kedaton/core/constants/app_constants.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/services/firebase_initializer.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseInitState.initializeSafely();
  runApp(
    const ProviderScope(
      child: VelouraApp(),
    ),
  );
}

typedef TwinsladyApp = VelouraApp;

class VelouraApp extends ConsumerWidget {
  const VelouraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sinkronkan perubahan auth state Firebase dengan currentUserProvider
    ref.listen(firebaseAuthStateProvider, (_, next) {
      next.whenData((fbUser) {
        final current = ref.read(currentUserProvider);
        if (fbUser != null) {
          if (current == null || current.firebaseUid == fbUser.firebaseUid) {
            ref.read(currentUserProvider.notifier).state = fbUser;
          }
        } else if (current != null && current.isGoogleUser) {
          ref.read(currentUserProvider.notifier).state = null;
        }
      });
    });

    return MaterialApp.router(
      title: AppConstants.appFullName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
    );
  }
}
