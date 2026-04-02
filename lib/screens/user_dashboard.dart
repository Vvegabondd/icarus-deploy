import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mongo_dart/mongo_dart.dart' show ObjectId;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/mongodb_service.dart';
import '../services/sos_alert_service.dart';
import 'role_selection_screen.dart';
import 'chat_screen.dart';

class UserDashboard extends StatefulWidget {
  final String username;
  const UserDashboard({Key? key, required this.username}) : super(key: key);

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  List<Map<String, dynamic>> _reminders = [];
  bool _isLoading = true;
  bool _isSendingSos = false;
  final Set<String> _firedAlertKeys = <String>{};
  Timer? _alertTimer;
  int _currentTabIndex = 0;
  int _scoreWindowDays = 7;

  Map<String, dynamic> _normalizeReminder(Map<String, dynamic> reminder) {
    final updated = Map<String, dynamic>.from(reminder);
    updated['_id'] = (updated['_id'] ?? '').toString();
    updated['userId'] = (updated['userId'] ?? widget.username).toString();
    updated['taskTime'] = (updated['taskTime'] ?? '09:00').toString();
    updated['duration'] = (updated['duration'] ?? 'Daily').toString();
    updated['taskType'] = (updated['taskType'] ?? 'regular').toString();
    return updated;
  }

  @override
  void initState() {
    super.initState();
    _fetchReminders();
    _alertTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkDueAlerts();
    });
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    super.dispose();
  }

  String _fmtTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  TimeOfDay _parseTaskTime(String? value) {
    if (value == null || value.trim().isEmpty) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    final parts = value.split(':');
    if (parts.length != 2) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  DateTime? _tryParseDate(dynamic value) {
    final raw = (value ?? '').toString();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  DateTime _dayOnly(DateTime value) => DateTime(value.year, value.month, value.day);

  bool _isTaskActiveOnDate(Map<String, dynamic> task, DateTime targetDate) {
    final day = _dayOnly(targetDate);
    final assignedDate = _tryParseDate(task['assignedDate']);
    if (assignedDate != null && day.isBefore(_dayOnly(assignedDate))) {
      return false;
    }

    final start = _tryParseDate(task['startDate']);
    final end = _tryParseDate(task['endDate']);

    if (start != null && day.isBefore(_dayOnly(start))) {
      return false;
    }
    if (end != null && day.isAfter(_dayOnly(end))) {
      return false;
    }
    return true;
  }

  bool _isTaskActiveToday(Map<String, dynamic> task) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _isTaskActiveOnDate(task, today);
  }

  int _scoreForDate(DateTime date) {
    final dayTasks = _reminders.where((task) => _isTaskActiveOnDate(task, date)).toList();
    if (dayTasks.isEmpty) return 100;
    final completed = dayTasks.where((task) => task['isCompleted'] == true).length;
    return ((completed / dayTasks.length) * 100).round();
  }

  List<int> _scoreSeries(int days) {
    final today = _dayOnly(DateTime.now());
    return List.generate(days, (index) {
      final date = today.subtract(Duration(days: days - 1 - index));
      return _scoreForDate(date);
    });
  }

  Map<String, int> _todayStats() {
    final now = DateTime.now();
    final currentMinutes = now.hour * 60 + now.minute;
    final todaysTasks = _reminders.where(_isTaskActiveToday).toList();
    final total = todaysTasks.length;
    final completed = todaysTasks.where((t) => t['isCompleted'] == true).length;
    final pending = total - completed;
    final overdue = todaysTasks.where((task) {
      if (task['isCompleted'] == true) return false;
      final time = _parseTaskTime(task['taskTime']?.toString());
      final taskMinutes = time.hour * 60 + time.minute;
      return taskMinutes < currentMinutes;
    }).length;
    final score = total == 0 ? 100 : ((completed / total) * 100).round();
    final prescriptionTasks = todaysTasks.where((t) => (t['taskType'] ?? '') == 'prescription').length;

    return {
      'total': total,
      'completed': completed,
      'pending': pending,
      'overdue': overdue,
      'score': score,
      'prescription': prescriptionTasks,
    };
  }

  void _sortRemindersChronologically() {
    _reminders.sort((a, b) {
      final left = _parseTaskTime(a['taskTime']?.toString());
      final right = _parseTaskTime(b['taskTime']?.toString());
      final leftMinutes = left.hour * 60 + left.minute;
      final rightMinutes = right.hour * 60 + right.minute;
      return leftMinutes.compareTo(rightMinutes);
    });
  }

  Future<void> _showAddTaskDialog() async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    String selectedDuration = 'Daily';
    TimeOfDay selectedTime = const TimeOfDay(hour: 9, minute: 0);

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add New Task'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Task Title', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: descController,
                    decoration: const InputDecoration(labelText: 'Description (Optional)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedDuration,
                    decoration: const InputDecoration(labelText: 'Duration', border: OutlineInputBorder()),
                    items: ['Daily', 'Weekly', 'Monthly'].map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        selectedDuration = newValue;
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: selectedTime,
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedTime = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.access_time),
                      label: Text('Task Time: ${selectedTime.format(context)}'),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (titleController.text.trim().isEmpty) return;

                    final taskTime =
                        '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';
                    final newReminder = {
                      '_id': 'task${DateTime.now().millisecondsSinceEpoch}',
                      'userId': widget.username,
                      'title': titleController.text.trim(),
                      'description': descController.text.trim(),
                      'isCompleted': false,
                      'duration': selectedDuration,
                      'taskTime': taskTime,
                      'assignedBy': 'user',
                      'assignedDate': DateTime.now().toIso8601String(),
                    };

                    setState(() {
                      _reminders.add(newReminder);
                    });

                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('tasks_${widget.username}', jsonEncode(_reminders));

                    if (MongoDatabase.isConnected) {
                      try {
                        final collection = MongoDatabase.remindersCollection;
                        await collection.insert(newReminder);
                      } catch (e) {
                        print('DB insert failed, but saved locally: $e');
                      }
                    }

                    _generateDailyAlerts();
                    _checkDueAlerts();

                    if (mounted) {
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Add Task'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _generateDailyAlerts() {
    _sortRemindersChronologically();
  }

  void _checkDueAlerts() {
    if (!mounted || _reminders.isEmpty) return;

    final now = DateTime.now();
    for (final task in _reminders) {
      final taskTime = _parseTaskTime(task['taskTime']?.toString());
      final when = DateTime(now.year, now.month, now.day, taskTime.hour, taskTime.minute);
      final id = (task['_id'] ?? task['title'] ?? 'task').toString();
      final key = '${id}_${when.toIso8601String()}';
      if (_firedAlertKeys.contains(key)) continue;

      final diff = now.difference(when).inSeconds;
      if (diff >= 0 && diff < 60) {
        final title = (task['title'] ?? 'Task').toString();
        final isPrescription = (task['taskType'] ?? '').toString() == 'prescription';
        final message = isPrescription ? 'Prescription reminder: $title now.' : '$title now.';
        _firedAlertKeys.add(key);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  Future<void> _fetchReminders() async {
    List<Map<String, dynamic>> reminders = [];
    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.remindersCollection;
        reminders = await collection.find({'userId': widget.username}).toList();
      } catch (e) {
        print('MongoDB fetch failed, using local storage. Error: $e');
      }
    }

    if (reminders.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final tasksJson = prefs.getString('tasks_${widget.username}');
      if (tasksJson != null) {
        final tasksList = jsonDecode(tasksJson) as List;
        reminders = tasksList.map((e) => e as Map<String, dynamic>).toList();
      }
    }

    if (reminders.isEmpty) {
      reminders = [
        {
          '_id': 'task1',
          'userId': widget.username,
          'title': 'Take Blood Pressure Medication',
          'description': '1 tablet after breakfast',
          'isCompleted': false,
          'duration': 'Daily',
          'taskTime': '09:00',
        },
        {
          '_id': 'task2',
          'userId': widget.username,
          'title': 'Drink Water',
          'description': 'At least 1 glass',
          'isCompleted': true,
          'duration': 'Daily',
          'taskTime': '13:00',
        },
      ];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('tasks_${widget.username}', jsonEncode(reminders));
    }

    reminders = reminders.map(_normalizeReminder).toList();

    if (mounted) {
      setState(() {
        _reminders = reminders;
        _sortRemindersChronologically();
        _isLoading = false;
      });
    }
    _generateDailyAlerts();
    _checkDueAlerts();
  }

  Future<void> _toggleReminder(Map<String, dynamic> reminder, bool newValue) async {
    setState(() {
      reminder['isCompleted'] = newValue;
      _sortRemindersChronologically();
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tasks_${widget.username}', jsonEncode(_reminders));

    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.remindersCollection;
        await collection.updateOne(
          {'_id': reminder['_id']},
          {'\$set': {'isCompleted': newValue}},
        );
      } catch (e) {
        print('DB update failed, but keeping local change: $e');
      }
    }
  }

  Future<void> _sendSosAlert() async {
    if (_isSendingSos) return;

    setState(() {
      _isSendingSos = true;
    });

    final now = DateTime.now().toUtc();
    final coords = await getCurrentLocationCoordinates();

    try {
      if (MongoDatabase.isConnected) {
        final alertId = ObjectId();
        final alertPayload = {
          '_id': alertId,
          'elder_id': widget.username,
          'alert_type': 'sos_emergency',
          'message': 'SOS pressed by ${widget.username}. Immediate help required.',
          'status': 'active',
          'level': 'caretaker',
          'inactivity_ratio': 1.0,
          'location': {
            'latitude': coords?['latitude'],
            'longitude': coords?['longitude'],
            'accuracy': coords?['accuracy'],
          },
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
        };

        await MongoDatabase.alertsCollection.insert(alertPayload);

        final caretakerRunAt = now.add(const Duration(seconds: 60)).millisecondsSinceEpoch / 1000;
        final guardianRunAt = now.add(const Duration(seconds: 120)).millisecondsSinceEpoch / 1000;
        final emergencyRunAt = now.add(const Duration(seconds: 180)).millisecondsSinceEpoch / 1000;

        await MongoDatabase.alertEscalationJobsCollection.insertAll([
          {
            '_id': ObjectId(),
            'alert_id': alertId,
            'level': 'caretaker',
            'run_at': caretakerRunAt,
            'processed': false,
          },
          {
            '_id': ObjectId(),
            'alert_id': alertId,
            'level': 'guardian',
            'run_at': guardianRunAt,
            'processed': false,
          },
          {
            '_id': ObjectId(),
            'alert_id': alertId,
            'level': 'emergency',
            'run_at': emergencyRunAt,
            'processed': false,
            'emergency_payload': {
              'latitude': coords?['latitude'],
              'longitude': coords?['longitude'],
            },
          },
        ]);
      } else {
        await SosAlertService.sendSosAlert(
          elderId: widget.username,
          message: 'SOS pressed by ${widget.username}. Immediate help required.',
          location: {
            'latitude': coords?['latitude'],
            'longitude': coords?['longitude'],
            'accuracy': coords?['accuracy'],
          },
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SOS sent to caretaker. Escalation will trigger if no response.'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send SOS: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSendingSos = false;
        });
      }
    }
  }

  void _logout(BuildContext context) async {
    await AuthService.logout();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const RoleSelectionScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_currentTabIndex == 0 ? 'My Dashboard' : 'Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, size: 32),
            onPressed: () => _logout(context),
            tooltip: 'Logout',
          )
        ],
      ),
      body: _currentTabIndex == 0
          ? _buildTasksTab()
          : ChatScreen(
              userId: widget.username,
              userRole: 'elder',
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) {
          setState(() {
            _currentTabIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.task),
            label: 'Tasks',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.message),
            label: 'Messages',
          ),
        ],
      ),
      floatingActionButton: _currentTabIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _showAddTaskDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Task'),
            )
          : null,
    );
  }

  Widget _buildTasksTab() {
    final stats = _todayStats();
    final completionRate = (stats['score'] ?? 0) / 100;
    final scoreSeries = _scoreSeries(_scoreWindowDays);
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hello, ${widget.username}!',
            style: Theme.of(context).textTheme.displayMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isSendingSos
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sos),
              label: Text(_isSendingSos ? 'Sending SOS...' : 'Emergency SOS'),
              onPressed: _isSendingSos ? null : _sendSosAlert,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Your Daily Tasks:',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Today Dashboard  |  Score: ${stats['score']}/100',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: completionRate.clamp(0.0, 1.0),
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: Colors.grey.shade300,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Past Week'),
                        selected: _scoreWindowDays == 7,
                        onSelected: (_) {
                          setState(() {
                            _scoreWindowDays = 7;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Past Month'),
                        selected: _scoreWindowDays == 30,
                        onSelected: (_) {
                          setState(() {
                            _scoreWindowDays = 30;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 84,
                    child: ScoreTrendGraph(
                      scores: scoreSeries,
                      lineColor: Colors.indigo,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      Chip(label: Text('Total: ${stats['total']}')),
                      Chip(label: Text('Completed: ${stats['completed']}')),
                      Chip(label: Text('Pending: ${stats['pending']}')),
                      Chip(label: Text('Overdue: ${stats['overdue']}')),
                      Chip(label: Text('Prescription: ${stats['prescription']}')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _reminders.isEmpty
                    ? const Center(
                        child: Text(
                          'You have no tasks for today! Great job.',
                          style: TextStyle(fontSize: 20),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _reminders.length,
                        itemBuilder: (context, index) {
                          final reminder = _reminders[index];
                          final isCompleted = reminder['isCompleted'] ?? false;
                          final taskTime = _parseTaskTime(
                            reminder['taskTime']?.toString(),
                          );
                          return Card(
                            elevation: 3,
                            margin: const EdgeInsets.only(bottom: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            color: isCompleted
                                ? Colors.green.shade50
                                : Colors.white,
                            child: CheckboxListTile(
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              title: Text(
                                reminder['title'] ?? 'Task',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  decoration: isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color:
                                      isCompleted ? Colors.grey : Colors.black87,
                                ),
                              ),
                              subtitle:
                                  reminder['description'] != null &&
                                          reminder['description']
                                              .toString()
                                              .isNotEmpty
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              reminder['description'],
                                              style: const TextStyle(fontSize: 16),
                                            ),
                                            Text(
                                              'Time: ${taskTime.format(context)}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.deepOrange,
                                              ),
                                            ),
                                            Text(
                                              'Duration: ${reminder['duration'] ?? 'N/A'}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.blue,
                                              ),
                                            ),
                                            if (reminder['assignedBy'] == 'caretaker')
                                              const Text(
                                                'Assigned by Caretaker',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.green,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            if ((reminder['taskType'] ?? '') == 'prescription')
                                              const Text(
                                                'Prescription Task',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.teal,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                          ],
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Time: ${taskTime.format(context)}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.deepOrange,
                                              ),
                                            ),
                                            Text(
                                              'Duration: ${reminder['duration'] ?? 'N/A'}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.blue,
                                              ),
                                            ),
                                          ],
                                        ),
                              value: isCompleted,
                              activeColor: Colors.green,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (bool? newValue) {
                                if (newValue != null) {
                                  _toggleReminder(reminder, newValue);
                                }
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class ScoreTrendGraph extends StatelessWidget {
  final List<int> scores;
  final Color lineColor;

  const ScoreTrendGraph({
    Key? key,
    required this.scores,
    required this.lineColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.grey.shade100,
      ),
      child: CustomPaint(
        painter: _ScoreTrendPainter(scores: scores, lineColor: lineColor),
      ),
    );
  }
}

class _ScoreTrendPainter extends CustomPainter {
  final List<int> scores;
  final Color lineColor;

  _ScoreTrendPainter({required this.scores, required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    for (int i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (scores.isEmpty) return;

    final path = Path();
    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final dotPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;

    final stepX = scores.length == 1 ? 0.0 : size.width / (scores.length - 1);
    for (int i = 0; i < scores.length; i++) {
      final score = scores[i].clamp(0, 100);
      final x = stepX * i;
      final y = size.height - (score / 100.0) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 2.5, dotPaint);
    }

    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ScoreTrendPainter oldDelegate) {
    return oldDelegate.scores != scores || oldDelegate.lineColor != lineColor;
  }
}
