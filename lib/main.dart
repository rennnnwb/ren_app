import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ren_app/firebase_options.dart';
import 'package:ren_app/screen/splash_screen.dart';
import 'package:ren_app/services/notification_service.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

Future<void> main () async {
  WidgetsFlutterBinding.ensureInitialized ();
  await Firebase.initializeApp (options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage (firebaseMessagingBackgroundHandler);
  await NotificationService.instance.init ();
  runApp (const PetCareApp ());
}

class PetCareApp extends StatelessWidget {
  const PetCareApp ({super.key});

  @override
  Widget build (BuildContext context) {
    final ralewayFont = GoogleFonts.raleway ().fontFamily;

    return ShadApp (
      title: 'Kuenta',
      debugShowCheckedModeBanner: false,
      theme: ShadThemeData (
        brightness: Brightness.light,
        colorScheme: const ShadVioletColorScheme.light (),
        textTheme: ShadTextTheme.fromGoogleFont (GoogleFonts.raleway),
      ),
      materialThemeBuilder: (context, theme) {
        return theme.copyWith (
          textTheme: theme.textTheme.apply (fontFamily: ralewayFont),
        );
      },
      builder: (context, child) => ScaffoldMessenger (child: child!),
      home: const SplashScreen (),
    );
  }
}
