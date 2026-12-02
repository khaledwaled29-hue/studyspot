// PART 2 (Place Discovery) - Khaled
// A study place: a library, a cafe or a coworking space.
class Place {
  final String id; // example: "node_123456" (also used as the Firestore document ID)
  final String name;
  final String type; // "library", "cafe" or "coworking"
  final double lat;
  final double lng;
  final bool hasWifi;
  final String? address; // may be missing
  final String? openingHours; // example: "Mo-Su 08:00-23:00" (may be missing)

  Place({
    required this.id,
    required this.name,
    required this.type,
    required this.lat,
    required this.lng,
    required this.hasWifi,
    this.address,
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

    // Address: put together the parts OpenStreetMap has
    final addressParts = <String>[];
    if (tags['addr:housenumber'] != null) addressParts.add(tags['addr:housenumber']);
    if (tags['addr:street'] != null) addressParts.add(tags['addr:street']);
    if (tags['addr:city'] != null) addressParts.add(tags['addr:city']);
    String? address;
    if (addressParts.isNotEmpty) {
      address = addressParts.join(', ');
    }

    return Place(
      id: '${element['type']}_${element['id']}',
      name: tags['name'] ?? 'Study place',
      type: type,
      lat: lat,
      lng: lng,
      hasWifi: hasWifi,
      address: address,
      openingHours: tags['opening_hours'],
    );
  }

  // Place -> a map, to save in Firestore (the search cache)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'lat': lat,
      'lng': lng,
      'hasWifi': hasWifi,
      'address': address,
      'openingHours': openingHours,
    };
  }

  // A map from Firestore -> Place
  factory Place.fromMap(Map<String, dynamic> map) {
    return Place(
      id: map['id'],
      name: map['name'],
      type: map['type'],
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      hasWifi: map['hasWifi'] ?? false,
      address: map['address'],
      openingHours: map['openingHours'],
    );
  }

  // Is the place open right now? (FR 5)
  // Returns true (open), false (closed) or null (we don't know).
  //
  // It understands simple opening hours like:
  //   "24/7"
  //   "08:00-23:00"                      (every day)
  //   "Mo-Fr 09:00-17:00"
  //   "Mo-Th 08:00-22:00; Fr off; Sa,Su 10:00-02:00"
  bool? isOpenNow() {
    if (openingHours == null) return null;
    if (openingHours == '24/7') return true;

    final now = DateTime.now();
    final minutesNow = now.hour * 60 + now.minute;
    const dayNames = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    final today = dayNames[now.weekday - 1];

    bool? answer;

    // The rules are separated by ";". A later rule wins for the same day.
    for (var rule in openingHours!.split(';')) {
      rule = rule.trim();
      if (rule.isEmpty) continue;

      // Skip holiday rules like "PH off" (public holidays)
      if (rule.startsWith('PH') || rule.startsWith('SH')) continue;

      // Split "Mo-Fr 09:00-17:00" into days "Mo-Fr" and times "09:00-17:00"
      String days = 'Mo-Su';
      String times = rule;
      if (RegExp(r'^[A-Z][a-z]').hasMatch(rule)) {
        final space = rule.indexOf(' ');
        if (space == -1) return null; // a format we don't understand
        days = rule.substring(0, space);
        times = rule.substring(space + 1).trim();
      }

      if (!_dayIsIncluded(today, days, dayNames)) continue;

      if (times == 'off' || times == 'closed') {
        answer = false;
        continue;
      }

      // Times can be "09:00-13:00,15:00-20:00"
      answer = false;
      for (final range in times.split(',')) {
        final parts = range.trim().split('-');
        if (parts.length != 2) return null;
        final open = _minutes(parts[0]);
        final close = _minutes(parts[1]);
        if (open == null || close == null) return null;

        if (close > open) {
          // Normal: 09:00-17:00
          if (minutesNow >= open && minutesNow < close) answer = true;
        } else {
          // After midnight: 10:00-02:00
          if (minutesNow >= open || minutesNow < close) answer = true;
        }
      }
    }

    // If no rule talks about today, the place is closed today.
    return answer ?? false;
  }

  // Is "Th" inside "Mo-Fr" or "Sa,Su" or "Mo-Th,Sa"?
  static bool _dayIsIncluded(String today, String days, List<String> dayNames) {
    for (final part in days.split(',')) {
      if (part.contains('-')) {
        final ends = part.split('-');
        final from = dayNames.indexOf(ends[0]);
        final to = dayNames.indexOf(ends[1]);
        final todayIndex = dayNames.indexOf(today);
        if (from == -1 || to == -1) continue;
        if (from <= to && todayIndex >= from && todayIndex <= to) return true;
        if (from > to && (todayIndex >= from || todayIndex <= to)) return true; // like "Sa-Mo"
      } else if (part == today) {
        return true;
      }
    }
    return false;
  }

  // "08:30" -> 510 minutes. Returns null if the text is not a time.
  static int? _minutes(String time) {
    final parts = time.trim().split(':');
    if (parts.length != 2) return null;
    final hours = int.tryParse(parts[0]);
    final minutes = int.tryParse(parts[1]);
    if (hours == null || minutes == null) return null;
    return hours * 60 + minutes;
  }
}
