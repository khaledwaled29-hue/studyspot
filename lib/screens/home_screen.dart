import 'package:flutter/material.dart';

import 'chats_screen.dart';
import 'check_in_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';

// The bottom bar with the four tabs: Map, Check-In, Chats and Profile.
// Part 1 built the bar; Part 3 added Check-In and Part 4 added Chats.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedTab = 0; // 0 = Map, 1 = Check-In, 2 = Chats, 3 = Profile

  @override
  Widget build(BuildContext context) {
    Widget currentScreen;
    if (selectedTab == 0) {
      currentScreen = const MapScreen();
    } else if (selectedTab == 1) {
      currentScreen = const CheckInScreen();
    } else if (selectedTab == 2) {
      currentScreen = const ChatsScreen();
    } else {
      currentScreen = const ProfileScreen();
    }

    return Scaffold(
      body: currentScreen,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (index) {
          setState(() => selectedTab = index);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map), label: 'Map'),
          NavigationDestination(icon: Icon(Icons.task_alt), label: 'Check-In'),
          NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline), label: 'Chats'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
