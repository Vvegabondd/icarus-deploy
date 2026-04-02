import 'package:flutter/material.dart';
import 'dart:async';

import '../services/chat_service.dart';
import 'direct_message_screen.dart';
import 'group_chat_screen.dart';
import 'contacts_screen.dart';
import 'create_group_screen.dart';

class ChatScreen extends StatefulWidget {
  final String userId;
  final String userRole;

  const ChatScreen({
    Key? key,
    required this.userId,
    required this.userRole,
  }) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<Map<String, dynamic>> conversations = [];
  bool _isLoading = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadConversations();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadConversations();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadConversations() async {
    try {
      final convos = await ChatService.getConversations(widget.userId);
      if (mounted) {
        setState(() {
          conversations = convos;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading conversations: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _openConversation(Map<String, dynamic> conversation) {
    if (conversation['type'] == 'direct') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DirectMessageScreen(
            userId: widget.userId,
            contactId: conversation['id'],
            contactName: conversation['name'],
          ),
        ),
      ).then((_) => _loadConversations());
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GroupChatScreen(
            userId: widget.userId,
            groupId: conversation['id'],
            groupName: conversation['name'],
            members: List<String>.from(conversation['members'] ?? []),
          ),
        ),
      ).then((_) => _loadConversations());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ContactsScreen(
                  userId: widget.userId,
                  userRole: widget.userRole,
                ),
              ),
            ).then((_) => _loadConversations()),
            tooltip: 'New Chat',
          ),
          if (widget.userRole == 'caretaker')
            IconButton(
              icon: const Icon(Icons.group_add),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CreateGroupScreen(
                    userId: widget.userId,
                  ),
                ),
              ).then((_) => _loadConversations()),
              tooltip: 'New Group',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : conversations.isEmpty
              ? const Center(
                  child: Text(
                    'No conversations yet. Tap + to start chatting!',
                    style: TextStyle(fontSize: 18),
                  ),
                )
              : ListView.builder(
                  itemCount: conversations.length,
                  itemBuilder: (context, index) {
                    final convo = conversations[index];
                    final unreadCount = convo['unread_count'] as int? ?? 0;
                    final lastMsg = convo['last_message'] ?? 'No messages';
                    final displayName = convo['name'] ?? 'Chat';

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: convo['type'] == 'group'
                              ? Colors.blue
                              : Colors.orange,
                          child: Icon(
                            convo['type'] == 'group'
                                ? Icons.group
                                : Icons.person,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          displayName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          lastMsg,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                        trailing: unreadCount > 0
                            ? Badge(
                                label: Text('$unreadCount'),
                                backgroundColor: Colors.red,
                              )
                            : null,
                        onTap: () => _openConversation(convo),
                      ),
                    );
                  },
                ),
    );
  }
}
