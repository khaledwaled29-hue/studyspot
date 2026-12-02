// PART 3 (Check-In)
// A check-in: userId, placeId, placeName, subject, startedAt, expiresAt (2 hours).
// Saved in Firestore at: checkIns / {checkInId}

import 'package:cloud_firestore/cloud_firestore.dart';

class CheckIn {
  final String id;
  final String userId;
  final String firstName; // privacy: only the first name is saved here (FR 10)
  final String placeId;
  final String placeName;
  final String subject;
  final bool shared; // false -> the student hides from "Students Here"
  final DateTime? startedAt;
  final DateTime? expiresAt; // startedAt + 2 hours

  CheckIn({
    required this.id,
    required this.userId,
    required this.firstName,
    required this.placeId,
    required this.placeName,
    required this.subject,
    required this.shared,
    required this.startedAt,
    required this.expiresAt,
  });

  // A check-in is shared (shown to others) only if the student allows it.
  bool get isShared => shared && firstName.isNotEmpty;

  // A check-in session lasts two hours (FR 12).
  static const int sessionMinutes = 120;

  // A check-in is over when expiresAt has passed.
  bool isExpired(DateTime now) {
    if (expiresAt == null) return false;
    return now.isAfter(expiresAt!);
  }

  // Minutes left before the check-in expires (0 if already expired).
  int minutesLeft(DateTime now) {
    if (expiresAt == null) return 0;
    final left = expiresAt!.difference(now).inMinutes;
    return left < 0 ? 0 : left;
  }

  // Turns the Firestore document into a CheckIn.
  factory CheckIn.fromFirestore(String id, Map<String, dynamic> data) {
    DateTime? readTime(dynamic value) {
      if (value == null) return null;
      if (value is Timestamp) return value.toDate();
      return null;
    }

    return CheckIn(
      id: id,
      userId: data['userId'] ?? '',
      firstName: data['firstName'] ?? 'Student',
      placeId: data['placeId'] ?? '',
      placeName: data['placeName'] ?? '',
      subject: data['subject'] ?? '',
      shared: data['shared'] ?? true,
      startedAt: readTime(data['startedAt']),
      expiresAt: readTime(data['expiresAt']),
    );
  }
}
