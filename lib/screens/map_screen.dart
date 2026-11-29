// PART 2 (Place Discovery) - Khaled
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

// The map (OpenStreetMap) with the student's location.
// Privacy: the location is read only when the map opens or the button is pressed.
// It is never tracked in the background (NFR 6).
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final mapController = MapController();

  // Where the map starts before we know the location: Cairo
  final cairo = const LatLng(30.0444, 31.2357);

  // The student's location (empty until we find it)
  LatLng? myLocation;

  // Finds the student's location and moves the map there.
  Future<void> findMyLocation() async {
    // 1. Is location (GPS) turned on?
    final gpsOn = await Geolocator.isLocationServiceEnabled();
    if (!gpsOn) {
      showMessage('Please turn on location to see places near you.');
      return;
    }

    // 2. Did the student allow the app to use location?
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      showMessage('Location permission is off. The map shows Cairo instead.');
      return;
    }

    // 3. Get the location once
    final position = await Geolocator.getCurrentPosition();

    setState(() {
      myLocation = LatLng(position.latitude, position.longitude);
    });

    // 4. Move the map to the student
    mapController.move(myLocation!, 15);
  }

  void showMessage(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    // The blue dot for "you are here" (only after we know the location)
    final markers = <Marker>[];
    if (myLocation != null) {
      markers.add(
        Marker(
          point: myLocation!,
          width: 30,
          height: 30,
          child: const Icon(Icons.my_location, color: Colors.blue, size: 30),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Map')),
      body: FlutterMap(
        mapController: mapController,
        options: MapOptions(
          initialCenter: cairo,
          initialZoom: 12,
          onMapReady: findMyLocation, // ask for the location when the map is ready
        ),
        children: [
          // The map pictures (tiles) come from OpenStreetMap.
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.studyspot.studyspot',
          ),
          MarkerLayer(markers: markers),
          // OpenStreetMap asks every app to show this credit.
          SimpleAttributionWidget(
            source: const Text('OpenStreetMap contributors'),
          ),
        ],
      ),
      // Button to go back to my location
      floatingActionButton: FloatingActionButton(
        onPressed: findMyLocation,
        child: const Icon(Icons.my_location),
      ),
    );
  }
}
