import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  final bool success;
  final String address;
  final double? lat;
  final double? lng;
  final String? error;

  const LocationResult({
    required this.success,
    this.address = '',
    this.lat,
    this.lng,
    this.error,
  });
}

class LocationService {
  /// Fetches the device's real GPS position and reverse-geocodes it to a readable address.
  static Future<LocationResult> fetchCurrentAddress() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          success: false,
          error: 'Location services (GPS) are turned off. Please enable GPS in your phone settings.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult(
          success: false,
          error: 'Location permission denied. Please allow location access to detect your address.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          success: false,
          error: 'Location permission permanently denied. Please enable it in App Settings.',
        );
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 12),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) {
        return const LocationResult(
          success: false,
          error: 'Unable to acquire GPS fix. Please step near a window or enter your address manually.',
        );
      }

      final lat = pos.latitude;
      final lng = pos.longitude;
      final formatted = await reverseGeocode(lat, lng);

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
        error: 'Failed to detect location: $e',
      );
    }
  }

  static Future<String> reverseGeocode(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng&addressdetails=1',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'DMRKiranabazarApp/1.0 (contact@kiranabazar.com)'},
      ).timeout(const Duration(seconds: 8));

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
                addr['village'].toString(),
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
}
