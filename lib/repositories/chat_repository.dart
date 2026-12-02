// PART 4 (Messaging)
// Start a chat, send messages, read messages live, mark as read.
// Respect the setting chatMessages = false -> no chat notifications.
//
// How a chat is found: the id is "userIdA_userIdB" with the ids sorted,
// so the same two students always land in the same chat, on any device.
// The chat document saves a copy of both first names, because the Firestore
// rules do not allow reading another student's profile (privacy, FR 10).

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat.dart';
import '../models/message.dart';

class ChatRepository {
  final auth = FirebaseAuth.instance;
  final database = FirebaseFirestore.instance;

  String get myUserId => auth.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get chatsCollection =>
      database.collection('chats');

  DocumentReference<Map<String, dynamic>> _chatDocument(String otherUserId) {
    return chatsCollection.doc(Chat.idFor(myUserId, otherUserId));
  }

  // My first name, for the "names" copy inside the chat document.
  Future<String> _myFirstName() async {
    final snapshot = await database.collection('users').doc(myUserId).get();
    return (snapshot.data()?['firstName'] ?? 'Student') as String;
  }

  // The other student's first name, taken from their own check-in
  // (check-ins save a copy of the name; profiles are private).
  // Single-field query only: two equality filters would need a composite
  // index, and we promised zero index setup.
  Future<String> _firstNameOf(String otherUserId, String placeId) async {
    final query = await database
        .collection('checkIns')
        .where('userId', isEqualTo: otherUserId)
        .get();

    for (final doc in query.docs) {
      if (doc.data()['placeId'] != placeId) continue;
      final name = doc.data()['firstName'];
      if (name is String && name.isNotEmpty) return name;
    }
    return 'Student';
  }

  // Gives the chat with one student, and again every time it changes.
  Stream<Chat> watchChat(String otherUserId) {
    final document = _chatDocument(otherUserId);
    return document.snapshots().map((snapshot) {
      return Chat.fromFirestore(snapshot.id, snapshot.data() ?? {});
    });
  }

  // All my chats, newest first, for the chats list.
  Stream<List<Chat>> watchMyChats() {
    return chatsCollection
        .where('participants', arrayContains: myUserId)
        .snapshots()
        .map((snapshot) {
      final chats = snapshot.docs
          .map((doc) => Chat.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => (b.lastMessageAt ?? DateTime(2000))
            .compareTo(a.lastMessageAt ?? DateTime(2000)));
      return chats;
    });
  }

  // The messages of one chat, oldest first, live.
  Stream<List<Message>> watchMessages(String otherUserId) {
    return _chatDocument(otherUserId)
        .collection('messages')
        .orderBy('sentAt', descending: false)
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Message.fromFirestore(doc.id, doc.data()))
            .toList());
  }

  // Opens (or creates) the chat with a student I meet at a place, then
  // returns its id. The other name is needed only when creating.
  // Reading is done with a query (not document.get) because the rules only
  // allow reading chats I take part in, and a direct get of a missing
  // document would be refused instead of returning "not exists".
  Future<String> getOrCreateChat(String otherUserId,
      {String placeId = ''}) async {
    final chatId = Chat.idFor(myUserId, otherUserId);
    final document = chatsCollection.doc(chatId);

    final existing = await chatsCollection
        .where('participants', arrayContains: myUserId)
        .get();
    final mine = existing.docs.where((doc) => doc.id == chatId).toList();

    if (mine.isEmpty) {
      final myName = await _myFirstName();
      String otherName = 'Student';
      if (placeId.isNotEmpty) {
        otherName = await _firstNameOf(otherUserId, placeId);
      }

      await document.set({
        'participants': [myUserId, otherUserId],
        'names': {
          myUserId: myName,
          otherUserId: otherName,
        },
        'lastMessage': null,
        'lastMessageAt': null,
        'hasUnread': {myUserId: false, otherUserId: false},
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return chatId;
  }

  // FR 11: send a message. The chat document keeps a small copy of the
  // conversation (last message + unread flag) so the list screen does not
  // have to read every message of every chat.
  Future<void> sendMessage(String otherUserId, String text) async {
    if (text.trim().isEmpty) return;
    final trimmed = text.trim();

    final chatId = await getOrCreateChat(otherUserId);
    final chatDocument = chatsCollection.doc(chatId);

    await chatDocument.collection('messages').add({
      'senderId': myUserId,
      'text': trimmed,
      'sentAt': FieldValue.serverTimestamp(),
      'read': false,
    });

    await chatDocument.set({
      'lastMessage': trimmed,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'hasUnread': {otherUserId: true, myUserId: false},
    }, SetOptions(merge: true));
  }

  // Called when I open a chat: the messages are now read (read receipts).
  // The set() runs first so the chat exists even if it was somehow missing.
  Future<void> markAsRead(String otherUserId) async {
    final chatId = await getOrCreateChat(otherUserId);
    final chatDocument = chatsCollection.doc(chatId);

    await chatDocument.set({
      'hasUnread': {myUserId: false},
    }, SetOptions(merge: true));

    // Mark every unread message from the other student as read.
    // Read all messages and filter here: two-field queries would need a
    // composite index, and 200 messages per chat is a small read.
    final all = await chatDocument
        .collection('messages')
        .orderBy('sentAt', descending: false)
        .limit(200)
        .get();

    final batch = database.batch();
    for (final doc in all.docs) {
      final data = doc.data();
      final isTheirs = data['senderId'] == otherUserId;
      final isUnread = data['read'] != true;
      if (isTheirs && isUnread) {
        batch.update(doc.reference, {'read': true});
      }
    }
    await batch.commit();
  }
}
