import 'package:flutter/material.dart';
import '../services/chat_service.dart';
import 'direct_message_screen.dart';

class ContactsScreen extends StatefulWidget {
  final String userId;
  final String userRole;

  const ContactsScreen({
    Key? key,
    required this.userId,
    required this.userRole,
  }) : super(key: key);

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  List<Map<String, dynamic>> contacts = [];
  bool _isLoading = true;
  List<String> _selectedContacts = [];
  bool _isBroadcastMode = false;
  final TextEditingController _broadcastController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadContacts();
    _isBroadcastMode = userRole == 'caretaker';
  }

  String get userRole => widget.userRole;

  Future<void> _loadContacts() async {
    try {
      final contactsList = await ChatService.getContacts(
        userId: widget.userId,
        userType: widget.userRole,
      );
      if (mounted) {
        setState(() {
          contacts = contactsList;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading contacts: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _toggleContactSelection(String contactId) {
    setState(() {
      if (_selectedContacts.contains(contactId)) {
        _selectedContacts.remove(contactId);
      } else {
        _selectedContacts.add(contactId);
      }
    });
  }

  Future<void> _sendBroadcast() async {
    if (_broadcastController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message cannot be empty')),
      );
      return;
    }

    try {
      await ChatService.broadcastMessage(
        caretakerId: widget.userId,
        message: _broadcastController.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Broadcast message sent to all users!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to broadcast: $e')),
      );
    }
  }

  void _startDirectChat(String contactId, String contactName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DirectMessageScreen(
          userId: widget.userId,
          contactId: contactId,
          contactName: contactName,
        ),
      ),
    ).then((_) => Navigator.pop(context));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isBroadcastMode ? 'Broadcast Message' : 'Select Contact'),
        leading: BackButton(
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_isBroadcastMode)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        const Text(
                          'Send a message to all users:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _broadcastController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Type your message...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _sendBroadcast,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Broadcast to All',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        const Divider(),
                        const Text(
                          'Or send individual messages:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: contacts.isEmpty
                      ? const Center(child: Text('No contacts available'))
                      : ListView.builder(
                          itemCount: contacts.length,
                          itemBuilder: (context, index) {
                            final contact = contacts[index];
                            final isSelected =
                                _selectedContacts.contains(contact['id']);

                            return Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: contact['status'] == 'online'
                                      ? Colors.green
                                      : Colors.grey,
                                  child: const Icon(
                                    Icons.person,
                                    color: Colors.white,
                                  ),
                                ),
                                title: Text(contact['name']),
                                subtitle: Text(
                                  '${contact['role']} • ${contact['status']}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: _isBroadcastMode
                                    ? Checkbox(
                                        value: isSelected,
                                        onChanged: (value) {
                                          _toggleContactSelection(
                                              contact['id']);
                                        },
                                      )
                                    : null,
                                onTap: _isBroadcastMode
                                    ? null
                                    : () => _startDirectChat(
                                          contact['id'],
                                          contact['name'],
                                        ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    _broadcastController.dispose();
    super.dispose();
  }
}
