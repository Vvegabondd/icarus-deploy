import 'package:mongo_dart/mongo_dart.dart';

void main() async {
  const String uri = "mongodb+srv://abhigna:abhigna@cluster0.fzutzlh.mongodb.net/abhigna?appName=Cluster0";
  print("Connecting to MongoDB...");
  final db = await Db.create(uri);
  await db.open();
  print("Connected successfully.");

  final usersCollection = db.collection('users');
  final caretakersCollection = db.collection('caretakers');

  // Insert standard test accounts
  await usersCollection.insertMany([
    {'username': 'senior_john', 'password': 'password123', 'name': 'John Doe'},
    {'username': 'senior_mary', 'password': 'password123', 'name': 'Mary Smith'},
    {'username': 'senior_david', 'password': 'password123', 'name': 'David Jones'},
  ]);
  print("Inserted dummy users.");

  await caretakersCollection.insertMany([
    {'username': 'nurse_sarah', 'password': 'adminpassword', 'name': 'Nurse Sarah'},
    {'username': 'dr_smith', 'password': 'adminpassword', 'name': 'Dr. Smith'},
  ]);
  print("Inserted dummy caretakers.");

  await db.close();
  print("Seeding complete! You can now log in.");
}
