import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'firebase_options.dart'; // Run 'flutterfire configure' to generate this file
import 'services/theme_notifier.dart';
import 'services/notification_service.dart';
import 'services/messaging_service.dart';
import 'home/landing_page.dart';
import 'home/user_home.dart';
import 'package:health/health.dart';
import 'webview_setup.dart' if (dart.library.html) 'webview_setup_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerWebViewPlatform();
  Health().configure();
  await NotificationService.initialize();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await ThemeNotifier.loadFromLocal();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.themeMode,
      builder: (context, themeMode, child) {
        return MaterialApp(
          navigatorKey: NotificationService.navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Futura',
            hoverColor: Colors.black.withOpacity(0.1),
            splashColor: Colors.black.withOpacity(0.1),
            highlightColor: Colors.black.withOpacity(0.05),
            primaryColor: Colors.white,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
              toolbarHeight: 56,
            ),
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Colors.white,
            ),
            colorScheme: const ColorScheme.light(
              primary: Colors.white,
              secondary: Colors.black,
              surface: Colors.white,
              onPrimary: Colors.black,
              onSecondary: Colors.white,
              onSurface: Colors.black,
            ),
            progressIndicatorTheme: ProgressIndicatorThemeData(
              color: Colors.teal[900],
            ),
            inputDecorationTheme: const InputDecorationTheme(
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.black, width: 2),
              ),
              labelStyle: TextStyle(color: Colors.black),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                foregroundColor: Colors.teal[900],
              ),
            ),
            textSelectionTheme: const TextSelectionThemeData(
              cursorColor: Colors.black,
              selectionColor: Colors.grey,
              selectionHandleColor: Colors.black,
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                foregroundColor: Colors.teal[900],
                backgroundColor: Colors.teal[100],
                side: const BorderSide(color: Colors.black),
              ),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
              ),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                backgroundColor: Colors.teal[900],
                foregroundColor: Colors.white,
              ),
            ),
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
            ),
            tooltipTheme: const TooltipThemeData(
              textStyle: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w500,
                fontFamily: 'Futura',
              ),
            ),
          ),
          darkTheme: ThemeData(
            fontFamily: 'Futura',
            hoverColor: Colors.white.withOpacity(0.2),
            splashColor: Colors.white.withOpacity(0.2),
            highlightColor: Colors.white.withOpacity(0.1),
            primaryColor: Colors.black,
            scaffoldBackgroundColor: Colors.black,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              elevation: 0,
              toolbarHeight: 56,
            ),
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Colors.black,
            ),
            colorScheme: const ColorScheme.dark(
              primary: Colors.black,
              secondary: Colors.grey,
              surface: Color.fromRGBO(33, 33, 33, 1),
              onPrimary: Colors.white,
              onSecondary: Colors.black,
              onSurface: Colors.white,
            ),
            inputDecorationTheme: const InputDecorationTheme(
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.white, width: 2),
              ),
              labelStyle: TextStyle(color: Colors.white),
            ),
            textSelectionTheme: const TextSelectionThemeData(
              cursorColor: Colors.white,
              selectionColor: Colors.grey,
              selectionHandleColor: Colors.white,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                foregroundColor: Colors.teal[100],
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                foregroundColor: Colors.teal[100],
                backgroundColor: Colors.teal[900],
                // side: BorderSide(
                //   color: Colors.teal[100]
                //   ),
              ),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
              ),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                textStyle: const TextStyle(
                  fontFamily: 'Futura',
                  fontWeight: FontWeight.bold,
                ),
                backgroundColor: Colors.teal[100],
                foregroundColor: Colors.black,
              ),
            ),
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
            progressIndicatorTheme: ProgressIndicatorThemeData(
              color: Colors.teal[100],
            ),
            tooltipTheme: const TooltipThemeData(
              textStyle: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w500,
                fontFamily: 'Futura',
              ),
            ),
          ),
          themeMode: themeMode,
          builder:
              kIsWeb
                  ? (context, child) => Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: child ?? const SizedBox.shrink(),
                    ),
                  )
                  : null,
          localizationsDelegates: const [
            FlutterQuillLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en')],
          home: const _AuthGate(),
        );
      },
    );
  }
}

/// Holds the Firebase auth stream subscription in its own State so that
/// theme-driven rebuilds of MyApp never recreate the stream and never
/// flash the loading screen.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late final Stream<User?> _authStream =
      FirebaseAuth.instance.authStateChanges();
  StreamSubscription<User?>? _themeSub;

  @override
  void initState() {
    super.initState();
    // Load the saved theme whenever a user signs in
    _themeSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        ThemeNotifier.loadSavedTheme();
        MessagingService.startListening(user.uid);
      } else {
        MessagingService.stopListening();
      }
    });
  }

  @override
  void dispose() {
    _themeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.black,
            body: Center(child: CircularProgressIndicator(color: Colors.white)),
          );
        }
        if (snapshot.hasData) {
          return const UserHome();
        }
        return const LandingPage();
      },
    );
  }
}
