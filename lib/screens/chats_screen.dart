// PART 4 (Messaging)
// List of conversations with unread badges. Figure 5.10 in the report.

import 'package:flutter/material.dart';

import '../models/chat.dart';
import '../repositories/chat_repository.dart';
import 'chat_screen.dart';
import 'chatbot_screen.dart';

// The Chats tab: my conversations + the StudySpot assistant.
class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = ChatRepository();

    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: StreamBuilder<List<Chat>>(
        stream: repository.watchMyChats(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final chats = snapshot.data ?? [];

          return ListView(
            children: [
              // The assistant is always on top.
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: Icon(Icons.smart_toy, color: Colors.white),
                ),
                title: const Text('StudySpot Assistant'),
                subtitle:
                    const Text('Ask about places, crowding or study tips'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const ChatbotScreen()),
                  );
                },
              ),
              const Divider(height: 1),

              if (chats.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(Icons.chat_bubble_outline,
                          size: 56, color: Colors.grey),
                      SizedBox(height: 12),
                      Text(
                        'No chats yet.\nOpen a place and say hi to a student there!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                )
              else
                ...chats.map((chat) => _ChatRow(chat: chat)),
            ],
          );
        },
      ),
    );
  }
}

// One conversation in the list: name, last message, unread badge.
class _ChatRow extends StatelessWidget {
  final Chat chat;

  const _ChatRow({required this.chat});

  @override
  Widget build(BuildContext context) {
    final repository = ChatRepository();
    final myUserId = repository.myUserId;
    final otherName = chat.otherName(myUserId);
    final isUnread = chat.isUnread(myUserId);

    return ListTile(
      leading:
          CircleAvatar(child: Text(otherName.isEmpty ? '?' : otherName[0])),
      title: Text(
        otherName,
        style: isUnread ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
      subtitle: Text(
        chat.lastMessage ?? 'Say hi!',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: isUnread ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
      trailing: isUnread
          ? Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.blue,
                shape: BoxShape.circle,
              ),
              child: const Text(
                '1',
                style: TextStyle(color: Colors.white, fontSize: 11),
              ),
            )
          : chat.lastMessageAt == null
              ? null
              : Text(
                  _timeText(chat.lastMessageAt!),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              otherUserId: chat.otherUserId(myUserId),
              // Chats from the list already exist, so no place is needed.
            ),
          ),
        );
      },
    );
  }

  // Example: "14:05" today, "Yesterday", or "12 Nov".
  String _timeText(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inDays == 0) {
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }
    if (difference.inDays == 1) return 'Yesterday';
    return '${time.day} ${_monthName(time.month)}';
  }

  String _monthName(int month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[month - 1];
  }
}
