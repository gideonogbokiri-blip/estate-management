/// Captures the device's current position.
///
/// `latitude` / `longitude` are decimal degrees. `accuracyMeters`, when
/// provided, is the position accuracy reported by the device.
Future<({double latitude, double longitude, double? accuracyMeters})>
    captureCurrentLocation() =>
        throw UnsupportedError('GPS capture is only available in the web app.');
