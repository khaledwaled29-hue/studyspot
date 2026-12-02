// PART 2 (Place Discovery) - Khaled
import 'package:flutter/material.dart';

// How busy a place is (FR 4): 1 = Low (green), 2 = Medium (orange), 3 = High (red).
//
// No free service gives live crowding, so the app decides in this order:
//   1. A student reported it in the last hour         -> "Reported by students"
//   2. Many students are checked in now (Part 3)       -> "From check-ins"
//   3. BestTime has a forecast for this place          -> "Forecast (BestTime)"
//   4. Otherwise, a guess from the type and the time   -> "Estimated"
class Crowding {
  final int level; // 1, 2 or 3
  final String source; // where the level comes from

  Crowding(this.level, this.source);

  String get label {
    if (level == 1) return 'Low';
    if (level == 2) return 'Medium';
    return 'High';
  }

  Color get color {
    if (level == 1) return Colors.green;
    if (level == 2) return Colors.orange; // yellow is hard to read on white
    return Colors.red;
  }

  // Works out the crowding level for a place.
  // live = the place's data from Firestore (may be empty).
  // activeCheckIns = students checked in there right now.
  static Crowding forPlace(String type, Map<String, dynamic>? live, int activeCheckIns) {
    live ??= {};

    // 1. A report from a student in the last hour
    final reportLevel = live['lastReport'];
    final reportTime = live['lastReportAt'];
    if (reportLevel != null && reportTime != null) {
      final reportedAt = reportTime.toDate() as DateTime;
      final minutesAgo = DateTime.now().difference(reportedAt).inMinutes;
      if (minutesAgo <= 60) {
        return Crowding(reportLevel as int, 'Reported by students');
      }
    }

    // 2. Students checked in now
    if (activeCheckIns >= 8) return Crowding(3, 'From check-ins');
    if (activeCheckIns >= 3) return Crowding(2, 'From check-ins');

    // 3. BestTime forecast for this hour
    final forecast = bestTimeNow(live['bestTimeWeek']);
    if (forecast != null && forecast != 999) {
      if (forecast <= -1) return Crowding(1, 'Forecast (BestTime)');
      if (forecast == 0) return Crowding(2, 'Forecast (BestTime)');
      return Crowding(3, 'Forecast (BestTime)');
    }

    // 4. A guess from the type of place and the hour
    return Crowding(estimateByTime(type, DateTime.now().hour), 'Estimated');
  }

  // BestTime's number for right now, from the saved week:
  //   -2 / -1 = quieter than usual, 0 = average, 1 / 2 = busier, 999 = closed.
  // Returns null if there is no BestTime data.
  //
  // BestTime's "day" starts at 6 AM and ends at 5 AM the next morning,
  // so at 2 AM on Tuesday we look at Monday.
  static int? bestTimeNow(dynamic week) {
    if (week == null) return null;
    final now = DateTime.now();

    var dayIndex = now.weekday - 1; // 0 = Monday ... 6 = Sunday
    if (now.hour < 6) {
      dayIndex = (dayIndex + 6) % 7; // the day before
    }

    final hours = week['$dayIndex'];
    if (hours == null) return null;
    return hours[now.hour] as int;
  }

  // The guess: when are cafes, libraries and coworking spaces usually busy?
  static int estimateByTime(String type, int hour) {
    if (type == 'cafe') {
      if (hour >= 18 && hour <= 23) return 3; // evenings are busy
      if (hour >= 12 && hour < 18) return 2; // afternoons are medium
      return 1; // mornings and late night are quiet
    }
    if (type == 'library') {
      if (hour >= 12 && hour < 17) return 3; // afternoons are busy
      if (hour >= 9 && hour < 20) return 2;
      return 1;
    }
    // coworking
    if (hour >= 12 && hour < 18) return 3;
    if (hour >= 9 && hour < 22) return 2;
    return 1;
  }
}
