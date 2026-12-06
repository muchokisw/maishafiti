import 'package:flutter/material.dart';
import 'package:another_flushbar/flushbar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart' as google_pkg;
import 'package:flutter/foundation.dart' show kIsWeb;
import '../services/theme_notifier.dart';
import '../services/local_db.dart';
import 'user_home.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  bool _isLoading = false;

  Future<void> _showTopFlushbar(String message) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Flushbar<void>(
      messageText: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: isLight ? Colors.white : Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ),
      flushbarPosition: FlushbarPosition.TOP,
      duration: const Duration(seconds: 3),
      backgroundColor: isLight ? Colors.teal[900]! : Colors.teal[100]!,
      margin: const EdgeInsets.all(16),
      borderRadius: BorderRadius.circular(12),
    ).show(context);
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      // Use the Web Client ID for both platforms
      const String webClientId =
          "744034422987-sl3lmmelli706kktq3mfkuddsucv66li.apps.googleusercontent.com";

      if (kIsWeb) {
        await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
      }

      final google_pkg.GoogleSignIn googleSignIn = google_pkg.GoogleSignIn(
        clientId: kIsWeb ? webClientId : null,
        serverClientId: kIsWeb ? null : webClientId,
        scopes: ['email'],
      );

      // Force sign out first to allow account selection if previously failed
      await googleSignIn.signOut();
      final google_pkg.GoogleSignInAccount? googleUser =
          await googleSignIn.signIn();

      if (googleUser != null) {
        final google_pkg.GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;

        final OAuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        final UserCredential userCredential = await FirebaseAuth.instance
            .signInWithCredential(credential);

        if (userCredential.user != null) {
          UserHome.justSignedIn = true;
          await _initializeUserData(userCredential.user!);
        }
      }
    } catch (e) {
      if (mounted) {
        await _showTopFlushbar('Error signing in: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _initializeUserData(User user) async {
    await LocalDB.instance.syncUser(user);
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    return Title(
      title: 'MaishaFiti',
      color: Colors.teal,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeNotifier.themeMode,
              builder:
                  (context, mode, _) => IconButton(
                    icon: Icon(
                      mode == ThemeMode.light
                          ? Icons.brightness_4
                          : Icons.brightness_6,
                      color: themeColor,
                    ),
                    onPressed: () => ThemeNotifier.toggleTheme(),
                  ),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const Spacer(),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _BrandLogo(themeColor: themeColor!),
                      const SizedBox(height: 24),
                      Text(
                        'Track your activity and achieve your goals for a healthier, more active life.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, color: themeColor),
                      ),
                      const SizedBox(height: 32),
                      _isLoading
                          ? const CircularProgressIndicator()
                          : SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: FilledButton(
                              onPressed: _signInWithGoogle,
                              child: const Text(
                                'Continue with Google',
                                style: TextStyle(fontSize: 18),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
        bottomNavigationBar: const _BottomBranding(),
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  final Color themeColor;

  const _BrandLogo({required this.themeColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // ShaderMask(
        //   blendMode: BlendMode.srcIn,
        //   shaderCallback: (Rect bounds) {
        //     return LinearGradient(
        //       colors: [themeColor, themeColor],
        //       stops: const [0.6, 0.9],
        //     ).createShader(bounds);
        //   },
        //   child: const Icon(
        //     Symbols.heart_plus,
        //     size: 100,
        //   ),
        // ),
        // const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MaishaFiti',
              style: TextStyle(
                fontSize: 50,
                fontWeight: FontWeight.bold,
                height: 1.0,
                color: themeColor,
              ),
            ),
            // Text(
            //   'Fiti',
            //   style: TextStyle(
            //     fontSize: 50,
            //     fontWeight: FontWeight.bold,
            //     height: 1.0,
            //     color: themeColor,
            //   ),
            // ),
          ],
        ),
      ],
    );
  }
}

class _BottomBranding extends StatelessWidget {
  const _BottomBranding();

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return SizedBox(
      height: 88,
      child: BottomAppBar(
        elevation: 0,
        color: Colors.transparent,
        child: Center(
          child: Text.rich(
            TextSpan(
              text: 'Supported by ',
              style: TextStyle(
                color: isLight ? Colors.teal[900] : Colors.teal[100],
              ),
              children: const [
                TextSpan(
                  text: 'Jubilee Insurance',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
