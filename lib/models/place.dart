// PART 2 (Place Discovery) - Khaled
// A study place: a library, a cafe or a coworking space.
class Place {
  final String id; // example: "node/123456" (the place's ID in OpenStreetMap)
  final String name;
  final String type; // "library", "cafe" or "coworking"
  final double lat;
  final double lng;
  final bool hasWifi;
  final String? openingHours; // example: "Mo-Su 08:00-23:00" (may be missing)

  Place({
    required this.id,
    required this.name,
    required this.type,
    required this.lat,
    required this.lng,
    required this.hasWifi,
    this.openingHours,
  });

  // Turns one result from OpenStreetMap into a Place.
  factory Place.fromOpenStreetMap(Map<String, dynamic> element) {
    final tags = element['tags'] ?? {};

    // Points have lat/lon. Buildings have a "center" with lat/lon.
    double lat;
    double lng;
    if (element['lat'] != null) {
      lat = (element['lat'] as num).toDouble();
      lng = (element['lon'] as num).toDouble();
    } else {
      lat = (element['center']['lat'] as num).toDouble();
      lng = (element['center']['lon'] as num).toDouble();
    }

    // What kind of place is it?
    String type;
    if (tags['amenity'] == 'library') {
      type = 'library';
    } else if (tags['amenity'] == 'cafe') {
      type = 'cafe';
    } else {
      type = 'coworking';
    }

    // Wi-Fi: OpenStreetMap writes it as internet_access = wlan / yes / free
    final internet = tags['internet_access'];
    final hasWifi = internet == 'wlan' || internet == 'yes' || internet == 'free';

    return Place(
      id: '${element['type']}/${element['id']}',
      name: tags['name'] ?? 'Study place',
      type: type,
      lat: lat,
      lng: lng,
      hasWifi: hasWifi,
      openingHours: tags['opening_hours'],
    );
  }
}
