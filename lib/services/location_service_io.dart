import 'package:geolocator/geolocator.dart';

Future<Map<String, double>?> getCurrentLocationCoordinates() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return null;

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
    return null;
  }

  final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  return {
    'latitude': position.latitude,
    'longitude': position.longitude,
    'accuracy': position.accuracy,
  };
}