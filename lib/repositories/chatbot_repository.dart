// PART 4 (Messaging) - Chatbot
// Sends the student's question to the AI and returns the answer.
// Saved in Firestore at: botChats / {userId} / messages / {messageId}
//
// The MVP assistant is rule-based: it answers from the app's own live data
// (check-ins, study hours) plus fixed study tips. No API key is needed,
// which keeps the project on the free Firebase tier (see Chapter 1.6).
// The rules only allow writing inside botChats/{userId}/messages/..., so
// the conversation is written there directly, never to the parent document.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatbotRepository {
  final auth = FirebaseAuth.instance;
  final database = FirebaseFirestore.instance;

  String get myUserId => auth.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get myBotMessages =>
      database.collection('botChats').doc(myUserId).collection('messages');

  // The whole bot conversation, oldest first, live.
  Stream<List<BotMessage>> watchMyBotMessages() {
    return myBotMessages
        .orderBy('sentAt', descending: false)
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BotMessage.fromFirestore(doc.id, doc.data()))
            .toList());
  }

  // Saves one line of the conversation (mine or the bot's).
  Future<void> _save(String sender, String text) async {
    await myBotMessages.add({
      'sender': sender, // 'me' or 'bot'
      'text': text,
      'sentAt': FieldValue.serverTimestamp(),
    });
  }

  // The student sends a question; the answer is generated and both are saved.
  Future<void> send(String question) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;

    await _save('me', trimmed);

    // Gather a little live data so the answers feel personal.
    final answer = await _think(trimmed);
    await _save('bot', answer);
  }

  // Chooses the best answer for a question.
  Future<String> _think(String question) async {
    final lower = question.toLowerCase();

    // 1. Small talk.
    if (_containsAny(lower, ['hi', 'hello', 'hey', 'salam', 'salam alaykom'])) {
      return 'Hi! I am the StudySpot assistant. '
          'Ask me about your check-in, study hours, or study tips.';
    }
    if (_containsAny(lower, ['how are you', 'ezayak', 'ezay 2alak'])) {
      return 'I am good and ready to help you study! What are you working on today?';
    }
    if (_containsAny(lower, ['thank', 'thanks', 'shukran'])) {
      return 'You are welcome. Good luck with your studying!';
    }

    // 2. My check-in status.
    if (_containsAny(
        lower, ['check-in', 'checkin', 'checked in', 'my place'])) {
      final userSnapshot =
          await database.collection('users').doc(myUserId).get();
      final data = userSnapshot.data() ?? {};
      final place = data['currentPlaceName'];

      if (place == null || (place is String && place.isEmpty)) {
        return 'You are not checked in right now. '
            'Open the Map tab, choose a place and press "Check In Here".';
      }
      return 'You are checked in at $place. '
          'Remember: check-ins end automatically after 2 hours.';
    }

    // 3. My study numbers.
    if (_containsAny(lower, [
      'study hours',
      'my hours',
      'how many hours',
      'study time',
      'progress'
    ])) {
      final userSnapshot =
          await database.collection('users').doc(myUserId).get();
      final data = userSnapshot.data() ?? {};
      final hours = (data['studyHours'] ?? 0) as num;
      final count = (data['checkInCount'] ?? 0) as num;

      return 'You have studied ${hours.toStringAsFixed(1)} hours '
          'in $count check-ins. Keep it up!';
    }

    // 4. How to find places / crowding.
    if (_containsAny(lower, ['crowd', 'crowded', 'crowding', 'busy', 'full', 'empty', 'quiet'])) {
      return 'Every place shows a crowding level: Low (green), Medium (orange) '
          'or High (red). It comes from student reports in the last hour, '
          'students checked in there now, a BestTime forecast, or an estimate '
          'by time of day. Open a place to see where the level comes from.';
    }
    if (_containsAny(lower,
        ['find', 'place', 'places', 'library', 'libraries', 'cafe', 'cafes', 'map', 'near'])) {
      return 'Open the Map tab: it shows libraries, cafes and coworking spaces '
          'near you, coloured by crowding (green, orange, red). Use the filter '
          'button for distance, open now, Wi-Fi or crowding. Tap a place for details.';
    }

    // 5. Study tips (a different one each time).
    if (_containsAny(
        lower, ['tip', 'tips', 'advice', 'focus', 'concentrate', 'pomodoro'])) {
      return _studyTip();
    }

    // 6. Chatting with students.
    if (_containsAny(lower, ['chat', 'message', 'messages', 'talk', 'friend', 'partner'])) {
      return 'Open a place and look at "Students here now". '
          'Press the chat icon next to a student to say hi. '
          'All conversations are in the Chats tab.';
    }

    // 7. Privacy.
    if (_containsAny(
        lower, ['privacy', 'private', 'hide', 'visible', 'location'])) {
      return 'Other students only see your first name and subject while you '
          'are checked in. Your email is never shared, your location is never '
          'tracked in the background, and check-ins end after 2 hours. '
          'You can hide yourself any time in Settings.';
    }

    // 8. Fallback.
    return 'I can help with: your check-in status, your study hours, '
        'finding places on the map, crowding, chatting with students, '
        'privacy, and study tips. Try asking about one of those!';
  }

  // True if the question has one of the words.
  // Whole words only: "hi" must not match "which" or "this".
  // Phrases with a space ("how are you") are matched as they are.
  bool _containsAny(String text, List<String> keywords) {
    final words = text.split(RegExp(r'[^a-z0-9-]+')).toSet();
    for (final keyword in keywords) {
      if (keyword.contains(' ')) {
        if (text.contains(keyword)) return true;
      } else if (words.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  final List<String> _tips = [
    'Try the Pomodoro technique: study 25 minutes, rest 5. '
        'Four rounds, then a longer 20-minute break.',
    'Put your phone on silent and in your bag while studying. '
        'Out of sight really is out of mind.',
    'Study the hardest subject first, when your energy is highest.',
    'Review your notes the same day you wrote them. '
        'It cuts forgetting by more than half.',
    'Drink water and take a short walk every hour. '
        'A fresh brain learns faster.',
    'Teach the topic to a friend (or to me!). '
        'If you can explain it simply, you know it.',
    'Before an exam, practise with old papers under real time limits. '
        'It beats re-reading the slides.',
  ];
  int _lastTip = -1;

  String _studyTip() {
    if (_tips.isEmpty) return 'Keep going, you are doing great!';
    _lastTip = (_lastTip + 1) % _tips.length;
    return _tips[_lastTip];
  }

  // A short welcome line shown when the conversation is empty.
  Future<void> greetIfEmpty() async {
    final existing = await myBotMessages.limit(1).get();
    if (existing.docs.isEmpty) {
      await _save(
          'bot',
          'Hi! I am the StudySpot assistant. Ask me about places, '
              'crowding, your study hours or study tips.');
    }
  }
}

// One line of the bot conversation.
class BotMessage {
  final String id;
  final String sender; // 'me' or 'bot'
  final String text;
  final DateTime? sentAt;

  BotMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.sentAt,
  });

  bool get isMine => sender == 'me';

  factory BotMessage.fromFirestore(String id, Map<String, dynamic> data) {
    DateTime? readTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      return null;
    }

    return BotMessage(
      id: id,
      sender: data['sender'] ?? 'bot',
      text: data['text'] ?? '',
      sentAt: readTime(data['sentAt']),
    );
  }
}
