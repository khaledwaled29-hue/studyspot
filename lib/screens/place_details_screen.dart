// PART 2 (Place Discovery) - Khaled: place information, crowding, reports
// PART 3 (Check-In): the "Check In Here" button and "Students here" list
import 'package:flutter/material.dart';

import '../models/crowding.dart';
import '../models/place.dart';
import '../repositories/check_in_repository.dart';
import '../repositories/place_repository.dart';
import 'students_here_screen.dart';

// Place details (Figure 5.8): type, address, opening hours, open/closed,
// Wi-Fi, crowding and students here (FR 4, FR 5, FR 7).
class PlaceDetailsScreen extends StatefulWidget {
  final Place place;
  final String distance; // example: "350 m"

  const PlaceDetailsScreen({super.key, required this.place, required this.distance});

  @override
  State<PlaceDetailsScreen> createState() => _PlaceDetailsScreenState();
}

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen> {
  final repository = PlaceRepository();
  final checkInRepository = CheckInRepository(); // PART 3
  bool isCheckingIn = false; // PART 3

  // Live data from Firestore: last crowding report + BestTime forecast
  late final placeLive = repository.watchPlaceLive(widget.place.id);

  // Students checked in here right now (Part 3)
  late final activeCheckIns = repository.watchActiveCheckIns(widget.place.id);

  // The address: from OpenStreetMap if it has one, otherwise found from the location.
  late final Future<String?> address = widget.place.address != null
      ? Future.value(widget.place.address)
      : repository.findAddress(widget.place);

  @override
  void initState() {
    super.initState();
    // Save the place in Firestore so check-ins (Part 3) and reports can point to it.
    repository.savePlace(widget.place);

    // When we know the address, ask BestTime for a forecast (only the first time).
    address.then((found) => repository.loadBestTime(widget.place, found));
  }

  // The student taps Quiet / Some people / Busy.
  Future<void> report(int level) async {
    await repository.reportCrowding(widget.place.id, level);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks! Other students will see this for the next hour.')),
      );
    }
  }

  // PART 3 - FR 8: "Check In Here" -> ask for the subject -> check in.
  Future<void> askToCheckIn() async {
    final subject = await showDialog<String>(
      context: context,
      builder: (context) => const _SubjectDialog(),
    );

    if (subject == null || subject.isEmpty) return;

    setState(() => isCheckingIn = true);
    try {
      await checkInRepository.checkIn(widget.place, subject);
      if (mounted) showMessage('Checked in to ${widget.place.name}!');
    } catch (error) {
      if (mounted) showMessage('Could not check in. Please try again.');
    }
    if (mounted) setState(() => isCheckingIn = false);
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Open or closed (FR 5): from the opening hours,
  // or from BestTime's forecast when the hours are not known.
  Widget openStatus(Map<String, dynamic> live) {
    final open = widget.place.isOpenNow();

    String text;
    Color color;
    if (open == true) {
      text = 'Open now';
      color = Colors.green;
    } else if (open == false) {
      text = 'Closed now';
      color = Colors.red;
    } else {
      final forecast = Crowding.bestTimeNow(live['bestTimeWeek']);
      if (forecast == 999) {
        text = 'Probably closed now (BestTime)';
        color = Colors.red;
      } else if (forecast != null) {
        text = 'Probably open now (BestTime)';
        color = Colors.green;
      } else {
        text = 'Opening hours not known';
        color = Colors.grey;
      }
    }

    return Text(text, style: TextStyle(fontSize: 18, color: color, fontWeight: FontWeight.bold));
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;

    return Scaffold(
      appBar: AppBar(title: Text(place.name)),
      body: StreamBuilder<Map<String, dynamic>>(
        stream: placeLive,
        builder: (context, liveSnapshot) {
          final live = liveSnapshot.data ?? {};

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Name and type
              Text(place.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Text('${place.type} - ${widget.distance} away', style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 16),

              // Open or closed
              openStatus(live),
              const SizedBox(height: 8),

              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Opening hours'),
                subtitle: Text(place.openingHours ?? 'Not known'),
              ),
              FutureBuilder<String?>(
                future: address,
                builder: (context, snapshot) {
                  String text;
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    text = 'Finding address...';
                  } else {
                    text = snapshot.data ?? 'Not known';
                  }
                  return ListTile(
                    leading: const Icon(Icons.place),
                    title: const Text('Address'),
                    subtitle: Text(text),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.wifi),
                title: const Text('Wi-Fi'),
                subtitle: Text(place.hasWifi ? 'Yes' : 'Not known'),
              ),

              // Crowding + students here (live)
              StreamBuilder<int>(
                stream: activeCheckIns,
                builder: (context, snapshot) {
                  final studentsHere = snapshot.data ?? 0;
                  final crowding = Crowding.forPlace(place.type, live, studentsHere);

                  return Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.circle, color: crowding.color),
                        title: Text('Crowding: ${crowding.label}'),
                        subtitle: Text(crowding.source),
                      ),
                      ListTile(
                        leading: const Icon(Icons.person),
                        title: const Text('Students here now'),
                        subtitle: Text('$studentsHere'),
                      ),
                    ],
                  );
                },
              ),

              // Students report how busy it is (crowdsourcing)
              const SizedBox(height: 8),
              const Text('Are you here? How busy is it now?', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => report(1), child: const Text('Quiet')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(onPressed: () => report(2), child: const Text('Some people')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(onPressed: () => report(3), child: const Text('Busy')),
                  ),
                ],
              ),

              // ---------- PART 3 (Check-In) ----------
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  icon: isCheckingIn
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.task_alt),
                  label: const Text('Check In Here', style: TextStyle(fontSize: 16)),
                  onPressed: isCheckingIn ? null : askToCheckIn,
                ),
              ),
              const SizedBox(height: 24),

              // Who is studying here now (FR 10)
              Text('Students here now', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              StudentsHereList(placeId: place.id),
              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.people),
                  label: const Text('Open full list'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => StudentsHereScreen(
                          placeId: place.id,
                          placeName: place.name,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// PART 3 - "What are you studying?" with ready-made chips + free text (Figure 5.9).
class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog();

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  static const subjects = [
    'Math',
    'Physics',
    'Programming',
    'Biology',
    'Chemistry',
    'English',
    'Engineering Drawing',
    'Statistics',
  ];

  final controller = TextEditingController();
  String chosen = '';

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('What are you studying?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: subjects
                .map(
                  (subject) => ChoiceChip(
                    label: Text(subject),
                    selected: chosen == subject,
                    onSelected: (_) => setState(() {
                      chosen = subject;
                      controller.clear();
                    }),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'Or write your subject...',
              isDense: true,
            ),
            onChanged: (_) => setState(() => chosen = ''),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final text = controller.text.trim();
            Navigator.pop(context, text.isNotEmpty ? text : chosen);
          },
          child: const Text('Check In'),
        ),
      ],
    );
  }
}
