import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

// Read the profile and save the settings.
class UserRepository {
  // The signed-in student's document: users / {userId}
  DocumentReference<Map<String, dynamic>> myDocument() {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseFirestore.instance.collection('users').doc(userId);
  }

  // Gives the profile now, and again every time it changes.
  Stream<AppUser> watchMyProfile() {
    return myDocument().snapshots().map((snapshot) {
      return AppUser.fromFirestore(snapshot.data() ?? {});
    });
  }

  // Save one setting. Example: saveSetting('showStudySubject', false)
  // "merge: true" changes only this setting and keeps everything else.
  Future<void> saveSetting(String name, bool value) async {
    await myDocument().set({
      'settings': {name: value},
    }, SetOptions(merge: true));
  }
}
