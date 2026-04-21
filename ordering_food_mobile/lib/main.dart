import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/menu_provider.dart';
import 'providers/order_tracking_provider.dart';
import 'screens/login_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/menu_screen.dart';
import 'services/auth_service.dart';
import 'services/menu_service.dart';
import 'services/order_service.dart';
import 'services/review_service.dart';
import 'services/admin_service.dart';
import 'services/settings_service.dart';
import 'services/wallet_service.dart';
import 'services/socket_service.dart';
import 'services/token_storage.dart';
import 'services/qrpay_service.dart';
import 'services/delivery_service.dart';
import 'services/user_service.dart';
import 'services/push_notifications_service.dart';
import 'services/offline_checkout_storage.dart';
import 'screens/delivery_dashboard_screen.dart';
import 'screens/splash_screen.dart';
import 'providers/offline_checkout_provider.dart';
import 'theme/app_theme.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final tokenStorage = TokenStorage();
  final apiClient = ApiClient(tokenStorage: tokenStorage);
  final authService = AuthService(api: apiClient);
  final menuService = MenuService(api: apiClient);
  final orderService = OrderService(api: apiClient);
  final reviewService = ReviewService(api: apiClient);
  final adminService = AdminService(api: apiClient);
  final settingsService = SettingsService(api: apiClient);
  final walletService = WalletService(api: apiClient);
  final socketService = SocketService(tokenStorage: tokenStorage);
  final userService = UserService(api: apiClient);
  final pushNotificationsService = PushNotificationsService(api: apiClient);
  final offlineCheckoutStorage = OfflineCheckoutStorage();
  final qrPayService = QrPayService(api: apiClient);
  final deliveryService = DeliveryService(api: apiClient);

  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStorage>.value(value: tokenStorage),
        Provider<ApiClient>.value(value: apiClient),
        Provider<AuthService>.value(value: authService),
        Provider<MenuService>.value(value: menuService),
        Provider<OrderService>.value(value: orderService),
        Provider<ReviewService>.value(value: reviewService),
        Provider<AdminService>.value(value: adminService),
        Provider<SettingsService>.value(value: settingsService),
        Provider<WalletService>.value(value: walletService),
        Provider<SocketService>.value(value: socketService),
        Provider<UserService>.value(value: userService),
        Provider<OfflineCheckoutStorage>.value(value: offlineCheckoutStorage),
        Provider<QrPayService>.value(value: qrPayService),
        Provider<DeliveryService>.value(value: deliveryService),
        Provider<PushNotificationsService>.value(
          value: pushNotificationsService,
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(
            tokenStorage: tokenStorage,
            authService: authService,
            socketService: socketService,
          )..init(),
        ),
        ChangeNotifierProvider<CartProvider>(create: (_) => CartProvider()),
        ChangeNotifierProvider<MenuProvider>(
          create: (_) => MenuProvider(
            menuService: menuService,
            socketService: socketService,
          ),
        ),
        ChangeNotifierProvider<OrderTrackingProvider>(
          create: (_) => OrderTrackingProvider(
            orderService: orderService,
            socketService: socketService,
          ),
        ),

        ChangeNotifierProvider<OfflineCheckoutProvider>(
          create: (_) => OfflineCheckoutProvider(
            orderService: orderService,
            storage: offlineCheckoutStorage,
          )..init(),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IUGB Food Services',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      navigatorKey: appNavigatorKey,
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/auth': (context) => const PushGate(child: AuthGate()),
        '/login': (context) => const LoginScreen(),
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (auth.user == null) {
      return const LoginScreen();
    }

    if (auth.user!.role == 'admin' || auth.user!.role == 'staff') {
      return const AdminDashboardScreen();
    }
    if (auth.user!.role == 'delivery') {
      return const DeliveryDashboardScreen();
    }
    return const MenuScreen();
  }
}

class PushGate extends StatefulWidget {
  const PushGate({super.key, required this.child});

  final Widget child;

  @override
  State<PushGate> createState() => _PushGateState();
}

class _PushGateState extends State<PushGate> {
  bool _registered = false;
  bool _promptedWeb = false;
  bool _navKeySet = false;
  bool _preloadedMenu = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final auth = context.watch<AuthProvider>();
    final push = context.read<PushNotificationsService>();

    if (!_navKeySet) {
      _navKeySet = true;
      push.setNavigatorKey(appNavigatorKey);
    }

    if (auth.user != null && !_registered) {
      if (kIsWeb) {
        if (!_promptedWeb) {
          _promptedWeb = true;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Notifications'),
                content: const Text(
                  'Enable notifications to receive order status updates.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Later'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Enable'),
                  ),
                ],
              ),
            );

            if (!mounted) return;
            if (ok == true) {
              _registered = true;
              await push.initAndRegister();
            }
          });
        }
      } else {
        _registered = true;
        push.initAndRegister();
      }
    }

    if (auth.user != null && !_preloadedMenu) {
      final role = auth.user!.role;
      if (role != 'admin' && role != 'staff') {
        _preloadedMenu = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          try {
            await context.read<MenuProvider>().loadAll();
          } catch (_) {}
        });
      }
    }

    if (auth.user == null && _registered) {
      _registered = false;
      _promptedWeb = false;
      _preloadedMenu = false;
      push.unregisterCurrentToken();
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  void _incrementCounter() {
    setState(() {
      // This call to setState tells the Flutter framework that something has
      // changed in this State, which causes it to rerun the build method below
      // so that the display can reflect the updated values. If we changed
      // _counter without calling setState(), then the build method would not be
      // called again, and so nothing would appear to happen.
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      appBar: AppBar(
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(widget.title),
      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: Column(
          // Column is also a layout widget. It takes a list of children and
          // arranges them vertically. By default, it sizes itself to fit its
          // children horizontally, and tries to be as tall as its parent.
          //
          // Column has various properties to control how it sizes itself and
          // how it positions its children. Here we use mainAxisAlignment to
          // center the children vertically; the main axis here is the vertical
          // axis because Columns are vertical (the cross axis would be
          // horizontal).
          //
          // TRY THIS: Invoke "debug painting" (choose the "Toggle Debug Paint"
          // action in the IDE, or press "p" in the console), to see the
          // wireframe for each widget.
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ), // This trailing comma makes auto-formatting nicer for build methods.
    );
  }
}
