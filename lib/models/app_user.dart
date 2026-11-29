// The student's profile.
// It is saved in Firestore at: users / {userId}
class AppUser {
  final String firstName;
  final String email;
  final int checkInCount;
  final int studyHours;

  // Settings (saved in Firestore)
  final bool chatMessages;
  final bool studyReminders;
  final bool shareCheckInStatus;
  final bool showStudySubject;

  AppUser({
    required this.firstName,
    required this.email,
    required this.checkInCount,
    required this.studyHours,
    required this.chatMessages,
    required this.studyReminders,
    required this.shareCheckInStatus,
    required this.showStudySubject,
  });

  // Turns the Firestore document into an AppUser.
  // "?? value" means: if the field is missing, use this value instead.
  factory AppUser.fromFirestore(Map<String, dynamic> data) {
    final settings = data['settings'] ?? {};

    return AppUser(
      firstName: data['firstName'] ?? 'Student',
      email: data['email'] ?? '',
      checkInCount: data['checkInCount'] ?? 0,
      studyHours: data['studyHours'] ?? 0,
      chatMessages: settings['chatMessages'] ?? true,
      studyReminders: settings['studyReminders'] ?? true,
      shareCheckInStatus: settings['shareCheckInStatus'] ?? true,
      showStudySubject: settings['showStudySubject'] ?? true,
    );
  }
}
