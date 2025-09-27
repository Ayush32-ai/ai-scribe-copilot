import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'src/app.dart';
import 'src/services/recording_history_service.dart';
import 'src/services/background_recording_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: 'assets/env');

  // Initialize Hive
  await Hive.initFlutter();

  try {
    await Firebase.initializeApp();
  } catch (_) {}

  // Initialize recording history service
  await RecordingHistoryService.instance.initialize();

  // Initialize background recording service
  await BackgroundRecordingService.instance.initialize();

  runApp(const AppRoot());
}

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediNote',
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFDC143C), // Crimson
          secondary: Color(0xFFFFD700), // Gold
          surface: Color(0xFF2C2C2C), // Dark gray
          background: Color(0xFF1A1A1A), // Very dark
          onPrimary: Colors.black,
          onSecondary: Colors.black,
          onSurface: Colors.white,
          onBackground: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFF1A1A1A),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFDC143C),
          foregroundColor: Colors.black,
          elevation: 4,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          labelStyle: const TextStyle(color: Colors.black),
        ),
      ),
      home: const AppShell(),
    );
  }
}
