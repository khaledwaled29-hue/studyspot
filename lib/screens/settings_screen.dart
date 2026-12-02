import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../repositories/user_repository.dart';

// Settings screen (Figure 5.11)
//
// Saved in Firestore: Chat messages, Study reminders,
//                     Share check-in status, Show study subject, Default radius.
// For looks only (not saved yet, it comes with crowding in Part 2):
//                     Crowding alerts.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final repository = UserRepository();
  late final profile = repository.watchMyProfile();

  // Look-only setting
  bool crowdingAlerts = false;

  // While the student drags the radius slider, we show this number.
  // When they let go, we save it in Firestore.
  int? draggingRadius;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: StreamBuilder<AppUser>(
        stream: profile,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = snapshot.data!;

          return ListView(
            children: [
              sectionTitle('Notifications'),
              SwitchListTile(
                title: const Text('Chat messages'),
                value: user.chatMessages,
                onChanged: (value) => repository.saveSetting('chatMessages', value),
              ),
              SwitchListTile(
                title: const Text('Study reminders'),
                value: user.studyReminders,
                onChanged: (value) => repository.saveSetting('studyReminders', value),
              ),
              SwitchListTile(
                title: const Text('Crowding alerts'),
                value: crowdingAlerts,
                onChanged: (value) => setState(() => crowdingAlerts = value), // looks only
              ),

              sectionTitle('Privacy'),
              SwitchListTile(
                title: const Text('Share check-in status'),
                value: user.shareCheckInStatus,
                onChanged: (value) => repository.saveSetting('shareCheckInStatus', value),
              ),
              SwitchListTile(
                title: const Text('Show study subject'),
                value: user.showStudySubject,
                onChanged: (value) => repository.saveSetting('showStudySubject', value),
              ),

              sectionTitle('Discovery'),
              ListTile(
                title: const Text('Default radius'),
                subtitle: const Text('How far the map looks for study places'),
                trailing: Text('${draggingRadius ?? user.radiusKm} km'),
              ),
              Slider(
                value: (draggingRadius ?? user.radiusKm).toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                onChanged: (value) => setState(() => draggingRadius = value.round()),
                onChangeEnd: (value) async {
                  await repository.saveRadius(value.round());
                  if (mounted) setState(() => draggingRadius = null);
                },
              ),

              sectionTitle('About'),
              const ListTile(
                title: Text('Version'),
                trailing: Text('1.0.0'),
              ),
              ListTile(
                title: const Text('Terms of Service'),
                onTap: () => showText('Terms of Service', termsText),
              ),
              ListTile(
                title: const Text('Privacy Policy'),
                onTap: () => showText('Privacy Policy', privacyText),
              ),
            ],
          );
        },
      ),
    );
  }

  // Grey title above each group of settings.
  Widget sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(title, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
    );
  }

  // Shows a text in a pop-up box.
  void showText(String title, String text) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(text)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  final privacyText =
      'StudySpot follows the Egyptian Personal Data Protection Law (PDPL) and the GDPR.\n\n'
      '- We save only your first name and email.\n'
      '- Other students see only your first name and, if you allow it, your study subject.\n'
      '- Your location is never tracked in the background.\n'
      '- Check-ins end automatically after 2 hours.';

  final termsText =
      'StudySpot helps university students find study places and meet other students.\n\n'
      '- Use your real Google account.\n'
      '- Be respectful in chats.\n'
      '- Crowding levels are estimates.';
}
