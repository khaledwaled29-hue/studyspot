// PART 3 (Check-In)
// Check in, check out, end expired check-ins, list "Students Here".
// When checking in / out, also update:
//   users/{userId}:   currentPlaceId, currentPlaceName, currentSubject, checkInCount, studyHours
//   places/{placeId}: activeCheckInCount (+1 on check-in, -1 on check-out or expiry)
// Respect the student's settings:
//   shareCheckInStatus = false -> don't show them in "Students Here"
//   showStudySubject   = false -> hide their subject
//
// Note on queries: we only use single-field filters (placeId ==, userId ==).
// Firestore indexes these automatically, so the app works with zero index
// setup. "Still active?" and "shared?" are checked here in Dart, because a
// check-in collection per place stays small.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/check_in.dart';
import '../models/place.dart';

class CheckInRepository {
  final auth = FirebaseAuth.instance;
  final database = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get checkInsCollection =>
      database.collection('checkIns');

  String get myUserId => auth.currentUser!.uid;

  // My first name, saved inside each check-in so "Students Here" never has
  // to read another student's profile (the rules allow reading only my own).
  Future<String> _myFirstName() async {
    final snapshot = await database.collection('users').doc(myUserId).get();
    return (snapshot.data()?['firstName'] ?? 'Student') as String;
  }

  // My privacy settings at check-in time. Privacy is applied when the
  // check-in is WRITTEN: a hidden student stores no name and no subject.
  Future<(bool, bool)> _myPrivacy() async {
    final snapshot = await database.collection('users').doc(myUserId).get();
    final settings = snapshot.data()?['settings'];
    if (settings is Map) {
      final shareStatus = settings['shareCheckInStatus'] == true;
      final shareSubject = settings['showStudySubject'] == true;
      // A missing field means "allowed" (the app defaults everything to true).
      if (settings['shareCheckInStatus'] == null) return (true, true);
      if (settings['showStudySubject'] == null) return (shareStatus, true);
      return (shareStatus, shareSubject);
    }
    return (true, true);
  }

  // FR 10: all check-ins at one place. The caller keeps only the active,
  // shared ones for the list, and counts all active ones for crowding.
  Stream<List<CheckIn>> watchCheckInsAtPlace(String placeId) {
    return checkInsCollection
        .where('placeId', isEqualTo: placeId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CheckIn.fromFirestore(doc.id, doc.data()))
            .toList());
  }

  // Gives my active check-in, and again every time it changes.
  Stream<CheckIn?> watchMyCheckIn() {
    return checkInsCollection
        .where('userId', isEqualTo: myUserId)
        .snapshots()
        .map((snapshot) {
      final now = DateTime.now();
      final active = snapshot.docs
          .map((doc) => CheckIn.fromFirestore(doc.id, doc.data()))
          .where((checkIn) => !checkIn.isExpired(now))
          .toList()
        ..sort((a, b) => (b.expiresAt ?? now).compareTo(a.expiresAt ?? now));
      return active.isEmpty ? null : active.first;
    });
  }

  // FR 8 + FR 9: check in to a place. If an old check-in is still running,
  // it is closed first, so the student is in one place at a time.
  Future<void> checkIn(Place place, String subject) async {
    final existing = await _myActiveCheckIn();
    if (existing != null) {
      if ((existing.data()?['placeId'] ?? '') == place.id) {
        return; // already checked in here
      }
      await _finish(existing, countStudyHours: true);
    }

    // Privacy first: decide what other students may see.
    final (shareStatus, shareSubject) = await _myPrivacy();
    final firstName = shareStatus ? await _myFirstName() : '';
    final savedSubject = shareStatus && shareSubject ? subject : '';

    final startedAt = DateTime.now();
    final expiresAt =
        startedAt.add(const Duration(minutes: CheckIn.sessionMinutes));

    // 1. Save the check-in. Firestore rules check that userId is mine.
    await checkInsCollection.add({
      'userId': myUserId,
      'firstName': firstName,
      'placeId': place.id,
      'placeName': place.name,
      'subject': savedSubject,
      'shared': shareStatus, // false -> hidden from "Students Here"
      'startedAt': startedAt,
      'expiresAt': expiresAt,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. My profile: where I am, what I study, one more check-in.
    await database.collection('users').doc(myUserId).set({
      'currentPlaceId': place.id,
      'currentPlaceName': place.name,
      'currentSubject': subject,
      'checkInCount': FieldValue.increment(1),
    }, SetOptions(merge: true));

    // 3. The place: create it if this is its first check-in, then +1.
    await _ensurePlace(place);
    await database.collection('places').doc(place.id).set({
      'activeCheckInCount': FieldValue.increment(1),
    }, SetOptions(merge: true));
  }

  // FR 13: check out by hand.
  Future<void> checkOut() async {
    final existing = await _myActiveCheckIn();
    if (existing == null) return;
    await _finish(existing, countStudyHours: true);
  }

  // FR 12: my check-ins that expired while the app was closed. Called when
  // the Check-In tab opens. Only I may delete my own check-in (rules),
  // and the queries above already hide expired ones from everyone.
  Future<void> endMyExpiredCheckIns() async {
    final query =
        await checkInsCollection.where('userId', isEqualTo: myUserId).get();

    final now = DateTime.now();
    for (final doc in query.docs) {
      final expiresAt = doc.data()['expiresAt'];
      if (expiresAt is Timestamp && expiresAt.toDate().isBefore(now)) {
        await _finish(doc, countStudyHours: true);
      }
    }
  }

  // Makes sure the place document exists (Part 2 also saves it when the
  // details screen opens; this is a safety net).
  Future<void> _ensurePlace(Place place) async {
    final document = database.collection('places').doc(place.id);
    final snapshot = await document.get();
    if (!snapshot.exists) {
      await document.set({
        'name': place.name,
        'lat': place.lat,
        'lng': place.lng,
        'type': place.type,
        'activeCheckInCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // One active check-in at most (FR 9), or null if none.
  Future<DocumentSnapshot<Map<String, dynamic>>?> _myActiveCheckIn() async {
    final query =
        await checkInsCollection.where('userId', isEqualTo: myUserId).get();

    final now = DateTime.now();
    DocumentSnapshot<Map<String, dynamic>>? active;
    for (final doc in query.docs) {
      final expiresAt = doc.data()['expiresAt'];
      final isAlive = expiresAt is Timestamp && expiresAt.toDate().isAfter(now);
      if (isAlive && active == null) {
        active = doc;
      }
    }
    return active;
  }

  // Shared ending for check-out, place switch and expiry:
  // delete the check-in, clean my profile, and update the place count.
  // Study hours stop at expiresAt, so a full session counts 2 hours at most.
  Future<void> _finish(
    DocumentSnapshot<Map<String, dynamic>> snapshot, {
    required bool countStudyHours,
  }) async {
    final data = snapshot.data() ?? {};
    final placeId = data['placeId'] as String? ?? '';
    final startedAt = data['startedAt'];
    final expiresAt = data['expiresAt'];

    // 1. Delete the check-in.
    await checkInsCollection.doc(snapshot.id).delete();

    // 2. My profile: no current place any more.
    final update = <String, dynamic>{
      'currentPlaceId': null,
      'currentPlaceName': null,
      'currentSubject': null,
    };
    if (countStudyHours && startedAt is Timestamp && expiresAt is Timestamp) {
      final end = expiresAt.toDate().isBefore(DateTime.now())
          ? expiresAt.toDate()
          : DateTime.now();
      final minutes = end
          .difference(startedAt.toDate())
          .inMinutes
          .clamp(0, CheckIn.sessionMinutes);
      update['studyHours'] = FieldValue.increment((minutes / 60).toDouble());
    }
    await database
        .collection('users')
        .doc(myUserId)
        .set(update, SetOptions(merge: true));

    // 3. The place: one student left. Never go below zero.
    if (placeId.isNotEmpty) {
      final placeDocument = database.collection('places').doc(placeId);
      await database.runTransaction((transaction) async {
        final placeSnapshot = await transaction.get(placeDocument);
        final count = (placeSnapshot.data()?['activeCheckInCount'] ?? 0) as num;
        final newCount = count - 1;
        transaction.set(
          placeDocument,
          {'activeCheckInCount': newCount > 0 ? newCount : 0},
          SetOptions(merge: true),
        );
      });
    }
  }
}
