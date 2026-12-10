import 'dart:html' as html;

/// Web GPS capture using the browser Geolocation API.
Future<({double latitude, double longitude, double? accuracyMeters})>
    captureCurrentLocation() async {
  final geolocation = html.window.navigator.geolocation;
  if (geolocation == null) {
    throw StateError('Geolocation is not supported in this browser.');
  }
  final position = await geolocation.getCurrentPosition(
    enableHighAccuracy: true,
    timeout: const Duration(seconds: 15),
  );
  final coords = position.coords;
  if (coords == null || coords.latitude == null || coords.longitude == null) {
    throw StateError('Location coordinates were not returned.');
  }
  return (
    latitude: coords.latitude!.toDouble(),
    longitude: coords.longitude!.toDouble(),
    accuracyMeters: coords.accuracy?.toDouble(),
  );
}
