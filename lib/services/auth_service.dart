import 'package:shared_preferences/shared_preferences.dart';
import 'mongodb_service.dart';

class AuthService {
  // Dummy data for hackathon presentation (fallback if internet/mongo fails)
  static const _dummyUsers = {
    'senior_john': 'password123',
    'senior_mary': 'password123',
  };
  
  static const _dummyCaretakers = {
    'nurse_sarah': 'adminpassword',
    'dr_smith': 'adminpassword',
  };

  static Future<bool> loginUser(String username, String password) async {
    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.usersCollection;
        final user = await collection.findOne({
          "username": username,
          "password": password
        });

        if (user != null) {
          return _cacheLogin('user', username);
        }
      } catch (e) {
        print("MongoDB login failed, falling back to dummy accounts. Error: $e");
      }
    }

    // Fallback: Check dummy accounts
    if (_dummyUsers.containsKey(username) && _dummyUsers[username] == password) {
      return _cacheLogin('user', username);
    }

    return false;
  }

  static Future<bool> loginCaretaker(String username, String password) async {
    if (MongoDatabase.isConnected) {
      try {
        final collection = MongoDatabase.caretakersCollection;
        final user = await collection.findOne({
          "username": username,
          "password": password
        });

        if (user != null) {
          return _cacheLogin('caretaker', username);
        }
      } catch (e) {
        print("MongoDB login failed, falling back to dummy accounts. Error: $e");
      }
    }
    
    // Fallback: Check dummy accounts
    if (_dummyCaretakers.containsKey(username) && _dummyCaretakers[username] == password) {
      return _cacheLogin('caretaker', username);
    }

    return false;
  }

  static Future<bool> _cacheLogin(String role, String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', role);
    await prefs.setString('username', username);
    return true;
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('role');
    await prefs.remove('username');
  }
}
