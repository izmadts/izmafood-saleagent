import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'navigation.dart';
import 'services/fcm_service.dart';
import 'providers/auth_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/customer_provider.dart';
import 'providers/product_provider.dart';
import 'providers/sale_provider.dart';
import 'providers/commission_provider.dart';
import 'providers/report_provider.dart';
import 'providers/golden_club_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/payment_provider.dart';
import 'providers/task_provider.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/customers_screen.dart';
import 'screens/products_screen.dart';
import 'screens/create_sale_screen.dart';
import 'screens/sales_history_screen.dart';
import 'screens/sale_detail_screen.dart';
import 'screens/commissions_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/golden_club_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/payments_screen.dart';
import 'screens/invoice_preview_screen.dart';
import 'screens/tasks_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await FcmService.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => SaleProvider()),
        ChangeNotifierProvider(create: (_) => CommissionProvider()),
        ChangeNotifierProvider(create: (_) => ReportProvider()),
        ChangeNotifierProvider(create: (_) => GoldenClubProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => PaymentProvider()),
        ChangeNotifierProvider(create: (_) => TaskProvider()),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'IZMA فروخت',
        debugShowCheckedModeBanner: false,
        // Android 15+ makes every app draw edge-to-edge, i.e. UNDER the system
        // navigation bar (Home/Back buttons or the gesture bar). Nothing in
        // the app padded for that, so the last thing on every screen - the
        // Save Sale / Submit Payment buttons, the last list row - ended up
        // half-hidden behind the system buttons and couldn't be scrolled
        // clear. Reserving the bottom inset once, here, fixes every screen
        // and every dialog/sheet at the same time.
        builder: (context, child) => ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          fontFamily: 'Roboto',
          // Everything drawn on the blue app bar is set explicitly. Left to
          // the Material 3 defaults, tab labels inside the bar came out
          // dark-blue-on-blue (nearly invisible on Reports / Golden Club /
          // Payments) and the bar re-tinted itself when a list scrolled
          // under it.
          appBarTheme: AppBarTheme(
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            centerTitle: false,
            backgroundColor: Colors.blue.shade700,
            foregroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.white, size: 26),
            actionsIconTheme: const IconThemeData(color: Colors.white, size: 26),
            titleTextStyle: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
            systemOverlayStyle: SystemUiOverlayStyle.light,
          ),
          tabBarTheme: const TabBarThemeData(
            labelColor: Colors.white,
            unselectedLabelColor: Color(0xCCFFFFFF),
            labelStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            unselectedLabelStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            indicatorColor: Colors.white,
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        home: const _AuthGate(),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const DashboardScreen(),
          '/customers': (context) => const CustomersScreen(),
          '/products': (context) => const ProductsScreen(),
          '/create-sale': (context) => const CreateSaleScreen(),
          '/sales': (context) => const SalesHistoryScreen(),
          '/sale-detail': (context) {
            final saleId = ModalRoute.of(context)?.settings.arguments as int;
            return SaleDetailScreen(saleId: saleId);
          },
          '/commissions': (context) => const CommissionsScreen(),
          '/reports': (context) => const ReportsScreen(),
          '/golden-club': (context) => const GoldenClubScreen(),
          '/profile': (context) => const ProfileScreen(),
          '/notifications': (context) => const NotificationsScreen(),
          '/payments': (context) => const PaymentsScreen(),
          '/tasks': (context) {
            final tab = ModalRoute.of(context)?.settings.arguments;
            return TasksScreen(initialTab: tab is int ? tab : 0);
          },
          '/invoice': (context) {
            final saleId = ModalRoute.of(context)?.settings.arguments as int;
            return InvoicePreviewScreen(saleId: saleId);
          },
        },
      ),
    );
  }
}

/// Waits for the startup session check (stored-token validation against
/// `/me`) before deciding whether to show the login screen or the app -
/// otherwise a valid session would flash the login screen for a moment.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        if (authProvider.isCheckingSession) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/logo.png', width: 220, fit: BoxFit.contain),
                  const SizedBox(height: 32),
                  const CircularProgressIndicator(),
                ],
              ),
            ),
          );
        }
        return authProvider.isAuthenticated ? const DashboardScreen() : const LoginScreen();
      },
    );
  }
}
