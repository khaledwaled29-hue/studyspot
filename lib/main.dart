import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

// The app starts here.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Connect the app to our Firebase project.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const StudySpotApp());
}

class StudySpotApp extends StatelessWidget {
  const StudySpotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StudySpot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.blue),

      // On the website, show the app inside a phone shape.
      builder: (context, app) {
        if (kIsWeb) {
          return PhoneFrame(app: app!);
        }
        return app!;
      },

      home: const StartScreen(),
    );
  }
}

// Decides the first screen:
// not signed in -> Login screen
// signed in     -> Home screen
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // Firebase tells us every time the user signs in or signs out.
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Still checking
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final user = snapshot.data;

        if (user == null) {
          return const LoginScreen();
        }
        return const HomeScreen();
      },
    );
  }
}

// Web only: draws a black phone around the app.
// On a small screen (a real phone browser) the app is shown full screen.
class PhoneFrame extends StatelessWidget {
  final Widget app;

  const PhoneFrame({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    if (screenWidth < 600) {
      return app;
    }

    return Container(
      color: Colors.grey.shade300,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: FittedBox(
        child: Container(
          width: 390,
          height: 844,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(40),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: app,
          ),
        ),
      ),
    );
  }
}
