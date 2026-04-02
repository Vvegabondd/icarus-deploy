import 'dart:convert';
import 'package:http/http.dart' as http;

class ChatService {
  static const String baseUrl = 'http://127.0.0.1:8000';

  static Future<Map<String, dynamic>> sendMessage({
    required String senderId,
    String? recipientId,
    String? groupId,
    required String content,
    String messageType = 'text',
    String? audioUrl,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/messages'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'sender_id': senderId,
          'recipient_id': recipientId,
          'group_id': groupId,
          'content': content,
          'message_type': messageType,
          'audio_url': audioUrl,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to send message: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error sending message: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getMessages({
    required String senderId,
    String? otherId,
    String? groupId,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/chat/messages')
          .replace(queryParameters: {
        'sender_id': senderId,
        if (otherId != null) 'other_id': otherId,
        if (groupId != null) 'group_id': groupId,
      });

      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['messages'] ?? []);
      } else {
        throw Exception('Failed to fetch messages: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching messages: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getConversations(
    String userId,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/chat/conversations').replace(
              queryParameters: {'user_id': userId},
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['conversations'] ?? []);
      } else {
        throw Exception('Failed to fetch conversations: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching conversations: $e');
    }
  }

  static Future<Map<String, dynamic>> createGroup({
    required String groupName,
    required String createdBy,
    required List<String> members,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/groups'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'group_name': groupName,
          'created_by': createdBy,
          'members': members,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to create group: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error creating group: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getUserGroups(
    String userId,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/chat/groups').replace(
              queryParameters: {'user_id': userId},
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['groups'] ?? []);
      } else {
        throw Exception('Failed to fetch groups: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching groups: $e');
    }
  }

  static Future<Map<String, dynamic>> addGroupMember({
    required String groupId,
    required String userId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/groups/$groupId/members'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'user_id': userId}),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to add member: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error adding member: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getContacts({
    required String userId,
    String userType = 'elder',
  }) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/chat/contacts').replace(
              queryParameters: {
                'user_id': userId,
                'user_type': userType,
              },
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['contacts'] ?? []);
      } else {
        throw Exception('Failed to fetch contacts: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching contacts: $e');
    }
  }

  static Future<Map<String, dynamic>> broadcastMessage({
    required String caretakerId,
    required String message,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/broadcast'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'caretaker_id': caretakerId,
          'message': message,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to broadcast: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error broadcasting: $e');
    }
  }

  static Future<Map<String, dynamic>> markMessageRead(
    String messageId,
  ) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/chat/messages/$messageId'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to mark read: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error marking read: $e');
    }
  }
}
