// PART 4 (Messaging)
// A conversation between two students.
// Saved in Firestore at: chats / {chatId}

import 'package:cloud_firestore/cloud_firestore.dart';

class Chat {
  final String id;
  final List<String> participants; // the two userIds, always sorted
  final Map<String, String> names; // userId -> first name, for the list row
  final String? lastMessage; // shown in the chats list
  final DateTime? lastMessageAt;
  final Map<String, bool> hasUnread; // userId -> true if new messages waiting

  Chat({
    required this.id,
    required this.participants,
    required this.names,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.hasUnread,
  });

  // The chat id is made from the two user ids, so the same pair of
  // students always finds the same chat ("getOrCreate" in the repository).
  static String idFor(String userIdA, String userIdB) {
    final pair = [userIdA, userIdB]..sort();
    return pair.join('_');
  }

  // The other student in this chat.
  String otherUserId(String myUserId) {
    return participants.firstWhere(
      (userId) => userId != myUserId,
      orElse: () => myUserId,
    );
  }

  // The other student's first name (from the copy saved in the chat).
  String otherName(String myUserId) {
    final other = otherUserId(myUserId);
    return names[other] ?? 'Student';
  }

  bool isUnread(String myUserId) => hasUnread[myUserId] ?? false;

  // Turns the Firestore document into a Chat.
  factory Chat.fromFirestore(String id, Map<String, dynamic> data) {
    DateTime? readTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      return null;
    }

    final rawNames = data['names'];
    final names = <String, String>{};
    if (rawNames is Map) {
      rawNames.forEach((key, value) {
        names[key.toString()] = value.toString();
      });
    }

    final rawUnread = data['hasUnread'];
    final unread = <String, bool>{};
    if (rawUnread is Map) {
      rawUnread.forEach((key, value) {
        unread[key.toString()] = value == true;
      });
    }

    return Chat(
      id: id,
      participants: ((data['participants'] ?? []) as List)
          .map((userId) => userId.toString())
          .toList(),
      names: names,
      lastMessage: data['lastMessage'],
      lastMessageAt: readTime(data['lastMessageAt']),
      hasUnread: unread,
    );
  }
}
