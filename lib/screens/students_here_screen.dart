// PART 3 (Check-In)
// List of students checked in at a place: first name + subject + chat button.
// Figure 5.8 in the report.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/check_in.dart';
import '../repositories/check_in_repository.dart';
import 'chat_screen.dart';

// The full "Students Here" page, opened from the place details screen.
class StudentsHereScreen extends StatelessWidget {
  final String placeId;
  final String placeName;

  const StudentsHereScreen({
    super.key,
    required this.placeId,
    required this.placeName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Students at $placeName')),
      body: StudentsHereList(placeId: placeId),
    );
  }
}

// The list itself. Used both on this page and inside the Check-In tab.
//
// Privacy (FR 10): each check-in carries only a first name and a subject,
// never an email. A student with shareCheckInStatus = false is written with
// shared = false and an empty name, so they simply never appear here.
// A student with showStudySubject = false appears with the subject hidden.
class StudentsHereList extends StatefulWidget {
  final String placeId;

  const StudentsHereList({super.key, required this.placeId});

  @override
  State<StudentsHereList> createState() => _StudentsHereListState();
}

class _StudentsHereListState extends State<StudentsHereList> {
  final checkInRepository = CheckInRepository();

  // Keeps only the students who are checked in RIGHT NOW and who share
  // their status. A hidden student (shared = false) is filtered out here.
  List<CheckIn> _activeShared(List<CheckIn> all) {
    final now = DateTime.now();
    return all.where((checkIn) {
      if (checkIn.isExpired(now)) return false;
      if (!checkIn.isShared) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CheckIn>>(
      stream: checkInRepository.watchCheckInsAtPlace(widget.placeId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final active = _activeShared(snapshot.data ?? []);

        if (active.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.people_outline, size: 56, color: Colors.grey),
                const SizedBox(height: 12),
                Text(
                  'Nobody is checked in yet.\nBe the first!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: active.length,
          itemBuilder: (context, index) {
            final checkIn = active[index];
            return _StudentRow(checkIn: checkIn, placeId: widget.placeId);
          },
        );
      },
    );
  }
}

// One student in the list: avatar, first name, subject, chat button (FR 11).
class _StudentRow extends StatelessWidget {
  final CheckIn checkIn;
  final String? placeId; // where we met, so a new chat can learn the name

  const _StudentRow({required this.checkIn, this.placeId});

  @override
  Widget build(BuildContext context) {
    final subject =
        checkIn.subject.isEmpty ? 'Subject hidden' : checkIn.subject;

    // Is this row me? Then show "(you)" and no chat button.
    final isMe = checkIn.userId == FirebaseAuth.instance.currentUser?.uid;

    return ListTile(
      leading: CircleAvatar(
        child: Text(checkIn.firstName.isEmpty
            ? '?'
            : checkIn.firstName[0].toUpperCase()),
      ),
      title: Text(isMe ? '${checkIn.firstName} (you)' : checkIn.firstName),
      subtitle: Text(subject),
      trailing: isMe
          ? null
          : IconButton(
              icon: const Icon(Icons.chat_bubble_outline),
              tooltip: 'Say hi',
              onPressed: () => _openChat(context),
            ),
    );
  }

  // FR 11: write to a student who is at the same place.
  void _openChat(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          otherUserId: checkIn.userId,
          placeId: placeId,
        ),
      ),
    );
  }
}

// Unused now, but kept as documentation of the privacy flow:
// the settings live in users/{userId}/settings and are read by
// UserRepository.saveSetting (see settings_screen.dart).
