// The student's profile.
// It is saved in Firestore at: users / {userId}
class AppUser {
  final String firstName;
  final String email;
  final int checkInCount;
  final double studyHours; // check-ins add parts of an hour: 1.5 = one and a half hours

  // Settings (saved in Firestore)
  final bool chatMessages;
  final bool studyReminders;
  final bool shareCheckInStatus;
  final bool showStudySubject;
  final int radiusKm; // default search distance on the map (1-10 km)

  AppUser({
    required this.firstName,
    required this.email,
    required this.checkInCount,
    required this.studyHours,
    required this.chatMessages,
    required this.studyReminders,
    required this.shareCheckInStatus,
    required this.showStudySubject,
    required this.radiusKm,
  });

  // Turns the Firestore document into an AppUser.
  // "?? value" means: if the field is missing, use this value instead.
  factory AppUser.fromFirestore(Map<String, dynamic> data) {
    final settings = data['settings'] ?? {};

    return AppUser(
      firstName: data['firstName'] ?? 'Student',
      email: data['email'] ?? '',
      checkInCount: data['checkInCount'] ?? 0,
      studyHours: (data['studyHours'] ?? 0).toDouble(),
      chatMessages: settings['chatMessages'] ?? true,
      studyReminders: settings['studyReminders'] ?? true,
      shareCheckInStatus: settings['shareCheckInStatus'] ?? true,
      showStudySubject: settings['showStudySubject'] ?? true,
      radiusKm: settings['radiusKm'] ?? 2,
    );
  }
}
