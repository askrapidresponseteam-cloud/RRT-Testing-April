import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'location_service.dart';
import '../config/api_config.dart';

/// Geolocator-based implementation of LocationService
class GeolocatorLocationService implements LocationService {
  
  @override
  Future<LocationData?> getCurrentLocation({bool forceFresh = false}) async {
    try {
      // Check permissions first - DO NOT automatically request
      if (!await hasLocationPermission()) {
        debugPrint('Location permission not granted');
        return null;
      }

      if (!await isLocationServiceEnabled()) {
        debugPrint('Location services not enabled');
        return null;
      }

      // If not forcing fresh, try to get last known position first (faster, no GPS wait)
      if (!forceFresh) {
        try {
          final lastPosition = await Geolocator.getLastKnownPosition();
          if (lastPosition != null) {
            // Check if last known position is recent (within 5 minutes)
            final age = DateTime.now().difference(lastPosition.timestamp);
            if (age.inMinutes < 5) {
              debugPrint('Using recent cached location (${age.inSeconds}s old)');
              return LocationData(
                latitude: lastPosition.latitude,
                longitude: lastPosition.longitude,
                timestamp: lastPosition.timestamp,
              );
            } else {
              debugPrint('Cached location too old (${age.inMinutes}m), fetching fresh...');
            }
          }
        } catch (e) {
          debugPrint('No last known location available: $e');
        }
      } else {
        debugPrint('Forcing fresh GPS location fetch...');
      }

      // Fetch fresh current position
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: forceFresh ? LocationAccuracy.high : LocationAccuracy.medium,
          timeLimit: Duration(seconds: forceFresh ? 20 : 15),
        ),
      );

      debugPrint('Fresh location obtained');
      return LocationData(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: position.timestamp,
      );
    } catch (e) {
      debugPrint('Failed to get current location: $e');
      return null;
    }
  }

  @override
  Future<String?> getDistrictFromCoordinates(double latitude, double longitude) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/geocode/district')
          .replace(queryParameters: {
        'lat': latitude.toString(),
        'lng': longitude.toString(),
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['district'] as String?;
      }
      debugPrint('District lookup failed: ${response.statusCode}');
      return null;
    } catch (e) {
      debugPrint('Failed to get district from coordinates: $e');
      return null;
    }
  }

  @override
  Future<String?> getCurrentDistrict() async {
    try {
      final location = await getCurrentLocation();
      if (location == null) {
        return null;
      }
      
      return await getDistrictFromCoordinates(location.latitude, location.longitude);
    } catch (e) {
      debugPrint('Failed to get current district: $e');
      return null;
    }
  }

  @override
  Future<String?> getStateFromCoordinates(double latitude, double longitude) async {
    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isNotEmpty) {
        final area = placemarks.first.administrativeArea;
        return (area != null && area.isNotEmpty) ? area : null;
      }
      return null;
    } catch (e) {
      debugPrint('Failed to get state from coordinates: $e');
      return null;
    }
  }

  @override
  Future<String?> getCurrentState() async {
    try {
      final location = await getCurrentLocation();
      if (location == null) {
        return null;
      }

      return await getStateFromCoordinates(location.latitude, location.longitude);
    } catch (e) {
      debugPrint('Failed to get current state: $e');
      return null;
    }
  }

  @override
  Future<String?> getCurrentAddress() async {
    try {
      final location = await getCurrentLocation();
      if (location == null) {
        return null;
      }
      
      return await getAddressFromCoordinates(location.latitude, location.longitude);
    } catch (e) {
      debugPrint('Failed to get current address: $e');
      return null;
    }
  }

  @override
  Future<String?> getAddressFromCoordinates(double latitude, double longitude) async {
    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude);
      
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        
        // Build a readable address
        final addressComponents = <String>[];
        
        // if (place.name != null && place.name!.isNotEmpty) {
        //   addressComponents.add(place.name!);
        // }
        // if (place.subLocality != null && place.subLocality!.isNotEmpty) {
        //   addressComponents.add(place.subLocality!);
        // }
        if (place.locality != null && place.locality!.isNotEmpty) {
          addressComponents.add(place.locality!);
        }
        if (place.administrativeArea != null && place.administrativeArea!.isNotEmpty) {
          addressComponents.add(place.administrativeArea!);
        }
        
        final address = addressComponents.join(', ');
        return address.isNotEmpty ? address : 'Unknown location';
      }
      
      return 'Unknown location';
    } catch (e) {
      debugPrint('Failed to resolve address: $e');
      return 'Address unavailable';
    }
  }

  @override
  Future<bool> hasLocationPermission() async {
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.whileInUse || 
           permission == LocationPermission.always;
  }

  @override
  Future<bool> requestLocationPermission() async {
    final permission = await Geolocator.requestPermission();
    return permission == LocationPermission.whileInUse || 
           permission == LocationPermission.always;
  }

  @override
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }
}