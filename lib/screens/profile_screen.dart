import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_repository.dart';
import 'settings_screen.dart';

// Profile screen (Figure 5.11)
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // Sign-out with a confirmation box first (Figure 5.12).
  Future<void> askToSignOut(BuildContext context) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text(
              'You will be signed out of your account. Your study history will be saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child:
                  const Text('Sign out', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    // Only sign out if the student pressed "Sign out".
    if (answer == true) {
      await AuthRepository().signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: StreamBuilder<AppUser>(
        stream: UserRepository().watchMyProfile(),
        builder: (context, snapshot) {
          // Still loading
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = snapshot.data!;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // First letter of the name, name and email
              ListTile(
                leading: CircleAvatar(
                    child:
                        Text(user.firstName.isEmpty ? '?' : user.firstName[0])),
                title:
                    Text(user.firstName, style: const TextStyle(fontSize: 20)),
                subtitle: Text(user.email),
              ),
              const SizedBox(height: 16),

              // Numbers (check-ins and total study time)
              Row(
                children: [
                  Expanded(
                      child: numberCard('${user.checkInCount}', 'Check-ins')),
                  Expanded(
                    child: numberCard(
                      '${user.studyHours.toStringAsFixed(1)}h',
                      'Study time',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Settings and sign-out
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const SettingsScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title:
                    const Text('Sign out', style: TextStyle(color: Colors.red)),
                onTap: () => askToSignOut(context),
              ),
            ],
          );
        },
      ),
    );
  }

  // A small box with a number and a label under it.
  Widget numberCard(String number, String label) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(number,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text(label),
          ],
        ),
      ),
    );
  }
}
