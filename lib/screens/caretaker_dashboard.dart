import 'package:flutter/material.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../services/auth_service.dart';
import '../services/mongodb_service.dart';
import 'disease_prediction_screen.dart';
import 'routine_alerts_screen.dart';
import 'role_selection_screen.dart';
import '../services/sos_alert_service.dart';
import 'chat_screen.dart';

class CaretakerDashboard extends StatefulWidget {
  final String username;
  const CaretakerDashboard({Key? key, required this.username}) : super(key: key);

  @override
  State<CaretakerDashboard> createState() => _CaretakerDashboardState();
}

class _CaretakerDashboardState extends State<CaretakerDashboard> {
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  int _activeAlertCount = 0;
  Timer? _pollTimer;
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
    _fetchActiveAlerts();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _fetchActiveAlerts();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchUsers() async {
    List<Map<String, dynamic>> users = [];
    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.usersCollection;
        users = await collection.find().toList();
      } catch (e) {
        print("MongoDB fetch failed, using dummy users. Error: $e");
      }
    }

    if (users.isEmpty) {
      // Fallback for hackathon testing without a DB connection
      users = [
        {'_id': 'dummy1', 'username': 'senior_john', 'name': 'John Doe'},
        {'_id': 'dummy2', 'username': 'senior_mary', 'name': 'Mary Smith'},
      ];
    }

    if (mounted) {
      setState(() {
         _users = users;
         _isLoading = false;
      });
    }
  }

  Future<void> _fetchActiveAlerts() async {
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
        print('MongoDB active alert fetch failed, using relay. Error: $e');
      }
    }

    if (alerts.isEmpty) {
      try {
        alerts = await SosAlertService.fetchAlerts();
      } catch (e) {
        print('Relay alert fetch failed. Error: $e');
      }
    }

    final activeCount = alerts.where((alert) {
      final status = (alert['status'] ?? '').toString();
      final type = (alert['alert_type'] ?? '').toString();
      return type == 'sos_emergency' && status != 'resolved';
    }).length;

    if (mounted) {
      setState(() {
        _activeAlertCount = activeCount;
      });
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
        title: Text(_currentTabIndex == 0 ? 'Caretaker: ${widget.username}' : 'Messages'),
        actions: [
          if (_currentTabIndex == 0) ...[
            IconButton(
              icon: const Icon(Icons.notifications_active, size: 30),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RoutineAlertsScreen(),
                  ),
                );
              },
              tooltip: 'Routine Alerts',
            ),
            IconButton(
              icon: const Icon(Icons.analytics, size: 30),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const DiseasePredictionScreen(),
                  ),
                );
              },
              tooltip: 'Disease Prediction',
            ),
            Stack(
              alignment: Alignment.topRight,
              children: [
                IconButton(
                  icon: const Icon(Icons.emergency, size: 30),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const RoutineAlertsScreen(),
                      ),
                    );
                  },
                  tooltip: 'Active SOS Alerts',
                ),
                if (_activeAlertCount > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$_activeAlertCount',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          IconButton(icon: const Icon(Icons.logout, size: 32), onPressed: () => _logout(context), tooltip: 'Logout',)
        ],
      ),
      body: _currentTabIndex == 0
          ? _buildUsersTab()
          : ChatScreen(
              userId: widget.username,
              userRole: 'caretaker',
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
            icon: Icon(Icons.people),
            label: 'Users',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.message),
            label: 'Messages',
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTab() {
    return _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _users.isEmpty
          ? const Center(child: Text('No users found in database.', style: TextStyle(fontSize: 24)))
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.indigo.shade200),
                  ),
                  child: const Text(
                    'Use the analytics icon in the top bar to open Disease Prediction.',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                if (_activeAlertCount > 0)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      'SOS alert detected: $_activeAlertCount active emergency notification(s) need attention.',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _users.length,
                    itemBuilder: (context, index) {
                      final user = _users[index];
                      final username = user['username'] ?? 'Unknown User';
                      return Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Column(
                            children: [
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                title: Text(username, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                                subtitle: const Text('Open user tasks and health actions'),
                                trailing: const Icon(Icons.arrow_forward_ios, size: 24),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => UserDetailScreen(userData: user),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => UserDetailScreen(
                                              userData: user,
                                              openPrescriptionAfterLoad: true,
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.medication),
                                      label: const Text('Prescriptions'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
  }
}

class UserDetailScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final bool openPrescriptionAfterLoad;

  const UserDetailScreen({
    Key? key,
    required this.userData,
    this.openPrescriptionAfterLoad = false,
  }) : super(key: key);

  @override
  State<UserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
  List<Map<String, dynamic>> _reminders = [];
  List<Map<String, dynamic>> _alerts = [];
  bool _isLoading = true;
  bool _openedPrescriptionOnce = false;
  int _scoreWindowDays = 7;
  final ScrollController _detailScrollController = ScrollController();

  Map<String, dynamic> _normalizeReminder(Map<String, dynamic> reminder) {
    final normalized = Map<String, dynamic>.from(reminder);
    normalized['_id'] = (normalized['_id'] ?? '').toString();
    normalized['userId'] = (normalized['userId'] ?? widget.userData['username']).toString();
    normalized['taskTime'] = (normalized['taskTime'] ?? '09:00').toString();
    normalized['duration'] = (normalized['duration'] ?? 'Daily').toString();
    normalized['taskType'] = (normalized['taskType'] ?? 'regular').toString();
    return normalized;
  }

  List<Map<String, dynamic>> _localSerializableReminders() {
    return _reminders.map(_normalizeReminder).toList();
  }

  List<Map<String, dynamic>> get _prescriptionTasks {
    return _reminders
        .where((r) => (r['taskType'] ?? '').toString() == 'prescription')
        .toList();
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

  @override
  void initState() {
    super.initState();
    _fetchDetailData();
  }

  @override
  void dispose() {
    _detailScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchDetailData() async {
    List<Map<String, dynamic>> reminders = [];
    List<Map<String, dynamic>> alerts = [];
    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.remindersCollection;
        reminders = await collection.find({'userId': widget.userData['username']}).toList();
      } catch (e) {
        print("MongoDB fetch failed, using local storage. Error: $e");
      }
    }

    if (reminders.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final tasksJson = prefs.getString('tasks_${widget.userData['username']}');
      if (tasksJson != null) {
        final tasksList = jsonDecode(tasksJson) as List;
        reminders = tasksList.map((e) => e as Map<String, dynamic>).toList();
      }
    }

    if (MongoDatabase.isConnected) {
      try {
        final alertsCollection = MongoDatabase.alertsCollection;
        final userId = widget.userData['username'];
        alerts = await alertsCollection.find({
          'elder_id': userId,
          'alert_type': 'routine_inactivity',
        }).toList();
        alerts.sort((a, b) {
          final left = (a['created_at'] ?? '').toString();
          final right = (b['created_at'] ?? '').toString();
          return right.compareTo(left);
        });
        if (alerts.length > 10) {
          alerts = alerts.sublist(0, 10);
        }
      } catch (e) {
        print("MongoDB alerts fetch failed, using local fallback. Error: $e");
      }
    }

    if (reminders.isEmpty) {
      reminders = [
        {
          '_id': 'task1',
          'userId': widget.userData['username'],
          'title': 'Take Blood Pressure Medication',
          'description': '1 tablet after breakfast',
          'isCompleted': false,
          'duration': 'Daily',
          'taskTime': '09:00',
        },
        {
          '_id': 'task2',
          'userId': widget.userData['username'],
          'title': 'Drink Water',
          'description': 'At least 1 glass',
          'isCompleted': true,
          'duration': 'Daily',
          'taskTime': '13:00',
        },
      ];
    }

    reminders = reminders.map(_normalizeReminder).toList();

    if (alerts.isEmpty) {
      alerts = [
        {
          '_id': 'alert1',
          'elder_id': widget.userData['username'],
          'message': 'No current routine inactivity alerts.',
          'status': 'resolved',
          'level': 'info',
          'inactivity_ratio': 0.0,
          'created_at': DateTime.now().toIso8601String(),
        },
      ];
    }

    if (mounted) {
      setState(() {
        _reminders = reminders;
        _alerts = alerts;
        _isLoading = false;
      });

      if (widget.openPrescriptionAfterLoad && !_openedPrescriptionOnce) {
        _openedPrescriptionOnce = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PrescriptionSubpage(
                username: (widget.userData['username'] ?? '').toString(),
                reminders: _reminders,
              ),
            ),
          );
        });
      }
    }
  }

  Future<void> _showAddReminderDialog() async {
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
                      'userId': widget.userData['username'],
                      'title': titleController.text.trim(),
                      'description': descController.text.trim(),
                      'isCompleted': false,
                      'duration': selectedDuration,
                      'taskTime': taskTime,
                      'assignedBy': 'caretaker',
                      'assignedDate': DateTime.now().toIso8601String(),
                    };

                    setState(() {
                      _reminders.add(_normalizeReminder(newReminder));
                    });

                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString(
                      'tasks_${widget.userData['username']}',
                      jsonEncode(_localSerializableReminders()),
                    );

                    if (MongoDatabase.isConnected) {
                      try {
                        final collection = MongoDatabase.remindersCollection;
                        await collection.insert(newReminder);
                      } catch (e) {
                        print("DB insert failed, but saved locally: $e");
                      }
                    }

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
      }
    );
  }

  Future<void> _persistReminders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'tasks_${widget.userData['username']}',
      jsonEncode(_localSerializableReminders()),
    );

    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.remindersCollection;
        for (final reminder in _localSerializableReminders()) {
          await collection.updateOne(
            {'_id': reminder['_id']},
            {'\$set': reminder},
            upsert: true,
          );
        }
      } catch (e) {
        print("DB upsert failed, but saved locally: $e");
      }
    }
  }

  Future<void> _showAddPrescriptionDialog() async {
    final medicineController = TextEditingController();
    final dosageController = TextEditingController();
    final instructionsController = TextEditingController();
    final durationDaysController = TextEditingController(text: '30');
    final List<TimeOfDay> medicationTimes = [const TimeOfDay(hour: 9, minute: 0)];
    DateTime startDate = DateTime.now();

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Upload Prescription'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: medicineController,
                      decoration: const InputDecoration(
                        labelText: 'Medicine Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: dosageController,
                      decoration: const InputDecoration(
                        labelText: 'Dosage (e.g. 1 tablet)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: instructionsController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Instructions',
                        hintText: 'After breakfast, with water, etc.',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: startDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              startDate = DateTime(picked.year, picked.month, picked.day);
                            });
                          }
                        },
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          'Start Date: ${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: durationDaysController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Medication Duration (days)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Medication Timings',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (int i = 0; i < medicationTimes.length; i++)
                          Chip(
                            label: Text(medicationTimes[i].format(context)),
                            onDeleted: medicationTimes.length == 1
                                ? null
                                : () {
                                    setDialogState(() {
                                      medicationTimes.removeAt(i);
                                    });
                                  },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: medicationTimes.last,
                          );
                          if (picked != null) {
                            setDialogState(() {
                              final exists = medicationTimes.any(
                                (t) => t.hour == picked.hour && t.minute == picked.minute,
                              );
                              if (!exists) {
                                medicationTimes.add(picked);
                              }
                            });
                          }
                        },
                        icon: const Icon(Icons.add_alarm),
                        label: const Text('Add Medication Time'),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final medicine = medicineController.text.trim();
                    if (medicine.isEmpty) return;

                    final parsedDuration = int.tryParse(durationDaysController.text.trim()) ?? 30;
                    final durationDays = parsedDuration < 1 ? 1 : parsedDuration;
                    final endDate = startDate.add(Duration(days: durationDays - 1));
                    final startDateIso = DateTime(startDate.year, startDate.month, startDate.day).toIso8601String();
                    final endDateIso = DateTime(endDate.year, endDate.month, endDate.day).toIso8601String();

                    medicationTimes.sort((a, b) {
                      final left = a.hour * 60 + a.minute;
                      final right = b.hour * 60 + b.minute;
                      return left.compareTo(right);
                    });

                    final prescriptionId = 'rx${DateTime.now().millisecondsSinceEpoch}';
                    final nowIso = DateTime.now().toIso8601String();
                    final dosage = dosageController.text.trim();
                    final instructions = instructionsController.text.trim();
                    final medicationTimings = medicationTimes
                        .map((time) => '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}')
                        .toList();

                    final prescriptionRecord = {
                      '_id': prescriptionId,
                      'userId': widget.userData['username'],
                      'medicineName': medicine,
                      'dosage': dosage,
                      'instructions': instructions,
                      'startDate': startDateIso,
                      'endDate': endDateIso,
                      'durationDays': durationDays,
                      'medicationTimings': medicationTimings,
                      'recommendedAt': nowIso,
                      'recommendedBy': 'caretaker',
                      'status': 'active',
                    };

                    final prefs = await SharedPreferences.getInstance();
                    final rxKey = 'prescriptions_${widget.userData['username']}';
                    final existingRxRaw = prefs.getString(rxKey);
                    final existingRx = existingRxRaw == null
                        ? <Map<String, dynamic>>[]
                        : (jsonDecode(existingRxRaw) as List)
                            .map((e) => Map<String, dynamic>.from(e as Map))
                            .toList();
                    existingRx.add(prescriptionRecord);
                    await prefs.setString(rxKey, jsonEncode(existingRx));

                    if (MongoDatabase.isConnected) {
                      try {
                        final prescriptionsCollection = MongoDatabase.prescriptionsCollection;
                        await prescriptionsCollection.updateOne(
                          {'_id': prescriptionId},
                          {'\$set': prescriptionRecord},
                          upsert: true,
                        );
                      } catch (e) {
                        print("DB prescription insert failed, but saved locally: $e");
                      }
                    }

                    final newPrescriptionTasks = medicationTimes.map((time) {
                      final taskTime =
                          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                      final descriptionParts = [
                        if (dosage.isNotEmpty) dosage,
                        if (instructions.isNotEmpty) instructions,
                      ];

                      return {
                        '_id': '${prescriptionId}_$taskTime',
                        'userId': widget.userData['username'],
                        'title': 'Take $medicine',
                        'description': descriptionParts.join(' - '),
                        'isCompleted': false,
                        'duration': '$durationDays days',
                        'taskTime': taskTime,
                        'assignedBy': 'caretaker',
                        'assignedDate': nowIso,
                        'taskType': 'prescription',
                        'prescriptionId': prescriptionId,
                        'prescriptionName': medicine,
                        'dosage': dosage,
                        'instructions': instructions,
                        'startDate': startDateIso,
                        'endDate': endDateIso,
                        'durationDays': durationDays,
                      };
                    }).toList();

                    setState(() {
                      _reminders.addAll(newPrescriptionTasks.map(_normalizeReminder));
                    });

                    await _persistReminders();

                    if (mounted) {
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Upload Prescription'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final stats = _todayStats();
    final completionRate = (stats['score'] ?? 0) / 100;
    final scoreSeries = _scoreSeries(_scoreWindowDays);

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.userData['username']} Details'),
        leading: BackButton(
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Scrollbar(
        controller: _detailScrollController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _detailScrollController,
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Daily Reminders for ${widget.userData['username']}', style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 20),
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                            onSelected: (_) => setState(() => _scoreWindowDays = 7),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Past Month'),
                            selected: _scoreWindowDays == 30,
                            onSelected: (_) => setState(() => _scoreWindowDays = 30),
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
              const SizedBox(height: 14),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_reminders.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('No reminders set for this user yet.', style: TextStyle(fontSize: 20)),
                  ),
                )
              else
                ListView.builder(
                  itemCount: _reminders.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    final reminder = _reminders[index];
                    final isCompleted = reminder['isCompleted'] ?? false;
                    final taskTime = _parseTaskTime(reminder['taskTime']?.toString());
                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        title: Text(
                          reminder['title'] ?? 'Task',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            decoration: isCompleted ? TextDecoration.lineThrough : null,
                            color: isCompleted ? Colors.grey : Colors.black87,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (reminder['description'] != null && reminder['description'].toString().isNotEmpty)
                              Text(reminder['description']),
                            Text('Time: ${taskTime.format(context)}', style: const TextStyle(fontSize: 12, color: Colors.deepOrange)),
                            Text('Duration: ${reminder['duration'] ?? 'N/A'}', style: const TextStyle(fontSize: 12, color: Colors.blue)),
                            if (reminder['assignedBy'] == 'caretaker')
                              const Text('Assigned by Caretaker', style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold)),
                            if ((reminder['taskType'] ?? '') == 'prescription')
                              const Text('Prescription Task', style: TextStyle(fontSize: 12, color: Colors.teal, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        trailing: isCompleted
                            ? const Icon(Icons.check_circle, color: Colors.green, size: 32)
                            : const Icon(Icons.pending_actions, color: Colors.orange, size: 32),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await showModalBottomSheet(
            context: context,
            builder: (context) {
              return SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.task_alt),
                      title: const Text('Add Regular Task'),
                      onTap: () {
                        Navigator.pop(context);
                        _showAddReminderDialog();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.medication),
                      title: const Text('Upload Prescription'),
                      onTap: () {
                        Navigator.pop(context);
                        _showAddPrescriptionDialog();
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
        icon: const Icon(Icons.add_circle_outline),
        label: const Text('Add'),
      ),
    );
  }
}

class PrescriptionSubpage extends StatelessWidget {
  final String username;
  final List<Map<String, dynamic>> reminders;

  const PrescriptionSubpage({
    Key? key,
    required this.username,
    required this.reminders,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final prescriptionTasks = reminders
        .where((r) => (r['taskType'] ?? '').toString() == 'prescription')
        .toList();

    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final task in prescriptionTasks) {
      final prescriptionId = (task['prescriptionId'] ?? '').toString();
      if (prescriptionId.isEmpty) continue;
      grouped.putIfAbsent(prescriptionId, () => []);
      grouped[prescriptionId]!.add(task);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('$username Prescriptions'),
      ),
      body: prescriptionTasks.isEmpty
          ? const Center(
              child: Text(
                'No prescriptions uploaded for this user yet.',
                style: TextStyle(fontSize: 18),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: grouped.entries.map((entry) {
                final tasks = entry.value;
                tasks.sort((a, b) {
                  final left = (a['taskTime'] ?? '').toString();
                  final right = (b['taskTime'] ?? '').toString();
                  return left.compareTo(right);
                });

                final first = tasks.first;
                final medName = (first['prescriptionName'] ?? first['title'] ?? 'Medicine').toString();
                final dosage = (first['dosage'] ?? '').toString();
                final instructions = (first['instructions'] ?? '').toString();
                final startDate = (first['startDate'] ?? '').toString();
                final endDate = (first['endDate'] ?? '').toString();
                final durationDays = (first['durationDays'] ?? '').toString();
                final timingList = tasks.map((t) => (t['taskTime'] ?? '').toString()).where((t) => t.isNotEmpty).join(', ');

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medName,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        if (dosage.isNotEmpty)
                          Text('Dosage: $dosage', style: const TextStyle(fontSize: 14)),
                        if (instructions.isNotEmpty)
                          Text('Instructions: $instructions', style: const TextStyle(fontSize: 14)),
                        if (startDate.isNotEmpty)
                          Text('Start Date: ${startDate.split('T').first}', style: const TextStyle(fontSize: 14)),
                        if (endDate.isNotEmpty)
                          Text('End Date: ${endDate.split('T').first}', style: const TextStyle(fontSize: 14)),
                        if (durationDays.isNotEmpty)
                          Text('Duration: $durationDays days', style: const TextStyle(fontSize: 14)),
                        const SizedBox(height: 6),
                        Text('Timings: $timingList', style: const TextStyle(fontSize: 14, color: Colors.deepOrange)),
                      ],
                    ),
                  ),
                );
              }).toList(),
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
