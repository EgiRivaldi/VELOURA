import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/features/admin/add_product_screen.dart';
import 'package:twinslady_kedaton/features/admin/admin_shell.dart';
import 'package:twinslady_kedaton/features/auth/admin_login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_transition_screen.dart';
import 'package:twinslady_kedaton/features/auth/register_screen.dart';
import 'package:twinslady_kedaton/features/auth/splash_screen.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/features/customer/cart_screen.dart';
import 'package:twinslady_kedaton/features/customer/checkout_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_order_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_pickup_code_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_shell.dart';
import 'package:twinslady_kedaton/features/customer/payment_instruction_screen.dart';
import 'package:twinslady_kedaton/features/customer/product_detail_screen.dart';
import 'package:twinslady_kedaton/features/super_admin/sa_notifications_page.dart';
import 'package:twinslady_kedaton/features/customer/address_screen.dart';
import 'package:twinslady_kedaton/features/customer/edit_profile_screen.dart';
import 'package:twinslady_kedaton/features/customer/help_screen.dart';
import 'package:twinslady_kedaton/features/customer/settings_screen.dart';
import 'package:twinslady_kedaton/features/customer/wishlist_screen.dart';
import 'package:twinslady_kedaton/features/super_admin/super_admin_shell.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String authTransition = '/auth-transition';
  static const String register = '/register';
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

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: AppRoutes.splash,
  routes: [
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
      path: AppRoutes.superAdmin,
      name: 'superAdmin',
      pageBuilder: (context, state) => _buildSmoothEntryPage(
        key: state.pageKey,
        child: const SuperAdminShell(),
      ),
    ),
  ],
);
