import 'dart:async';
import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../models/chat_message_model.dart';
import '../models/chat_room_model.dart';
import '../services/chat_service.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.chatId,
    required this.hallName,
  });

  final String chatId;
  final String hallName;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocusNode = FocusNode();

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _roomStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _messagesStream;
  late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>>
      _messagesSubscription;

  String? _lastIncomingMessageId;
  bool _isSending = false;
  bool _isMarkingRead = false;
  bool _pendingRead = false;

  @override
  void initState() {
    super.initState();
    _roomStream = _chatService.watchChatRoom(widget.chatId);
    _messagesStream =
        _chatService.watchMessages(widget.chatId).asBroadcastStream();
    _messagesSubscription = _messagesStream.listen(
      _onMessagesChanged,
      onError: (Object error, StackTrace stackTrace) {
        developer.log(
          'Could not listen to chat messages.',
          name: 'ChatScreen',
          error: error,
          stackTrace: stackTrace,
        );
      },
    );
  }

  @override
  void dispose() {
    _messagesSubscription.cancel();
    _messageController.dispose();
    _messageFocusNode.dispose();
    super.dispose();
  }

  void _onMessagesChanged(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final uid = _chatService.currentUserId;
    if (uid == null) return;

    String? newestIncomingId;
    for (final document in snapshot.docs) {
      if (document.data()['recipientId'] == uid) {
        newestIncomingId = document.id;
        break;
      }
    }

    if (newestIncomingId != null &&
        newestIncomingId != _lastIncomingMessageId) {
      _lastIncomingMessageId = newestIncomingId;
      unawaited(_markChatRead());
    }
  }

  Future<void> _markChatRead() async {
    if (_isMarkingRead) {
      _pendingRead = true;
      return;
    }

    _isMarkingRead = true;
    try {
      do {
        _pendingRead = false;
        await _chatService.markChatRead(widget.chatId);
      } while (_pendingRead);
    } catch (error, stackTrace) {
      developer.log(
        'Could not mark chat messages as read.',
        name: 'ChatScreen',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        _showMessage(
          'Could not update the chat read status. Please try again.',
          isError: true,
        );
      }
    } finally {
      _isMarkingRead = false;
    }
  }

  Future<void> _sendMessage() async {
    if (_isSending) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSending = true);
    try {
      await _chatService.sendMessage(chatId: widget.chatId, text: text);
      _messageController.clear();
      _messageFocusNode.requestFocus();
    } catch (error) {
      if (mounted) {
        _showMessage(
          error.toString().replaceFirst('Bad state: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red.shade700 : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return 'Sending...';
    final local = dateTime.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${local.month}/${local.day} $hour:$minute $period';
  }

  Widget _buildMessage(
    ChatMessageModel message,
    ChatRoomModel room,
    String uid,
  ) {
    final isMine = message.senderId == uid;
    final messageDate = message.createdAt;
    final myReadAt = room.lastReadAtFor(uid);
    final otherReadAt = room.lastReadAtForOther(uid);
    final isUnread = !isMine &&
        messageDate != null &&
        (myReadAt == null || messageDate.isAfter(myReadAt));
    final isSeen = isMine &&
        messageDate != null &&
        otherReadAt != null &&
        !otherReadAt.isBefore(messageDate);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 12),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: isMine ? const Color(0xFF542080) : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(17),
              topRight: const Radius.circular(17),
              bottomLeft: Radius.circular(isMine ? 17 : 5),
              bottomRight: Radius.circular(isMine ? 5 : 17),
            ),
            border: isMine ? null : Border.all(color: const Color(0xFFE9E0F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2D084B).withValues(alpha: .05),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment:
                isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                message.senderName,
                style: TextStyle(
                  color: isMine ? const Color(0xFFE7C46A) : AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message.text,
                style: TextStyle(
                  color: isMine ? Colors.white : const Color(0xFF30233B),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(messageDate),
                    style: TextStyle(
                      color: isMine ? Colors.white70 : Colors.black54,
                      fontSize: 10,
                    ),
                  ),
                  if (isMine || isUnread) ...[
                    const SizedBox(width: 8),
                    Text(
                      isMine ? (isSeen ? 'Seen' : 'Sent') : 'Unread',
                      style: TextStyle(
                        color: isMine
                            ? const Color(0xFFE7C46A)
                            : AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE9E0F0))),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                focusNode: _messageFocusNode,
                minLines: 1,
                maxLines: 4,
                maxLength: 4000,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: 'Write a message...',
                  counterText: '',
                  filled: true,
                  fillColor: const Color(0xFFF8F5FA),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            SizedBox(
              height: 48,
              width: 48,
              child: IconButton.filled(
                tooltip: 'Send message',
                onPressed: _isSending ? null : _sendMessage,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF542080),
                  foregroundColor: const Color(0xFFE7C46A),
                  disabledBackgroundColor:
                      const Color(0xFF542080).withValues(alpha: .5),
                ),
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFFE7C46A),
                        ),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(
    ChatRoomModel room,
    String uid,
  ) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _messagesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load messages: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final messages = snapshot.data?.docs ?? [];
        if (messages.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Start the conversation with a message.',
                style: TextStyle(color: Colors.black54),
              ),
            ),
          );
        }

        return ListView.builder(
          reverse: true,
          padding: const EdgeInsets.symmetric(vertical: 14),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final message = ChatMessageModel.fromFirestore(messages[index]);
            return _buildMessage(message, room, uid);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = _chatService.currentUserId;
    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view this chat.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F5FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2D084B),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.hallName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const Text(
              'Booking conversation',
              style: TextStyle(fontSize: 11, color: Color(0xFFE7C46A)),
            ),
          ],
        ),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _roomStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not open this chat: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.data!.exists) {
            return const Center(
                child: Text('This chat is no longer available.'));
          }

          final room = ChatRoomModel.fromFirestore(snapshot.data!);
          if (uid != room.customerId && uid != room.ownerId) {
            return const Center(
              child: Text('You are not a participant in this chat.'),
            );
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    children: [
                      Expanded(child: _buildMessages(room, uid)),
                      _buildComposer(),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
