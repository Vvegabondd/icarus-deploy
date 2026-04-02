# Project Guidelines

## Code Style
Follow Flutter best practices with emphasis on accessibility: large fonts (24-32px), generous padding, high-contrast borders for elderly users. Use Google Fonts/Inter for typography.

## Architecture
Fallback-first architecture: All services catch exceptions and provide offline fallbacks to hardcoded dummy data. This enables hackathon demos without reliable internet/DB.

- screens/: UI flows with role-based routing
- services/: MongoDB singleton + auth
- theme/: centralized pastel color scheme

Role-based routing: main.dart reads cached role from SharedPreferences.

## Build and Test
- `flutter pub get` - install dependencies
- `flutter run -d chrome` - run on web
- `flutter analyze` - static analysis
- `python seed.py` - seed database with test accounts

Test accounts: senior_john/password123, nurse_sarah/adminpassword

## Conventions
- Static singletons for services (e.g., MongoDatabase.db)
- Minimal state management with setState + SharedPreferences
- Resilience over purism: graceful degradation on failures

See README.md for basic Flutter setup.