import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'services/mongodb_service.dart';
import 'screens/role_selection_screen.dart';
import 'screens/user_dashboard.dart';
import 'screens/caretaker_dashboard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MongoDatabase.connect();
  
  final prefs = await SharedPreferences.getInstance();
  final role = prefs.getString('role');
  final username = prefs.getString('username');
  
  Widget initialScreen = const RoleSelectionScreen();
  if (role == 'user' && username != null) {
    initialScreen = UserDashboard(username: username);
  } else if (role == 'caretaker' && username != null) {
    initialScreen = CaretakerDashboard(username: username);
  }

  runApp(DhanvantariApp(initialScreen: initialScreen));
}

class DhanvantariApp extends StatelessWidget {
  final Widget initialScreen;
  const DhanvantariApp({Key? key, required this.initialScreen}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dhanvantari',
      theme: AppTheme.lightTheme,
      home: initialScreen,
      debugShowCheckedModeBanner: false,
    );
  }
}
