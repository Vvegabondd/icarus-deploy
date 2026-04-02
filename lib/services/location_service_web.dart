import 'dart:async';
import 'dart:html' as html;

Future<Map<String, double>?> getCurrentLocationCoordinates() async {
  if (html.window.navigator.geolocation == null) {
    return null;
  }

  final completer = Completer<Map<String, double>?>();
  html.window.navigator.geolocation.getCurrentPosition(
    enableHighAccuracy: true,
    timeout: const Duration(seconds: 10),
  ).then((position) {
    completer.complete({
      'latitude': position.coords?.latitude,
      'longitude': position.coords?.longitude,
      'accuracy': position.coords?.accuracy,
    }.map((key, value) => MapEntry(key, (value ?? 0).toDouble())));
  }).catchError((_) {
    completer.complete(null);
  });

  return completer.future;
}