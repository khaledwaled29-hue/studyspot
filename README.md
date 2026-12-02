# StudySpot

Flutter + Firebase app that helps university students find study places and study partners.

## Who does what

| Part | What | Who |
|---|---|---|
| 1 | Sign-in, Profile, Settings | Khaled |
| 2 | Map, Places, Crowding | Khaled |
| 3 | Check-In, Students Here | Classmate |
| 4 | Messaging + Chatbot | Classmate |

## Folder tree (`lib/`)

Each file starts with a comment saying which part it belongs to.

```
lib/
  main.dart                       Part 1   app start: Login or Home
  firebase_options.dart           shared   made by "flutterfire configure", don't edit

  models/                         the data
    app_user.dart                 Part 1   the student
    place.dart                    Part 2   a study place
    crowding.dart                 Part 2   crowding level: Low / Medium / High
    check_in.dart                 Part 3
    chat.dart                     Part 4
    message.dart                  Part 4

  repositories/                   the ONLY files that talk to Firebase
    auth_repository.dart          Part 1   sign in / sign out
    user_repository.dart          Part 1   profile / settings
    place_repository.dart         Part 2   find places, crowding
    check_in_repository.dart      Part 3
    chat_repository.dart          Part 4
    chatbot_repository.dart       Part 4   chatbot

  screens/                        what the student sees
    login_screen.dart             Part 1
    home_screen.dart              shared   bottom bar (Part 3/4 add Check-In and Chat tabs here)
    map_screen.dart               Part 2
    place_details_screen.dart     shared   Part 2 builds it, Part 3 adds "Check In Here"
    profile_screen.dart           Part 1
    settings_screen.dart          Part 1
    check_in_screen.dart          Part 3
    students_here_screen.dart     Part 3
    chats_screen.dart             Part 4
    chat_screen.dart              Part 4
    chatbot_screen.dart           Part 4
```

**Rule:** screens never call Firebase directly. They call a repository (MVVM).

## Firestore: where the parts connect

```
users/{userId}                    Part 1 creates it at first sign-in
  firstName, email
  checkInCount: 0                 Part 3 updates
  studyHours: 0                   Part 3 updates
  currentPlaceId: null            Part 3 sets at check-in
  currentPlaceName: null          Part 3
  currentSubject: null            Part 3
  settings:
    shareCheckInStatus: true      Part 3: if false, hide in "Students Here"
    showStudySubject: true        Part 3: if false, hide the subject
    chatMessages: true            Part 4: if false, no chat notifications
    studyReminders: true          Part 3: reminder before check-in expires

places/{placeId}                  Part 2 creates
  name, type, address, lat, lng
  activeCheckInCount: 0           Part 3: +1 check-in, -1 check-out/expiry (used for crowding)
  lastReport: 1|2|3               Part 2: last "how busy" report (1 quiet, 2 some, 3 busy)
  lastReportAt: time              Part 2: when it was reported (counts for 1 hour)
  bestTimeTried / bestTimeFound   Part 2: BestTime forecast asked once per place
  bestTimeWeek                    Part 2: the weekly forecast (day 0-6 -> 24 hours)

placeSearches/{name}              Part 2 (cache of place searches, 24 hours)

checkIns/{checkInId}              Part 3
chats/{chatId}/messages/{id}      Part 4
botChats/{userId}/messages/{id}   Part 4 (chatbot)
```

If a field doesn't exist yet, treat it as empty or 0, so nobody gets blocked.

## Working together

1. **Before you start:** click **Sync** (pull) in VS Code to get the latest code.
2. Work on **your own files**.
3. **Shared files** (`home_screen.dart`, `place_details_screen.dart`, `main.dart`): tell the other person before changing them.
4. **When you finish something:** Commit with a short message, then **Sync** (push).

## Private keys (not on GitHub)

`lib/secrets.dart` holds the BestTime key and is in `.gitignore`.
After cloning, copy `lib/secrets_example.dart` to `lib/secrets.dart`.
With an empty key the app still works (crowding uses the estimate).

Crowding counts **running check-ins** from `checkIns` (expiresAt in the future),
so a check-in that expired while its student was away is not counted.

## Run it

```
flutter pub get
flutter run -d chrome
```
