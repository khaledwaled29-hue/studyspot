// PART 4 (Messaging)
// One chat message: senderId, text, sentAt, read.
// Saved in Firestore at: chats / {chatId} / messages / {messageId}

import 'package:cloud_firestore/cloud_firestore.dart';

class Message {
  final String id;
  final String senderId;
  final String text;
  final DateTime? sentAt;
  final bool read; // false = sent, true = read by the other student

  Message({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
    required this.read,
  });

  bool isMine(String myUserId) => senderId == myUserId;

  // Turns the Firestore document into a Message.
  factory Message.fromFirestore(String id, Map<String, dynamic> data) {
    DateTime? readTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      return null;
    }

    return Message(
      id: id,
      senderId: data['senderId'] ?? '',
      text: data['text'] ?? '',
      sentAt: readTime(data['sentAt']),
      read: data['read'] ?? false,
    );
  }
}
