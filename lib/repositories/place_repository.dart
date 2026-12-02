// PART 2 (Place Discovery) - Khaled
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/place.dart';
import '../secrets.dart';

// Finds study places near a location (FR 2) and saves them in Firestore.
// The places come from OpenStreetMap (free, no API key), using the Overpass service.
class PlaceRepository {
  // OpenStreetMap has several free Overpass servers.
  // If one is busy or slow, we try the next one.
  final servers = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    'https://overpass.private.coffee/api/interpreter', // works in the phone app only
  ];
  final database = FirebaseFirestore.instance;

  // FR 2 + FR 14: study places near a point.
  // First we look in our own cache in Firestore. Only if it's missing or older
  // than 24 hours do we ask OpenStreetMap (which is free but often busy).
  // All students near the same spot share the cache, so it's fast for everyone.
  Future<List<Place>> findNearbyPlaces(double lat, double lng, int radiusMeters) async {
    // The cache name: the location rounded to about 1 km, plus the distance.
    // Example: "31.23_29.95_2000"
    final cacheName = '${lat.toStringAsFixed(2)}_${lng.toStringAsFixed(2)}_$radiusMeters';
    final cacheDocument = database.collection('placeSearches').doc(cacheName);

    // 1. Is there a recent search saved?
    try {
      final saved = await cacheDocument.get();
      final savedAt = saved.data()?['savedAt'];
      if (savedAt is Timestamp) {
        final hoursOld = DateTime.now().difference(savedAt.toDate()).inHours;
        if (hoursOld < 24) {
          final list = saved.data()!['places'] as List;
          return list.map((map) => Place.fromMap(Map<String, dynamic>.from(map))).toList();
        }
      }
    } catch (error) {
      // No cache: ask OpenStreetMap below
    }

    // 2. Ask OpenStreetMap
    final places = await askOpenStreetMap(lat, lng, radiusMeters);

    // 3. Save it for the next 24 hours
    try {
      await cacheDocument.set({
        'savedAt': FieldValue.serverTimestamp(),
        'places': places.map((place) => place.toMap()).toList(),
      });
    } catch (error) {
      // Saving the cache is not important enough to stop the app
    }
    return places;
  }

  // Asks the free Overpass servers for study places around a point.
  Future<List<Place>> askOpenStreetMap(double lat, double lng, int radiusMeters) async {
    // The question we send to OpenStreetMap:
    // "give me libraries, cafes and coworking spaces within radiusMeters of this point"
    // (one short question is faster than many)
    final around = 'around:$radiusMeters,$lat,$lng';
    final query = '''
[out:json][timeout:15];
(
  node["amenity"~"^(library|cafe|coworking_space)\$"]["name"]($around);
  way["amenity"~"^(library|cafe|coworking_space)\$"]["name"]($around);
);
out center 150;
''';

    // Try each server until one answers
    for (final server in servers) {
      try {
        final response = await http
            .post(Uri.parse(server), body: {'data': query})
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final elements = data['elements'] as List;

          final places = <Place>[];
          for (final element in elements) {
            places.add(Place.fromOpenStreetMap(element));
          }
          return places;
        }
        // Busy (error 429 or 504): try the next server
      } catch (error) {
        // Too slow or no answer: try the next server
      }
    }

    throw Exception('All servers are busy. Please try again.');
  }

  // Saves the place in Firestore at places/{placeId}, so Part 3 (Check-In) can use it.
  // "merge: true" keeps fields we don't send, like activeCheckInCount.
  Future<void> savePlace(Place place) async {
    await database.collection('places').doc(place.id).set({
      'name': place.name,
      'type': place.type,
      'address': place.address,
      'lat': place.lat,
      'lng': place.lng,
    }, SetOptions(merge: true));
  }

  // The place's live data from Firestore: students here (from Part 3)
  // and the last crowding report. Updates live.
  Stream<Map<String, dynamic>> watchPlaceLive(String placeId) {
    return database.collection('places').doc(placeId).snapshots().map((snapshot) {
      return snapshot.data() ?? {};
    });
  }

  // A student says how busy the place is now: 1 = quiet, 2 = some people, 3 = busy.
  Future<void> reportCrowding(String placeId, int level) async {
    await database.collection('places').doc(placeId).set({
      'lastReport': level,
      'lastReportAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // For the map: the places that have live crowding information right now.
  // Only 3 small questions to Firestore, not one for every place.
  // Returns: placeId -> that place's data (+ 'activeCheckIns': how many now)
  Future<Map<String, Map<String, dynamic>>> loadLiveCrowding() async {
    final result = <String, Map<String, dynamic>>{};
    final oneHourAgo = Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 1)));

    // 1. Places a student reported in the last hour
    final reported = await database
        .collection('places')
        .where('lastReportAt', isGreaterThan: oneHourAgo)
        .get();
    for (final doc in reported.docs) {
      result[doc.id] = doc.data();
    }

    // 2. Places that have a BestTime forecast
    final withForecast = await database
        .collection('places')
        .where('bestTimeFound', isEqualTo: true)
        .get();
    for (final doc in withForecast.docs) {
      result[doc.id] = doc.data();
    }

    // 3. Check-ins that are still running (Part 3), counted per place.
    // We count real check-ins instead of trusting a counter, so a check-in
    // that expired while its student was away is not counted.
    final running = await database
        .collection('checkIns')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .get();
    for (final doc in running.docs) {
      final placeId = doc.data()['placeId'] as String?;
      if (placeId == null) continue;
      result[placeId] ??= {};
      result[placeId]!['activeCheckIns'] = (result[placeId]!['activeCheckIns'] ?? 0) + 1;
    }

    return result;
  }

  // Students checked in at one place right now (FR 7). Updates live.
  Stream<int> watchActiveCheckIns(String placeId) {
    return database
        .collection('checkIns')
        .where('placeId', isEqualTo: placeId)
        .snapshots()
        .map((snapshot) {
      final now = DateTime.now();
      var count = 0;
      for (final doc in snapshot.docs) {
        final expiresAt = doc.data()['expiresAt'];
        if (expiresAt is Timestamp && expiresAt.toDate().isAfter(now)) {
          count++;
        }
      }
      return count;
    });
  }

  // Asks BestTime for this place's weekly foot-traffic forecast, ONCE per place.
  // The answer is saved in Firestore, so the next students read it for free
  // (BestTime charges credits for each new forecast).
  Future<void> loadBestTime(Place place, String? address) async {
    // Websites can't call BestTime (the browser blocks it: "CORS"),
    // so only the phone app asks. The website uses the other sources.
    if (kIsWeb) return;
    if (bestTimePrivateKey.isEmpty || bestTimePrivateKey.startsWith('PASTE')) return;
    if (address == null) return; // BestTime needs an address

    final document = database.collection('places').doc(place.id);
    final snapshot = await document.get();
    if (snapshot.data()?['bestTimeTried'] == true) return; // already asked before

    final url = Uri.https('besttime.app', '/api/v1/forecasts', {
      'api_key_private': bestTimePrivateKey,
      'venue_name': place.name,
      'venue_address': '$address, Egypt',
    });

    try {
      final response = await http.post(url).timeout(const Duration(seconds: 30));
      final data = jsonDecode(response.body);

      final save = <String, dynamic>{'bestTimeTried': true, 'bestTimeFound': false};

      if (data['status'] == 'OK') {
        // Save the week: for each day (0 = Monday), 24 numbers, one per hour.
        // Each number: -2 / -1 quieter, 0 average, 1 / 2 busier, 999 closed.
        final week = <String, List<int>>{};
        final days = data['analysis'] as List;
        for (var dayIndex = 0; dayIndex < days.length; dayIndex++) {
          final hours = List<int>.filled(24, 999);
          for (final hour in days[dayIndex]['hour_analysis']) {
            final clockHour = hour['hour'] as int;
            if (clockHour >= 0 && clockHour < 24) {
              hours[clockHour] = hour['intensity_nr'] as int;
            }
          }
          week['$dayIndex'] = hours;
        }
        save['bestTimeFound'] = true;
        save['bestTimeWeek'] = week;
        save['bestTimeVenueId'] = data['venue_info']['venue_id'];
      }

      // Save the answer (found or not found), so we never ask twice.
      await document.set(save, SetOptions(merge: true));
    } catch (error) {
      // No answer (no internet, or the browser blocked it): try again next time.
    }
  }

  // Finds an address from the place's location, when OpenStreetMap has no address for it.
  // Uses Nominatim (OpenStreetMap's free address service).
  // Rule of the service: max 1 request per second, so we only call it
  // when a student opens one place.
  Future<String?> findAddress(Place place) async {
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse'
      '?format=jsonv2&lat=${place.lat}&lon=${place.lng}&zoom=18&addressdetails=1&accept-language=en',
    );

    // The service asks apps to say who they are (browsers do this by themselves).
    final headers = <String, String>{};
    if (!kIsWeb) {
      headers['User-Agent'] = 'StudySpot graduation project';
    }

    final response = await http.get(url, headers: headers);
    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body);
    final address = data['address'];
    if (address == null) return null;

    // Build a short address: street, area, city
    final parts = <String>[];
    if (address['road'] != null) parts.add(address['road']);
    if (address['neighbourhood'] != null) {
      parts.add(address['neighbourhood']);
    } else if (address['suburb'] != null) {
      parts.add(address['suburb']);
    }
    if (address['city'] != null) parts.add(address['city']);

    if (parts.isEmpty) return null;
    return parts.join(', ');
  }
}
