import 'location_service_stub.dart'
    if (dart.library.io) 'location_service_io.dart'
    if (dart.library.html) 'location_service_web.dart' as impl;

Future<Map<String, double>?> getCurrentLocationCoordinates() {
  return impl.getCurrentLocationCoordinates();
}