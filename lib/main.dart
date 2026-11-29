import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'utils/windows_camera_delegate.dart';

/// Mencegah bug assertion `HardwareKeyboard` di Flutter Windows Desktop
/// (saat Alt-Tab atau melepas tombol Shift sebelum huruf/simbol) yang membuat
/// antrean `_keyEventsSinceLastMessage` macet sehingga tombol Backspace/panah
/// tidak berfungsi dan memunculkan `Unable to parse JSON message: The document is empty.`
Future<void> _installWindowsKeyboardGuard() async {
  final hw = HardwareKeyboard.instance;
  await hw.syncKeyboardState();

  final Map<int, int> pressed = <int, int>{
    for (final pk in hw.physicalKeysPressed)
      if (hw.lookUpLayout(pk) != null) pk.usbHidUsage: hw.lookUpLayout(pk)!.keyId,
  };

  // ignore: deprecated_member_use
  final keyEventManager = ServicesBinding.instance.keyEventManager;

  void bindHandlers() {
    ui.PlatformDispatcher.instance.onKeyData = (ui.KeyData data) {
      if (data.physical == 0 && data.logical == 0) {
        // ignore: deprecated_member_use
        return keyEventManager.handleKeyData(data);
      }

      final int phys =
          (PhysicalKeyboardKey.findKeyByCode(data.physical) ?? PhysicalKeyboardKey(data.physical))
              .usbHidUsage;
      final int log =
          (LogicalKeyboardKey.findKeyByKeyId(data.logical) ?? LogicalKeyboardKey(data.logical))
              .keyId;

      ui.KeyData normalized = data;

      switch (data.type) {
        case ui.KeyEventType.down:
          if (pressed.containsKey(phys)) {
            final int prevLog = pressed[phys]!;
            if (prevLog == log) {
              normalized = ui.KeyData(
                timeStamp: data.timeStamp,
                type: ui.KeyEventType.repeat,
                physical: phys,
                logical: log,
                character: data.character,
                synthesized: data.synthesized,
                deviceType: data.deviceType,
              );
            } else {
              // Lepaskan tombol lama secara sintetis sebelum menekan tombol baru
              // ignore: deprecated_member_use
              keyEventManager.handleKeyData(
                ui.KeyData(
                  timeStamp: data.timeStamp,
                  type: ui.KeyEventType.up,
                  physical: phys,
                  logical: prevLog,
                  character: null,
                  synthesized: true,
                  deviceType: data.deviceType,
                ),
              );
              pressed[phys] = log;
            }
          } else {
            pressed[phys] = log;
          }
        case ui.KeyEventType.repeat:
          if (!pressed.containsKey(phys)) {
            pressed[phys] = log;
            normalized = ui.KeyData(
              timeStamp: data.timeStamp,
              type: ui.KeyEventType.down,
              physical: phys,
              logical: log,
              character: data.character,
              synthesized: data.synthesized,
              deviceType: data.deviceType,
            );
          } else if (pressed[phys] != log) {
            normalized = ui.KeyData(
              timeStamp: data.timeStamp,
              type: ui.KeyEventType.repeat,
              physical: phys,
              logical: pressed[phys]!,
              character: data.character,
              synthesized: data.synthesized,
              deviceType: data.deviceType,
            );
          }
        case ui.KeyEventType.up:
          if (!pressed.containsKey(phys)) {
            // Abaikan KeyUp yatim (mis. tombol ditekan di luar aplikasi saat Alt-Tab)
            return false;
          }
          final int recordedLog = pressed.remove(phys)!;
          if (recordedLog != log) {
            // Gunakan logicalKey saat KeyDown (mis. Shift dilepas lebih dulu dari tombol huruf/simbol)
            normalized = ui.KeyData(
              timeStamp: data.timeStamp,
              type: ui.KeyEventType.up,
              physical: phys,
              logical: recordedLog,
              character: null,
              synthesized: data.synthesized,
              deviceType: data.deviceType,
            );
          }
      }

      // ignore: deprecated_member_use
      return keyEventManager.handleKeyData(normalized);
    };

    SystemChannels.keyEvent.setMessageHandler((dynamic message) async {
      try {
        // ignore: deprecated_member_use
        return await keyEventManager.handleRawKeyMessage(message);
      } catch (_) {
        // Pastikan antrean _keyEventsSinceLastMessage dibersihkan dan selalu
        // membalas JSON valid ke C++ engine agar Backspace tidak macet.
        // ignore: deprecated_member_use, invalid_use_of_visible_for_testing_member
        keyEventManager.clearState();
        pressed.clear();
        for (final pk in hw.physicalKeysPressed) {
          if (hw.lookUpLayout(pk) != null) {
            pressed[pk.usbHidUsage] = hw.lookUpLayout(pk)!.keyId;
          }
        }
        return <String, dynamic>{'handled': false}; 
      }
    });
  }

  bindHandlers();
  WidgetsBinding.instance.addPostFrameCallback((_) => bindHandlers());
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerWindowsCameraDelegate();
  await _installWindowsKeyboardGuard();

  // Tangani bug assertion internal Flutter Windows Desktop saat Alt-Tab / pergantian jendela
  ui.PlatformDispatcher.instance.onError = (error, stack) {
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
