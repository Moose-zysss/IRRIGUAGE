import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers/connection_service.dart';
import 'providers/history_provider.dart';
import 'providers/sensor_provider.dart';
import 'providers/threshold_provider.dart';
import 'screens/splash_screen.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
        // 1. ThresholdProvider – depends only on SharedPreferences
        ChangeNotifierProvider(create: (_) => ThresholdProvider(prefs)),
        // 2. HistoryProvider – independent (no dependencies)
        ChangeNotifierProvider(create: (_) => HistoryProvider()),
        // 3. SensorProvider – depends on ThresholdProvider and HistoryProvider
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
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Irrigauge',
        theme: ThemeData(
          fontFamily: 'Poppins',
          scaffoldBackgroundColor: Colors.transparent,
          primarySwatch: Colors.teal,
        ),
        home: const SplashScreen(),
      ),
    );
  }
}
