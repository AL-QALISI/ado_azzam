// موقع العميل الحالي (حين يحتاجه وضع التوصيل «النطاقات القائمة» أو حفظ عنوان على الخادم).
import 'package:geolocator/geolocator.dart';

enum LocationFailure { serviceOff, denied, deniedForever, error }

class LocationResult {
  final double? lat;
  final double? lng;
  final LocationFailure? failure;
  const LocationResult.ok(double this.lat, double this.lng) : failure = null;
  const LocationResult.fail(this.failure)
      : lat = null,
        lng = null;
  bool get ok => failure == null;
}

/// مفتاح الترجمة لكل سبب فشل
String locationFailureKey(LocationFailure f) => switch (f) {
      LocationFailure.serviceOff => 'loc.service_off',
      LocationFailure.denied => 'loc.denied',
      LocationFailure.deniedForever => 'loc.denied_forever',
      LocationFailure.error => 'loc.error',
    };

Future<LocationResult> currentLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult.fail(LocationFailure.serviceOff);
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) return const LocationResult.fail(LocationFailure.denied);
    if (perm == LocationPermission.deniedForever) return const LocationResult.fail(LocationFailure.deniedForever);
    final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
    return LocationResult.ok(pos.latitude, pos.longitude);
  } catch (_) {
    return const LocationResult.fail(LocationFailure.error);
  }
}
