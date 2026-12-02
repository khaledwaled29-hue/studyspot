// PART 2 (Place Discovery) - Khaled
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/crowding.dart';
import '../models/place.dart';
import '../repositories/place_repository.dart';
import '../repositories/user_repository.dart';
import 'place_details_screen.dart';

// The map (OpenStreetMap): the student's location + nearby study places,
// as a map or a list, with filters (FR 2, FR 3, FR 15).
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
  final userRepository = UserRepository();

  // Where the map starts before we know the location: Cairo
  final cairo = const LatLng(30.0444, 31.2357);

  LatLng? myLocation; // the student's location (empty until we find it)
  LatLng searchCenter = const LatLng(30.0444, 31.2357); // where we searched for places
  List<Place> places = []; // all the study places we found
  int loadedRadiusKm = 0; // the distance we last searched with

  // Live crowding from Firestore (reports, BestTime, check-ins): placeId -> data
  Map<String, Map<String, dynamic>> liveCrowding = {};
  bool isLoading = false;
  bool showList = false; // false = map view, true = list view

  // Filters (FR 3)
  int radiusKm = 2; // search distance, starts from the Default radius setting
  bool onlyOpenNow = false;
  bool onlyWifi = false;
  Set<String> types = {'library', 'cafe', 'coworking'};
  Set<int> crowdLevels = {1, 2, 3}; // 1 = Low, 2 = Medium, 3 = High

  // The places that pass the filters. The map and the list both show these.
  List<Place> get filteredPlaces {
    final result = <Place>[];
    for (final place in places) {
      if (distanceTo(place) > radiusKm * 1000) continue;
      if (!types.contains(place.type)) continue;
      if (onlyWifi && !place.hasWifi) continue;
      if (onlyOpenNow && place.isOpenNow() != true) continue;
      if (!crowdLevels.contains(crowdingOf(place).level)) continue;
      result.add(place);
    }
    return result;
  }

  // The crowding level of a place (FR 4).
  Crowding crowdingOf(Place place) {
    final live = liveCrowding[place.id];
    final activeCheckIns = (live?['activeCheckIns'] ?? 0) as int;
    return Crowding.forPlace(place.type, live, activeCheckIns);
  }

  // Reads the live crowding (reports + check-ins) from Firestore.
  Future<void> loadLiveCrowding() async {
    try {
      final live = await placeRepository.loadLiveCrowding();
      if (mounted) setState(() => liveCrowding = live);
    } catch (error) {
      // If it fails, the map still shows the estimated crowding
    }
  }

  // When the map is ready: read the Default radius, then find the location.
  Future<void> start() async {
    try {
      final savedRadius = await userRepository.loadRadius();
      if (mounted) setState(() => radiusKm = savedRadius);
    } catch (error) {
      // Keep 2 km if we can't read the setting
    }
    await findMyLocation();
  }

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
        radiusKm * 1000, // km -> meters
      );
      if (!mounted) return;

      // Closest places first
      found.sort((a, b) => distanceTo(a).compareTo(distanceTo(b)));

      setState(() {
        places = found;
        loadedRadiusKm = radiusKm;
      });
      loadLiveCrowding();
      showMessage('${found.length} study places within $radiusKm km');
    } catch (error) {
      showMessage('Could not load places. Please try again.');
    }

    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  // The filters box (FR 3). Opens from the filter button at the top.
  void openFilters() {
    // Copies, so nothing changes until "Apply filters" is pressed
    int newRadius = radiusKm;
    bool newOpenNow = onlyOpenNow;
    bool newWifi = onlyWifi;
    Set<String> newTypes = {...types};
    Set<int> newLevels = {...crowdLevels};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        // StatefulBuilder lets the switches inside the box move.
        return StatefulBuilder(
          builder: (context, setBoxState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Filters', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),

                  // Distance
                  Text('Distance: $newRadius km'),
                  Slider(
                    value: newRadius.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    onChanged: (value) => setBoxState(() => newRadius = value.round()),
                  ),

                  // Open now and Wi-Fi
                  SwitchListTile(
                    title: const Text('Open now'),
                    value: newOpenNow,
                    onChanged: (value) => setBoxState(() => newOpenNow = value),
                  ),
                  SwitchListTile(
                    title: const Text('Has Wi-Fi'),
                    value: newWifi,
                    onChanged: (value) => setBoxState(() => newWifi = value),
                  ),

                  // Type of place
                  const Text('Type of place'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final type in ['library', 'cafe', 'coworking'])
                        FilterChip(
                          label: Text(type),
                          selected: newTypes.contains(type),
                          onSelected: (selected) {
                            setBoxState(() {
                              if (selected) {
                                newTypes.add(type);
                              } else {
                                newTypes.remove(type);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Crowding (FR 4)
                  const Text('Crowding'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final level in [1, 2, 3])
                        FilterChip(
                          label: Text(Crowding(level, '').label),
                          selected: newLevels.contains(level),
                          onSelected: (selected) {
                            setBoxState(() {
                              if (selected) {
                                newLevels.add(level);
                              } else {
                                newLevels.remove(level);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Apply
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      child: const Text('Apply filters'),
                      onPressed: () {
                        Navigator.pop(context);
                        applyFilters(newRadius, newOpenNow, newWifi, newTypes, newLevels);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void applyFilters(
      int newRadius, bool newOpenNow, bool newWifi, Set<String> newTypes, Set<int> newLevels) {
    // We only need a new search if the new distance is BIGGER than the last search.
    // A smaller distance just hides the far places (fast, no internet needed).
    // (Exception: the server sends at most 150 places. If we got 150, some close
    // places may be missing, so we search again.)
    final gotTheMaximum = places.length >= 150;
    final needNewSearch = newRadius > loadedRadiusKm ||
        (newRadius != loadedRadiusKm && gotTheMaximum);

    setState(() {
      radiusKm = newRadius;
      onlyOpenNow = newOpenNow;
      onlyWifi = newWifi;
      types = newTypes;
      crowdLevels = newLevels;
    });

    // The other filters (open now, Wi-Fi, type) work on the places we already have.
    if (needNewSearch) {
      loadPlaces(searchCenter);
    }
  }

  // Opens the place details screen.
  // When the student comes back, refresh the crowding (they may have reported it).
  Future<void> showPlace(Place place) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PlaceDetailsScreen(place: place, distance: distanceText(place)),
      ),
    );
    loadLiveCrowding();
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

  void showMessage(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final shownPlaces = filteredPlaces;
    final markers = <Marker>[];

    // One marker for each study place
    for (final place in shownPlaces) {
      markers.add(
        Marker(
          point: LatLng(place.lat, place.lng),
          width: 36,
          height: 36,
          child: GestureDetector(
            onTap: () => showPlace(place),
            // The circle's colour is the crowding level (green / orange / red)
            child: CircleAvatar(
              backgroundColor: crowdingOf(place).color,
              child: Icon(iconFor(place), color: Colors.white, size: 20),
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
          // Filters
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Filters',
            onPressed: openFilters,
          ),
          // Switch between map and list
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
          buildList(shownPlaces),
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
        onMapReady: start, // read the radius and find the location when the map is ready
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

  // List view: the same places as a list, closest first (Figure 5.7).
  Widget buildList(List<Place> shownPlaces) {
    if (shownPlaces.isEmpty) {
      return const Center(child: Text('No study places match. Try changing the filters.'));
    }

    return ListView.builder(
      itemCount: shownPlaces.length,
      itemBuilder: (context, index) {
        final place = shownPlaces[index];
        final crowding = crowdingOf(place);
        return ListTile(
          leading: Icon(iconFor(place), color: crowding.color),
          title: Text(place.name),
          subtitle: Text('${place.type} - ${distanceText(place)} - ${crowding.label}'),
          trailing: place.hasWifi ? const Icon(Icons.wifi) : null,
          onTap: () => showPlace(place),
        );
      },
    );
  }
}
