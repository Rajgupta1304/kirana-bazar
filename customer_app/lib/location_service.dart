import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  final bool success;
  final String address;
  final double? lat;
  final double? lng;
  final String? error;
  final bool needsLocationSettings;
  final bool needsAppSettings;

  const LocationResult({
    required this.success,
    this.address = '',
    this.lat,
    this.lng,
    this.error,
    this.needsLocationSettings = false,
    this.needsAppSettings = false,
  });
}

class LocationService {
  /// Fetches the device's real GPS position with fast indoor/outdoor fallbacks
  /// and reverse-geocodes it to a readable Indian street/area address.
  static Future<LocationResult> fetchCurrentAddress() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          success: false,
          needsLocationSettings: true,
          error: 'GPS / Location is turned OFF. Please turn on Location in phone settings and try again.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult(
          success: false,
          error: 'Location permission denied. Please tap Allow when prompted.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          success: false,
          needsAppSettings: true,
          error: 'Location permission is blocked. Enable Location in App Settings.',
        );
      }

      Position? pos;

      // 1. Fast fused location (Wi-Fi + Cell + GPS) — locks in 1-3s even indoors
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 8),
        );
      } catch (_) {}

      // 2. Fallback to Android LocationManager (works on devices without Play Services)
      if (pos == null) {
        try {
          pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.low,
            forceAndroidLocationManager: true,
            timeLimit: const Duration(seconds: 8),
          );
        } catch (_) {}
      }

      // 3. Fallback to last known cached GPS fix
      if (pos == null) {
        try {
          pos = await Geolocator.getLastKnownPosition();
        } catch (_) {}
      }

      if (pos == null) {
        return const LocationResult(
          success: false,
          error: 'Could not get GPS fix. Please enable High Accuracy Location or enter address manually.',
        );
      }

      final lat = pos.latitude;
      final lng = pos.longitude;
      String formatted = await _reverseGeocodeNominatim(lat, lng);
      if (formatted.isEmpty) {
        formatted = await _reverseGeocodeBigDataCloud(lat, lng);
      }

      return LocationResult(
        success: true,
        address: formatted.isNotEmpty
            ? formatted
            : 'Lat ${lat.toStringAsFixed(5)}, Lng ${lng.toStringAsFixed(5)}',
        lat: lat,
        lng: lng,
      );
    } catch (e) {
      return LocationResult(
        success: false,
        error: 'Failed to detect location. Please check GPS settings or enter manually.',
      );
    }
  }

  static Future<void> openLocationSettings() async {
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {}
  }

  static Future<void> openAppSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }

  static Future<String> _reverseGeocodeNominatim(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng&addressdetails=1',
      );
      final res = await http.get(
        uri,
        headers: {
          'User-Agent': 'DMRKiranabazarAndroid/2.0 (support@kiranabazar.com)',
          'Accept-Language': 'en',
        },
      ).timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data is Map) {
          final addr = data['address'];
          if (addr is Map) {
            final parts = <String>[
              if (addr['house_number'] != null) addr['house_number'].toString(),
              if (addr['road'] != null) addr['road'].toString(),
              if (addr['suburb'] != null) addr['suburb'].toString(),
              if (addr['neighbourhood'] != null && addr['neighbourhood'] != addr['suburb'])
                addr['neighbourhood'].toString(),
              if (addr['city'] != null)
                addr['city'].toString()
              else if (addr['town'] != null)
                addr['town'].toString()
              else if (addr['village'] != null)
                addr['village'].toString()
              else if (addr['county'] != null)
                addr['county'].toString(),
              if (addr['state'] != null) addr['state'].toString(),
              if (addr['postcode'] != null) addr['postcode'].toString(),
            ].where((s) => s.trim().isNotEmpty).toList();
            if (parts.isNotEmpty) return parts.join(', ');
          }
          if (data['display_name'] != null && data['display_name'].toString().trim().isNotEmpty) {
            return data['display_name'].toString().trim();
          }
        }
      }
    } catch (_) {}
    return '';
  }

  /// Fast, rate-limit-free fallback reverse geocoder for mobile clients.
  static Future<String> _reverseGeocodeBigDataCloud(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=en',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data is Map) {
          final locality = (data['locality'] ?? '').toString().trim();
          final city = (data['city'] ?? '').toString().trim();
          final state = (data['principalSubdivision'] ?? '').toString().trim();
          final postcode = (data['postcode'] ?? '').toString().trim();
          final parts = <String>[
            if (locality.isNotEmpty) locality,
            if (city.isNotEmpty && city != locality) city,
            if (state.isNotEmpty) state,
            if (postcode.isNotEmpty) postcode,
          ];
          if (parts.isNotEmpty) return parts.join(', ');
        }
      }
    } catch (_) {}
    return '';
  }
}
