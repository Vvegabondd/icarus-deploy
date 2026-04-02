import 'package:mongo_dart/mongo_dart.dart';
import 'package:flutter/foundation.dart';

class MongoDatabase {
  static Db? _db;
  static Future<void>? _connecting;
  static const String _uri = "mongodb+srv://abhigna:abhigna@cluster0.fzutzlh.mongodb.net/abhigna?appName=Cluster0";

  static bool get isSupported => !kIsWeb;
  static bool get isConnected => _db != null && _db!.state == State.open;

  static Future<void> connect() async {
    if (!isSupported || isConnected) return;
    if (_connecting != null) {
      await _connecting;
      return;
    }

    _connecting = _connectInternal();
    await _connecting;
    _connecting = null;
  }

  static Future<void> _connectInternal() async {
    try {
      _db = await Db.create(_uri);
      await _db!.open();
      print("Successfully connected to MongoDB");
    } catch (e) {
      print("Error connecting to MongoDB: $e");
    }
  }

  static Db? get db => _db;

  static DbCollection get usersCollection {
    if (!isConnected) throw Exception("Database unavailable");
    return _db!.collection('users');
  }

  static DbCollection get caretakersCollection {
    if (!isConnected) throw Exception("Database unavailable");
    return _db!.collection('caretakers');
  }

  static DbCollection get remindersCollection {
    if (!isConnected) throw Exception("Database unavailable");
    return _db!.collection('reminders');
  }

  static DbCollection get prescriptionsCollection {
    if (!isConnected) throw Exception("Database unavailable");
    return _db!.collection('prescriptions');
  }

  static DbCollection get alertsCollection {
    if (!isConnected) throw Exception("Database unavailable");
    return _db!.collection('alerts');
  }

  static DbCollection get alertEscalationJobsCollection {
    if (!isConnected) throw Exception("Database unavailable");
    return _db!.collection('alert_escalation_jobs');
  }
}
