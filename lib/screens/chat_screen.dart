// PART 4 (Messaging)
// One conversation: messages + text box + send button. Figure 5.10 in the report.

import 'package:flutter/material.dart';

import '../models/chat.dart';
import '../models/message.dart';
import '../repositories/chat_repository.dart';

// One conversation with another student.
// My messages are blue on the right; the other student's are grey on the
// left. A "read" message from me shows a small double tick (FR 11).
class ChatScreen extends StatefulWidget {
  final String otherUserId;
  final String? placeId; // to learn the name when the chat is brand new

  const ChatScreen({
    super.key,
    required this.otherUserId,
    this.placeId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final repository = ChatRepository();
  final controller = TextEditingController();
  final listController = ScrollController();
  bool isSending = false;

  // The streams may only start after the chat document exists: the rules
  // refuse reading a chat I am not listed in, and a missing document would
  // kill the listener instead of waiting (permission-denied).
  bool isChatReady = false;

  @override
  void initState() {
    super.initState();
    _openChat();
  }

  Future<void> _openChat() async {
    try {
      // Creates the chat if this is the first message between us.
      await repository.getOrCreateChat(
        widget.otherUserId,
        placeId: widget.placeId ?? '',
      );
      // I opened the chat -> everything is read now.
      await repository.markAsRead(widget.otherUserId);
    } finally {
      if (mounted) setState(() => isChatReady = true);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    listController.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty || isSending) return;

    controller.clear();
    setState(() => isSending = true);
    try {
      await repository.sendMessage(widget.otherUserId, text);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send. Please try again.')),
        );
        controller.text = text; // give the text back so it is not lost
      }
    }
    if (mounted) setState(() => isSending = false);
  }

  // Keeps the list at the bottom when a new message arrives.
  void jumpToBottom() {
    if (!listController.hasClients) return;
    listController.jumpTo(listController.position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final myUserId = repository.myUserId;

    // Show a loader until the chat document exists and can be read.
    if (!isChatReady) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return StreamBuilder<Chat>(
      stream: repository.watchChat(widget.otherUserId),
      builder: (context, chatSnapshot) {
        final otherName = chatSnapshot.data?.otherName(myUserId) ?? 'Student';

        return Scaffold(
          appBar: AppBar(
            title: Text(otherName),
          ),
          body: Column(
            children: [
              // The messages
              Expanded(
                child: StreamBuilder<List<Message>>(
                  stream: repository.watchMessages(widget.otherUserId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final messages = snapshot.data ?? [];

                    // Jump down after the list is drawn.
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => jumpToBottom());

                    if (messages.isEmpty) {
                      return const Center(
                        child: Text(
                          'Say hi and study together!',
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }

                    return ListView.builder(
                      controller: listController,
                      padding: const EdgeInsets.all(12),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        return _MessageBubble(
                          message: message,
                          isMine: message.isMine(myUserId),
                        );
                      },
                    );
                  },
                ),
              ),
              // The text box
              _InputBar(
                controller: controller,
                isSending: isSending,
                onSend: send,
              ),
            ],
          ),
        );
      },
    );
  }
}

// One message: blue (mine, right) or grey (theirs, left) + time and ticks.
class _MessageBubble extends StatelessWidget {
  final Message message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    final time = message.sentAt == null
        ? ''
        : '${message.sentAt!.hour.toString().padLeft(2, '0')}:'
            '${message.sentAt!.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: isMine ? Colors.blue : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: TextStyle(color: isMine ? Colors.white : Colors.black87),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 10,
                    color: isMine ? Colors.white70 : Colors.grey,
                  ),
                ),
                // Double tick when the other student read my message.
                if (isMine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    message.read ? Icons.done_all : Icons.done,
                    size: 14,
                    color: message.read ? Colors.cyanAccent : Colors.white70,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// The bottom bar: text field + send button.
class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isSending;
  final Future<void> Function() onSend;

  const _InputBar({
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              icon: isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              onPressed: isSending ? null : () => onSend(),
            ),
          ],
        ),
      ),
    );
  }
}
