import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_info.dart';
import 'theme/app_theme.dart';
import 'providers/connection_service.dart';
import 'providers/history_provider.dart';
import 'providers/sensor_provider.dart';
import 'providers/threshold_provider.dart';
import 'screens/dashboard_screens.dart';
import 'screens/history_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/threshold_screen.dart';
import 'services/notification_service.dart';
import 'widgets/app_notice.dart';
import 'widgets/connection_screen.dart';
import 'widgets/connection_status_overlay.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge, overlays: []);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  await Firebase.initializeApp();
  final prefs = await SharedPreferences.getInstance();
  await NotificationService().init();
  await ConnectionService().init();

  FlutterNativeSplash.remove();
  runApp(MyApp(prefs: prefs));
}

class MyApp extends StatelessWidget {
  final SharedPreferences prefs;

  const MyApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeController(prefs)),
        ChangeNotifierProvider(create: (_) => ThresholdProvider(prefs)),
        ChangeNotifierProvider(create: (_) => HistoryProvider()),
        ChangeNotifierProxyProvider<ThresholdProvider, SensorProvider>(
          create:
              (context) => SensorProvider(
                thresholdProvider: context.read<ThresholdProvider>(),
                historyProvider: context.read<HistoryProvider>(),
              ),
          update:
              (_, thresholdProvider, previous) =>
                  previous ??
                  SensorProvider(
                    thresholdProvider: thresholdProvider,
                    historyProvider: context.read<HistoryProvider>(),
                  ),
        ),
      ],
      child: Consumer<ThemeController>(
        builder:
            (context, appearance, _) => MaterialApp(
              scaffoldMessengerKey: appMessengerKey,
              navigatorKey: appNavigatorKey,
              // One app-wide status bar for no internet / slow internet / device lost.
              builder: (context, child) {
                final isLight =
                    Theme.of(context).brightness == Brightness.light;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                    statusBarIconBrightness:
                        isLight ? Brightness.dark : Brightness.light,
                    statusBarBrightness:
                        isLight ? Brightness.light : Brightness.dark,
                    systemNavigationBarIconBrightness:
                        isLight ? Brightness.dark : Brightness.light,
                  ),
                  child: ConnectionStatusOverlay(
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
              },
              debugShowCheckedModeBanner: false,
              title: AppInfo.appName,
              theme: AppTheme.forAppearance(appearance.appearance),
              themeAnimationDuration: const Duration(milliseconds: 200),
              home: const SplashScreen(),
              routes: {
                '/home': (context) {
                  final user = FirebaseAuth.instance.currentUser;
                  assert(user != null, 'No user logged in');
                  return DashboardScreen(user: user!);
                },
                '/history': (context) => const HistoryScreen(),
                '/threshold': (context) => const ThresholdScreen(),
                '/connection': (context) => const ConnectionScreen(),
              },
            ),
      ),
    );
  }
}
