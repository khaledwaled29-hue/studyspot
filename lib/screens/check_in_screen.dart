// PART 3 (Check-In)
// "What are you studying?" + the active check-in with time left and a "Check Out" button.
// Figure 5.9 in the report.

import 'dart:async';

import 'package:flutter/material.dart';

import '../models/check_in.dart';
import '../repositories/check_in_repository.dart';
import '../repositories/user_repository.dart';
import 'students_here_screen.dart';

// The Check-In tab.
// No active check-in  -> "You are not checked in" + hint to open a place.
// Active check-in     -> place, subject, time left (live) + "Check Out".
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  final repository = CheckInRepository();

  // Ticks every minute so "time left" counts down while the screen is open.
  Timer? ticker;
  DateTime now = DateTime.now();

  // True while an expired check-in is being ended (so we only do it once).
  bool isEnding = false;

  @override
  void initState() {
    super.initState();
    // End any check-in that expired while the app was closed (FR 12).
    repository.endMyExpiredCheckIns();
    ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // FR 13: check out, with a confirmation box first.
  Future<void> askToCheckOut(CheckIn checkIn) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Check out?'),
          content: Text(
            'You will be checked out of ${checkIn.placeName}. '
            'Your study time is saved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child:
                  const Text('Check out', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (answer == true) {
      try {
        await repository.checkOut();
        showMessage('You are checked out. See you next session!');
      } catch (error) {
        showMessage('Could not check out. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Check-In')),
      body: StreamBuilder<CheckIn?>(
        stream: repository.watchMyCheckIn(),
        builder: (context, snapshot) {
          // Still loading.
          // (Not "!snapshot.hasData": "no check-in" arrives as null,
          // which would look like "still loading" forever.)
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final checkIn = snapshot.data;

          // Nothing active -> a friendly empty state.
          if (checkIn == null) {
            return const _NoCheckInView();
          }

          // The 2 hours ended while this screen was open: end it now (FR 12).
          // When it is deleted, the stream sends null and "Not checked in" shows.
          if (checkIn.isExpired(now)) {
            if (!isEnding) {
              isEnding = true;
              repository.endMyExpiredCheckIns().whenComplete(() => isEnding = false);
            }
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.blue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              checkIn.placeName,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Studying: ${checkIn.subject}'),
                      const SizedBox(height: 16),
                      _TimeLeftLabel(
                        minutesLeft: checkIn.minutesLeft(now),
                        total: CheckIn.sessionMinutes,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  icon: const Icon(Icons.logout),
                  label:
                      const Text('Check Out', style: TextStyle(fontSize: 16)),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red,
                  ),
                  onPressed: () => askToCheckOut(checkIn),
                ),
              ),
              const SizedBox(height: 24),

              // Who else is here? (FR 10)
              Text(
                'Students here',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              StudentsHereList(placeId: checkIn.placeId),
            ],
          );
        },
      ),
    );
  }
}

// "You are not checked in" with the app's idea explained in two lines.
class _NoCheckInView extends StatelessWidget {
  const _NoCheckInView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.task_alt, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Not checked in',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Open a place on the Map and press "Check In Here" '
              'to share what you are studying for 2 hours.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            // A small reminder of my privacy choice (read-only).
            _PrivacyHint(),
          ],
        ),
      ),
    );
  }
}

// Shows my "Share check-in status" setting so I know if I am hidden.
class _PrivacyHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: UserRepository().watchMyProfile(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final user = snapshot.data!;
        if (user.shareCheckInStatus) return const SizedBox.shrink();
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.visibility_off, size: 18, color: Colors.orange),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Sharing is off in Settings: other students will not see you.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// "1 h 45 m left" + a progress bar that empties as time passes.
class _TimeLeftLabel extends StatelessWidget {
  final int minutesLeft;
  final int total;

  const _TimeLeftLabel({required this.minutesLeft, required this.total});

  @override
  Widget build(BuildContext context) {
    final hours = minutesLeft ~/ 60;
    final minutes = minutesLeft % 60;
    final text = hours > 0 ? '$hours h $minutes m left' : '$minutes m left';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : minutesLeft / total,
            minHeight: 8,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'The check-in ends automatically after 2 hours.',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }
}
