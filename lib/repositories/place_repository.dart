// PART 2 (Place Discovery) - Khaled
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/place.dart';

// Finds study places near a location (FR 2).
// The places come from OpenStreetMap (free, no API key), using the Overpass service.
class PlaceRepository {
  final serverUrl = 'https://overpass-api.de/api/interpreter';

  Future<List<Place>> findNearbyPlaces(double lat, double lng, int radiusMeters) async {
    // The question we send to OpenStreetMap:
    // "give me libraries, cafes and coworking spaces within radiusMeters of this point"
    final around = 'around:$radiusMeters,$lat,$lng';
    final query = '''
[out:json][timeout:25];
(
  nwr["amenity"="library"]($around);
  nwr["amenity"="cafe"]($around);
  nwr["amenity"="coworking_space"]($around);
  nwr["office"="coworking"]($around);
);
out center 100;
''';

    final response = await http.post(Uri.parse(serverUrl), body: {'data': query});

    if (response.statusCode != 200) {
      throw Exception('Could not load places (error ${response.statusCode})');
    }

    final data = jsonDecode(response.body);
    final elements = data['elements'] as List;

    final places = <Place>[];
    for (final element in elements) {
      // Skip places with no name
      if (element['tags'] != null && element['tags']['name'] != null) {
        places.add(Place.fromOpenStreetMap(element));
      }
    }
    return places;
  }
}
