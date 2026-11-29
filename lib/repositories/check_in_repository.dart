// PART 3 (Check-In)
// Check in, check out, end expired check-ins, list "Students Here".
// When checking in / out, also update:
//   users/{userId}:   currentPlaceId, currentPlaceName, currentSubject, checkInCount, studyHours
//   places/{placeId}: activeCheckInCount (+1 on check-in, -1 on check-out or expiry)
// Respect the student's settings:
//   shareCheckInStatus = false -> don't show them in "Students Here"
//   showStudySubject   = false -> hide their subject
