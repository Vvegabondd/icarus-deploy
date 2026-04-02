import 'dart:async';

import 'package:flutter/material.dart';

import '../services/mongodb_service.dart';
import '../services/sos_alert_service.dart';

class RoutineAlertsScreen extends StatefulWidget {
  const RoutineAlertsScreen({Key? key}) : super(key: key);

  @override
  State<RoutineAlertsScreen> createState() => _RoutineAlertsScreenState();
}

class _RoutineAlertsScreenState extends State<RoutineAlertsScreen> {
  List<Map<String, dynamic>> _alerts = [];
  bool _isLoading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetchAlerts();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime _parseDate(dynamic value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _fetchAlerts() async {
    List<Map<String, dynamic>> alerts = [];

    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.alertsCollection;
        alerts = await collection.find({
          '\$or': [
            {'alert_type': 'routine_inactivity'},
            {'alert_type': 'sos_emergency'},
          ],
        }).toList();
      } catch (e) {
        print('MongoDB alerts fetch failed, trying relay. Error: $e');
      }
    }

    if (alerts.isEmpty) {
      try {
        alerts = await SosAlertService.fetchAlerts();
      } catch (e) {
        print('HTTP alerts fetch failed, using fallback. Error: $e');
      }
    }

    alerts.sort((left, right) => _parseDate(right['created_at']).compareTo(_parseDate(left['created_at'])));

    if (alerts.isEmpty) {
      alerts = [
        {
          '_id': 'demo_alert_1',
          'elder_id': 'senior_john',
          'message': 'No current routine or SOS alerts.',
          'status': 'resolved',
          'level': 'info',
          'alert_type': 'routine_inactivity',
          'inactivity_ratio': 0.0,
          'created_at': DateTime.now().toIso8601String(),
        },
      ];
    }

    if (mounted) {
      setState(() {
        _alerts = alerts;
        _isLoading = false;
      });
    }
  }

  Future<void> _updateAlertStatus(Map<String, dynamic> alert, String status) async {
    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.alertsCollection;
        await collection.updateOne(
          {'_id': alert['_id']},
          {
            '\$set': {
              'status': status,
              'updated_at': DateTime.now().toIso8601String(),
            }
          },
        );
      } catch (e) {
        print('Failed to update alert status in Mongo, trying relay. Error: $e');
      }
    }

    try {
      final alertId = (alert['_id'] ?? '').toString();
      if (alertId.isNotEmpty) {
        await SosAlertService.updateAlertStatus(alertId, status);
      }
    } catch (e) {
      // Ignore relay failures when Mongo succeeded.
      print('Relay status update failed: $e');
    }

    if (!mounted) return;
    setState(() {
      alert['status'] = status;
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'resolved':
        return Colors.green;
      case 'acknowledged':
        return Colors.blue;
      case 'escalated':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  String _countdownLabel(Map<String, dynamic> alert) {
    final status = (alert['status'] ?? '').toString();
    if (status == 'resolved') return 'Resolved';

    final created = _parseDate(alert['created_at']);
    final target = created.add(const Duration(minutes: 3));
    final diff = target.difference(DateTime.now());
    if (diff.isNegative) return 'Emergency escalation due';

    final minutes = diff.inMinutes;
    final seconds = diff.inSeconds % 60;
    return 'Escalates in ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Routine Alerts'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _fetchAlerts,
                child: ListView(
                  children: [
                    Text(
                      'Active monitoring alerts from the routine tracking service',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    ..._alerts.map((alert) {
                      final status = (alert['status'] ?? 'active').toString();
                      final level = (alert['level'] ?? 'caretaker').toString();
                      final alertType = (alert['alert_type'] ?? 'routine_inactivity').toString();
                      final ratioRaw = alert['inactivity_ratio'];
                      final ratio = ratioRaw is num ? (ratioRaw.toDouble() * 100).toStringAsFixed(1) : '0.0';
                      final canResolve = status != 'resolved';
                      final isSos = alertType == 'sos_emergency';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 3,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _statusColor(status).withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      status.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: _statusColor(status),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text('Level: $level', style: const TextStyle(fontSize: 13)),
                                  const SizedBox(width: 10),
                                  Text(
                                    isSos ? 'SOS' : 'ROUTINE',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isSos ? Colors.red : Colors.deepOrange,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    isSos ? 'SOS' : '$ratio%',
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                alert['message'] ?? 'Routine inactivity detected.',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 6),
                              Text('Elder: ${alert['elder_id'] ?? 'Unknown'}', style: const TextStyle(fontSize: 13)),
                              const SizedBox(height: 6),
                              if (isSos)
                                Text(
                                  'Location: ${alert['location']?['latitude'] ?? 'N/A'}, ${alert['location']?['longitude'] ?? 'N/A'}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              if (isSos)
                                const SizedBox(height: 6),
                              Text('Created: ${alert['created_at'] ?? 'Unknown'}', style: const TextStyle(fontSize: 13)),
                              const SizedBox(height: 6),
                              Text(
                                _countdownLabel(alert),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.deepOrange),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: canResolve ? () => _updateAlertStatus(alert, 'acknowledged') : null,
                                    icon: const Icon(Icons.check_circle_outline),
                                    label: const Text('Acknowledge'),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton.icon(
                                    onPressed: canResolve ? () => _updateAlertStatus(alert, 'resolved') : null,
                                    icon: const Icon(Icons.done_all),
                                    label: const Text('Resolve'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
      ),
    );
  }
}
