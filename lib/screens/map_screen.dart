// PART 2 (Place Discovery) - Khaled
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/place.dart';
import '../repositories/place_repository.dart';

// The map (OpenStreetMap): the student's location + nearby study places.
// Privacy: the location is read only when the map opens or the button is pressed.
// It is never tracked in the background (NFR 6).
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final mapController = MapController();
  final placeRepository = PlaceRepository();

  // Where the map starts before we know the location: Cairo
  final cairo = const LatLng(30.0444, 31.2357);

  // Search distance around the student (later this comes from Settings)
  final radiusMeters = 2000;

  LatLng? myLocation; // the student's location (empty until we find it)
  LatLng searchCenter = const LatLng(30.0444, 31.2357); // where we searched for places
  List<Place> places = []; // the study places we found
  bool isLoading = false;
  bool showList = false; // false = map view, true = list view

  // Finds the student's location, then loads the places around it.
  Future<void> findMyLocation() async {
    // 1. Is location (GPS) turned on?
    final gpsOn = await Geolocator.isLocationServiceEnabled();
    if (!mounted) return;
    if (!gpsOn) {
      showMessage('Please turn on location to see places near you.');
      loadPlaces(cairo);
      return;
    }

    // 2. Did the student allow the app to use location?
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (!mounted) return;
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      showMessage('Location permission is off. Showing places in Cairo instead.');
      loadPlaces(cairo);
      return;
    }

    // 3. Get the location once
    final position = await Geolocator.getCurrentPosition();
    final location = LatLng(position.latitude, position.longitude);

    // Stop if the student left the map while we were waiting
    if (!mounted) return;

    setState(() => myLocation = location);

    // 4. Move the map to the student and load places around them
    mapController.move(location, 15);
    loadPlaces(location);
  }

  // Asks OpenStreetMap for study places around a point (FR 2).
  Future<void> loadPlaces(LatLng center) async {
    setState(() {
      isLoading = true;
      searchCenter = center;
    });

    try {
      final found = await placeRepository.findNearbyPlaces(
        center.latitude,
        center.longitude,
        radiusMeters,
      );
      if (!mounted) return;

      // Closest places first
      found.sort((a, b) => distanceTo(a).compareTo(distanceTo(b)));

      setState(() => places = found);
      showMessage('${found.length} study places nearby');
    } catch (error) {
      showMessage('Could not load places. Please try again.');
    }

    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  // Small box at the bottom when a place is tapped.
  // (The full details screen comes in Step 4.)
  void showPlace(Place place) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(place.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Type: ${place.type}'),
              Text(place.hasWifi ? 'Wi-Fi: yes' : 'Wi-Fi: unknown'),
              Text('Opening hours: ${place.openingHours ?? 'unknown'}'),
            ],
          ),
        );
      },
    );
  }

  // A different icon for each type of place.
  IconData iconFor(Place place) {
    if (place.type == 'library') {
      return Icons.local_library;
    } else if (place.type == 'cafe') {
      return Icons.local_cafe;
    } else {
      return Icons.work;
    }
  }

  // Distance in meters from where we searched (the student) to a place.
  double distanceTo(Place place) {
    return Geolocator.distanceBetween(
      searchCenter.latitude,
      searchCenter.longitude,
      place.lat,
      place.lng,
    );
  }

  // Example: 450 -> "450 m", 1234 -> "1.2 km"
  String distanceText(Place place) {
    final meters = distanceTo(place);
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  // List view: the same places as a list, closest first (Figure 5.7).
  Widget buildList() {
    if (places.isEmpty) {
      return const Center(child: Text('No study places found yet.'));
    }

    return ListView.builder(
      itemCount: places.length,
      itemBuilder: (context, index) {
        final place = places[index];
        return ListTile(
          leading: Icon(iconFor(place), color: Colors.blue),
          title: Text(place.name),
          subtitle: Text('${place.type} - ${distanceText(place)}'),
          trailing: place.hasWifi ? const Icon(Icons.wifi) : null,
          onTap: () => showPlace(place),
        );
      },
    );
  }

  void showMessage(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>[];

    // One marker for each study place
    for (final place in places) {
      markers.add(
        Marker(
          point: LatLng(place.lat, place.lng),
          width: 36,
          height: 36,
          child: GestureDetector(
            onTap: () => showPlace(place),
            child: CircleAvatar(
              backgroundColor: Colors.white,
              child: Icon(iconFor(place), color: Colors.blue, size: 20),
            ),
          ),
        ),
      );
    }

    // The red icon for "you are here"
    if (myLocation != null) {
      markers.add(
        Marker(
          point: myLocation!,
          width: 30,
          height: 30,
          child: const Icon(Icons.my_location, color: Colors.red, size: 30),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Map'),
        actions: [
          // Button to switch between map and list
          IconButton(
            icon: Icon(showList ? Icons.map : Icons.list),
            tooltip: showList ? 'Show map' : 'Show list',
            onPressed: () => setState(() => showList = !showList),
          ),
          // A small loading circle while places are loading
          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
        ],
      ),
      // IndexedStack shows one of the two (map or list) and keeps the other ready.
      body: IndexedStack(
        index: showList ? 1 : 0,
        children: [
          buildMap(markers),
          buildList(),
        ],
      ),
      // Button: go back to my location and reload places
      floatingActionButton: FloatingActionButton(
        onPressed: findMyLocation,
        child: const Icon(Icons.my_location),
      ),
    );
  }

  // Map view: OpenStreetMap with the markers.
  Widget buildMap(List<Marker> markers) {
    return FlutterMap(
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
    );
  }
}
