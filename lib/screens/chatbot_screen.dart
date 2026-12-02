// PART 4 (Messaging) - Chatbot
// Chat with the StudySpot assistant, opened from the chats screen.

import 'package:flutter/material.dart';

import '../repositories/chatbot_repository.dart';

// The StudySpot assistant: same chat look as a normal conversation,
// but the answers come from ChatbotRepository.
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final repository = ChatbotRepository();
  final controller = TextEditingController();
  final listController = ScrollController();
  bool isThinking = false;

  @override
  void initState() {
    super.initState();
    // Say hi the first time the student opens the assistant.
    repository.greetIfEmpty();
  }

  @override
  void dispose() {
    controller.dispose();
    listController.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty || isThinking) return;

    controller.clear();
    setState(() => isThinking = true);
    try {
      await repository.send(text);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send. Please try again.')),
        );
        controller.text = text; // give the text back so it is not lost
      }
    }
    if (mounted) setState(() => isThinking = false);
  }

  void jumpToBottom() {
    if (!listController.hasClients) return;
    listController.jumpTo(listController.position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('StudySpot Assistant'),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<BotMessage>>(
              stream: repository.watchMyBotMessages(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = snapshot.data ?? [];

                WidgetsBinding.instance
                    .addPostFrameCallback((_) => jumpToBottom());

                if (messages.isEmpty) {
                  return const Center(
                    child: Text(
                      'Ask me anything about studying!',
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
                    return _BotBubble(message: message);
                  },
                );
              },
            ),
          ),
          if (isThinking)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                'Assistant is typing...',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          _InputBar(
            controller: controller,
            isBusy: isThinking,
            onSend: send,
          ),
        ],
      ),
    );
  }
}

// One bot message: blue (mine, right) or grey (bot, left).
class _BotBubble extends StatelessWidget {
  final BotMessage message;

  const _BotBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;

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
            if (message.sentAt != null) ...[
              const SizedBox(height: 2),
              Text(
                '${message.sentAt!.hour.toString().padLeft(2, '0')}:'
                '${message.sentAt!.minute.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontSize: 10,
                  color: isMine ? Colors.white70 : Colors.grey,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// The bottom bar: text field + send button (same look as ChatScreen).
class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isBusy;
  final Future<void> Function() onSend;

  const _InputBar({
    required this.controller,
    required this.isBusy,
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
                  hintText: 'Ask the assistant...',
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
              icon: isBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              onPressed: isBusy ? null : () => onSend(),
            ),
          ],
        ),
      ),
    );
  }
}
