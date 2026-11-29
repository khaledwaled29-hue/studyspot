import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

// Sign in and sign out.
// The screens never talk to Firebase directly. They call this class.
class AuthRepository {
  final auth = FirebaseAuth.instance;
  final database = FirebaseFirestore.instance;

  // FR 1: sign in with Google, and create the profile the first time.
  Future<void> signInWithGoogle() async {
    final google = GoogleAuthProvider();
    google.setCustomParameters({'prompt': 'select_account'});

    // Website: Google opens in a pop-up window.
    // Phone: Google opens in the phone's browser.
    UserCredential result;
    if (kIsWeb) {
      result = await auth.signInWithPopup(google);
    } else {
      result = await auth.signInWithProvider(google);
    }
    final user = result.user!;

    // Look for this student's document.
    final document = database.collection('users').doc(user.uid);
    final snapshot = await document.get();

    // First time: create it. Next times: keep the one we have.
    if (!snapshot.exists) {
      // Privacy: we only save the first name.
      var firstName = (user.displayName ?? '').split(' ').first;
      if (firstName.isEmpty) {
        firstName = 'Student';
      }

      await document.set({
        'firstName': firstName,
        'email': user.email,
        'checkInCount': 0,
        'studyHours': 0,
        'settings': {
          'chatMessages': true,
          'studyReminders': true,
          'shareCheckInStatus': true,
          'showStudySubject': true,
        },
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // Sign out. The profile stays saved in Firestore.
  Future<void> signOut() async {
    await auth.signOut();
  }
}
