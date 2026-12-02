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

  // Save the default search distance (in km) for the map.
  Future<void> saveRadius(int km) async {
    await myDocument().set({
      'settings': {'radiusKm': km},
    }, SetOptions(merge: true));
  }

  // Read the default search distance once (the map uses it when it opens).
  Future<int> loadRadius() async {
    final snapshot = await myDocument().get();
    final settings = snapshot.data()?['settings'] ?? {};
    return settings['radiusKm'] ?? 2;
  }
}
