import 'package:flutter/material.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/verify_email_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/cart/presentation/pages/cart_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/dashboard/presentation/pages/settings_page.dart';
import '../../features/order/data/models/order_model.dart';
import '../../features/order/presentation/pages/checkout_page.dart';
import '../../features/order/presentation/pages/my_orders_page.dart';
import '../../features/order/presentation/pages/order_success_page.dart';
import 'auth_guard.dart';

class AppRouter {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String verifyEmail = '/verify-email';
  static const String dashboard = '/dashboard';
  static const String cart = '/cart';
  static const String checkout = '/checkout';
  static const String orderSuccess = '/order-success';
  static const String myOrders = '/my-orders';
  static const String settings = '/settings';

  static Map<String, WidgetBuilder> get routes => {
        splash: (_) => const SplashPage(),
        login: (_) => const LoginPage(),
        register: (_) => const RegisterPage(),
        verifyEmail: (_) => const VerifyEmailPage(),
        dashboard: (_) => const AuthGuard(child: DashboardPage()),
        cart: (_) => const AuthGuard(child: CartPage()),
        checkout: (_) => const AuthGuard(child: CheckoutPage()),
        myOrders: (_) => const AuthGuard(child: MyOrdersPage()),
        settings: (_) => const AuthGuard(child: SettingsPage()),
        orderSuccess: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          if (args is OrderModel) {
            return AuthGuard(child: OrderSuccessPage(order: args));
          }
          if (args is Map<String, dynamic>) {
            final order = args['order'];
            final launch = args['launchPayment'] as bool? ?? false;
            if (order is OrderModel) {
              return AuthGuard(child: OrderSuccessPage(order: order, launchPayment: launch));
            }
          }
          return const Scaffold(
            body: Center(child: Text('Order tidak ditemukan')),
          );
        },
      };
}
