import 'dart:convert';

import 'package:http/http.dart' as http;

class SosAlertService {
  static const String _baseUrl = 'http://127.0.0.1:8000';

  static Future<Map<String, dynamic>> sendSosAlert({
    required String elderId,
    required String message,
    Map<String, dynamic>? location,
  }) async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/alerts/sos'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'elder_id': elderId,
            'message': message,
            'location': location ?? {},
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('SOS relay failed with status ${response.statusCode}.');
  }

  static Future<List<Map<String, dynamic>>> fetchAlerts() async {
    final response = await http
        .get(Uri.parse('$_baseUrl/alerts'))
        .timeout(const Duration(seconds: 8));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final rows = (data['alerts'] as List<dynamic>? ?? const []);
      return rows.map((item) => item as Map<String, dynamic>).toList();
    }
    throw Exception('Alerts relay fetch failed with status ${response.statusCode}.');
  }

  static Future<void> updateAlertStatus(String alertId, String status) async {
    final response = await http
        .patch(
          Uri.parse('$_baseUrl/alerts/$alertId'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'status': status}),
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Alert status update failed with status ${response.statusCode}.');
    }
  }
}