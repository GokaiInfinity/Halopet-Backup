import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'database/database_helper.dart';
import 'providers/admin_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/consultation_provider.dart';
import 'providers/doctor_provider.dart';
import 'providers/pet_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Tangani bug assertion internal Flutter Windows Desktop saat Alt-Tab / pergantian jendela
  PlatformDispatcher.instance.onError = (error, stack) {
    final msg = error.toString();
    if (msg.contains('hardware_keyboard.dart') ||
        msg.contains('_pressedKeys.containsKey') ||
        msg.contains('KeyUpEvent is dispatched') ||
        msg.contains('KeyDownEvent is dispatched')) {
      return true; // Tangani assertion error agar aplikasi Flutter Windows tidak crash
    }
    return false;
  };

  FlutterError.onError = (details) {
    final msg = details.exception.toString();
    if (msg.contains('hardware_keyboard.dart') ||
        msg.contains('_pressedKeys.containsKey') ||
        msg.contains('KeyUpEvent is dispatched') ||
        msg.contains('KeyDownEvent is dispatched')) {
      return;
    }
    FlutterError.presentError(details);
  };

  await dotenv.load(fileName: ".env");

  try {
    await Supabase.initialize(
      url: dotenv.env['SUPABASE_URL']!,
      anonKey: dotenv.env['SUPABASE_KEY']!,
    );
  } catch (e) {
    debugPrint('Supabase initialize error: $e');
  }

  await DatabaseHelper.instance.database;
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => PetProvider()),
        ChangeNotifierProvider(create: (_) => DoctorProvider()),
        ChangeNotifierProvider(create: (_) => ConsultationProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
      ],
      child: const HaloPetApp(),
    ),
  );
}
