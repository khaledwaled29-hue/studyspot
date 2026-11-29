import 'package:flutter/material.dart';

import 'map_screen.dart';
import 'profile_screen.dart';

// The bottom bar with two tabs: Map and Profile.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedTab = 0; // 0 = Map, 1 = Profile

  @override
  Widget build(BuildContext context) {
    Widget currentScreen;
    if (selectedTab == 0) {
      currentScreen = const MapScreen();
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
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
