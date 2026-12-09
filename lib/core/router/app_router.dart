import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/features/admin/add_product_screen.dart';
import 'package:twinslady_kedaton/features/admin/admin_shell.dart';
import 'package:twinslady_kedaton/features/auth/admin_login_screen.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'package:twinslady_kedaton/features/auth/forgot_password_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_transition_screen.dart';
import 'package:twinslady_kedaton/features/auth/register_screen.dart';
import 'package:twinslady_kedaton/features/auth/splash_screen.dart';
import 'package:twinslady_kedaton/features/customer/address_screen.dart';
import 'package:twinslady_kedaton/features/customer/cart_screen.dart';
import 'package:twinslady_kedaton/features/customer/checkout_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_order_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_pickup_code_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_shell.dart';
import 'package:twinslady_kedaton/features/customer/edit_profile_screen.dart';
import 'package:twinslady_kedaton/features/customer/help_screen.dart';
import 'package:twinslady_kedaton/features/customer/payment_instruction_screen.dart';
import 'package:twinslady_kedaton/features/customer/product_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/settings_screen.dart';
import 'package:twinslady_kedaton/features/customer/wishlist_screen.dart';
import 'package:twinslady_kedaton/features/super_admin/sa_notifications_page.dart';
import 'package:twinslady_kedaton/features/super_admin/super_admin_shell.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String authTransition = '/auth-transition';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String customer = '/customer';
  static const String productDetail = '/product/:id';
  static const String cart = '/cart';
  static const String checkout = '/checkout';
  static const String orderDetail = '/orders/:id';
  static const String paymentInstruction = '/payment/:id';
  static const String pickupCode = '/pickup/:id';
  static const String editProfile = '/customer/edit-profile';
  static const String address = '/customer/address';
  static const String wishlist = '/customer/wishlist';
  static const String settings = '/customer/settings';
  static const String help = '/customer/help';
  static const String saNotifications = '/sa-notifications';
  static const String admin = '/admin';
  static const String adminLogin = '/admin-login';
  static const String adminAddProduct = '/admin/add-product';
  static const String adminEditProduct = '/admin/edit-product/:id';
  static const String superAdmin = '/super-admin';
}

final GlobalKey<NavigatorState> rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

CustomTransitionPage<void> _buildSmoothEntryPage({
  required LocalKey key,
  required Widget child,
  Duration duration = const Duration(milliseconds: 380),
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Evaluasi guard navigasi berbasis autentikasi & role.
/// Catatan keamanan: guard ini untuk pengalaman navigasi UI; otorisasi utama tetap di backend Laravel.
String? evaluateRouteRedirect({
  required String location,
  required UserModel? user,
}) {
  final isPublicAuthRoute = location == AppRoutes.login ||
      location == AppRoutes.register ||
      location == AppRoutes.adminLogin ||
      location == AppRoutes.forgotPassword;
  final isSplashOrTransition =
      location == AppRoutes.splash || location == AppRoutes.authTransition;

  final isAdminArea =
      location == AppRoutes.admin || location.startsWith('${AppRoutes.admin}/');
  final isSuperAdminArea = location == AppRoutes.superAdmin ||
      location.startsWith('${AppRoutes.superAdmin}/') ||
      location == AppRoutes.saNotifications;
  final isCustomerArea = location == AppRoutes.customer ||
      location.startsWith('${AppRoutes.customer}/') ||
      location == AppRoutes.cart ||
      location == AppRoutes.checkout ||
      location.startsWith('/orders/') ||
      location.startsWith('/payment/') ||
      location.startsWith('/pickup/') ||
      location.startsWith('/product/');

  if (user == null) {
    if (isSplashOrTransition || isPublicAuthRoute) {
      return null;
    }
    if (isAdminArea || isSuperAdminArea) {
      return AppRoutes.adminLogin;
    }
    return AppRoutes.login;
  }

  // User sudah terautentikasi: hindari kembali ke halaman login/register publik
  if (isPublicAuthRoute) {
    return targetRouteForRole(user.role);
  }

  if (user.isCustomer && (isAdminArea || isSuperAdminArea)) {
    return AppRoutes.customer;
  }

  if (user.isAdmin && (isSuperAdminArea || isCustomerArea)) {
    return AppRoutes.admin;
  }

  if (user.isSuperAdmin && isCustomerArea) {
    return AppRoutes.superAdmin;
  }

  return null;
}

List<RouteBase> _buildRoutes() => [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminLogin,
        name: 'adminLogin',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        name: 'forgotPassword',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.authTransition,
        name: 'authTransition',
        pageBuilder: (context, state) {
          final args = state.extra is LoginTransitionArgs
              ? state.extra! as LoginTransitionArgs
              : const LoginTransitionArgs(
                  targetRoute: AppRoutes.customer,
                  userName: '',
                  role: UserRole.customer,
                );
          return _buildSmoothEntryPage(
            key: state.pageKey,
            duration: const Duration(milliseconds: 280),
            child: LoginTransitionScreen(args: args),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.register,
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.customer,
        name: 'customer',
        pageBuilder: (context, state) => _buildSmoothEntryPage(
          key: state.pageKey,
          child: const CustomerShell(),
        ),
      ),
      GoRoute(
        path: AppRoutes.productDetail,
        name: 'productDetail',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ProductDetailScreen(idProduct: id);
        },
      ),
      GoRoute(
        path: AppRoutes.cart,
        name: 'cart',
        builder: (context, state) => const CartScreen(),
      ),
      GoRoute(
        path: AppRoutes.checkout,
        name: 'checkout',
        builder: (context, state) => const CheckoutScreen(),
      ),
      GoRoute(
        path: AppRoutes.orderDetail,
        name: 'orderDetail',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return CustomerOrderDetailScreen(idOrder: id);
        },
      ),
      GoRoute(
        path: AppRoutes.paymentInstruction,
        name: 'paymentInstruction',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return PaymentInstructionScreen(idOrder: id);
        },
      ),
      GoRoute(
        path: AppRoutes.pickupCode,
        name: 'pickupCode',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return CustomerPickupCodeScreen(idOrder: id);
        },
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        name: 'editProfile',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.address,
        name: 'address',
        builder: (context, state) => const AddressScreen(),
      ),
      GoRoute(
        path: AppRoutes.wishlist,
        name: 'wishlist',
        builder: (context, state) => const WishlistScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.help,
        name: 'help',
        builder: (context, state) => const HelpScreen(),
      ),
      GoRoute(
        path: AppRoutes.saNotifications,
        name: 'saNotifications',
        builder: (context, state) => const SANotificationsPage(),
      ),
      GoRoute(
        path: AppRoutes.admin,
        name: 'admin',
        pageBuilder: (context, state) => _buildSmoothEntryPage(
          key: state.pageKey,
          child: const AdminShell(),
        ),
      ),
      GoRoute(
        path: AppRoutes.adminAddProduct,
        name: 'adminAddProduct',
        builder: (context, state) => const AddProductScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminEditProduct,
        name: 'adminEditProduct',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AddProductScreen(productId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.superAdmin,
        name: 'superAdmin',
        pageBuilder: (context, state) => _buildSmoothEntryPage(
          key: state.pageKey,
          child: const SuperAdminShell(),
        ),
      ),
    ];

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<UserModel?>(currentUserProvider, (_, _) {
    refreshNotifier.refresh();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final user = ref.read(currentUserProvider);
      return evaluateRouteRedirect(
        location: state.matchedLocation,
        user: user,
      );
    },
    routes: _buildRoutes(),
  );
});

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  routes: _buildRoutes(),
);
