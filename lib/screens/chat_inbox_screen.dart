import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../models/chat_room_model.dart';
import '../services/chat_service.dart';
import 'chat_screen.dart';

class ChatInboxScreen extends StatefulWidget {
  const ChatInboxScreen({
    super.key,
    required this.isOwner,
  });

  final bool isOwner;

  @override
  State<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends State<ChatInboxScreen> {
  final ChatService _chatService = ChatService();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _roomsStream;

  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _gold = Color(0xFFE7C46A);

  @override
  void initState() {
    super.initState();
    _roomsStream = _chatService.watchChatRooms(isOwner: widget.isOwner);
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return '';
    final local = dateTime.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${local.month}/${local.day} $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final uid = _chatService.currentUserId;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F5FA),
      appBar: AppBar(
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        title: Text(widget.isOwner ? 'Customer Chats' : 'My Chats'),
      ),
      body: uid == null
          ? const Center(child: Text('Please log in to view your chats.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _roomsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load chats: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final rooms = (snapshot.data?.docs ?? [])
                    .map(ChatRoomModel.fromFirestore)
                    .where(
                        (room) => room.customerId == uid || room.ownerId == uid)
                    .toList()
                  ..sort((first, second) => (second.lastMessageAt ??
                              DateTime.fromMillisecondsSinceEpoch(0))
                          .compareTo(
                        first.lastMessageAt ??
                            DateTime.fromMillisecondsSinceEpoch(0),
                      ));
                final unreadTotal = rooms.fold<int>(
                  0,
                  (total, room) => total + room.unreadCountFor(uid),
                );

                if (rooms.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.forum_outlined,
                            color: _deepPurple,
                            size: 52,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.isOwner
                                ? 'No customer conversations yet'
                                : 'No conversations yet',
                            style: const TextStyle(
                              color: _deepPurple,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.isOwner
                                ? 'Chats started from customer bookings will appear here.'
                                : 'Open a booking and choose Chat with Owner to start a conversation.',
                            style: const TextStyle(color: Colors.black54),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Column(
                      children: [
                        if (unreadTotal > 0)
                          Container(
                            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF8E7),
                              border: Border.all(
                                color: _gold.withValues(alpha: .6),
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.mark_chat_unread_rounded,
                                  color: _deepPurple,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '$unreadTotal unread message${unreadTotal == 1 ? '' : 's'}',
                                    style: const TextStyle(
                                      color: _deepPurple,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: rooms.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final room = rooms[index];
                              final unread = room.unreadCountFor(uid);
                              final peerName = widget.isOwner
                                  ? room.customerName
                                  : 'Hall Owner';
                              final subtitle = room.lastMessage.isEmpty
                                  ? 'No messages yet'
                                  : room.lastMessage;

                              return Card(
                                elevation: 0,
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  side: const BorderSide(
                                    color: Color(0xFFE9E0F0),
                                  ),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFFF1EAF8),
                                    foregroundColor: _deepPurple,
                                    child: Icon(
                                      widget.isOwner
                                          ? Icons.person_rounded
                                          : Icons.business_rounded,
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          peerName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _deepPurple,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (unread > 0)
                                        Container(
                                          constraints: const BoxConstraints(
                                            minWidth: 23,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 4,
                                          ),
                                          decoration: const BoxDecoration(
                                            color: _deepPurple,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Text(
                                            unread > 99 ? '99+' : '$unread',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: _gold,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          room.hallName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: Text(
                                    _formatTime(room.lastMessageAt),
                                    style: const TextStyle(
                                      color: Colors.black54,
                                      fontSize: 10,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => ChatScreen(
                                          chatId: room.id,
                                          hallName: room.hallName,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
