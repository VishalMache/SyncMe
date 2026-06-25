import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';

class PermissionService {
  /// Request Location permissions
  static Future<bool> requestLocationPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('❌ LOCATION: service disabled');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint('❌ LOCATION: permission denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('❌ LOCATION: permission permanently denied');
      return false;
    }

    debugPrint('✅ LOCATION: permission granted → $permission');
    return true;
  }

  /// Request Nearby Connections permissions (Bluetooth & Wifi)
  static Future<bool> requestNearbyPermissions() async {
    if (!Platform.isAndroid) return false;

    // Based on Android versions, different permissions are required
    // NearbyConnections needs Location, Bluetooth, and Wifi permissions.
    
    // 1. Ensure Location is granted (needed for BT/Wifi discovery on Android)
    bool locationGranted = await requestLocationPermissions();
    if (!locationGranted) return false;

    // 2. Request Bluetooth & Wifi state permissions
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetooth,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.nearbyWifiDevices,
    ].request();

    bool allGranted = true;
    statuses.forEach((permission, status) {
      if (!status.isGranted) {
        debugPrint('⚠️ NEARBY: Permission denied for $permission');
        // Not all Android versions require all these, so we don't strictly fail on some
        // but it's best to request them all.
      }
    });

    // Check critical ones based on API level
    // `permission_handler` handles backwards compatibility nicely (e.g. bluetoothAdvertise auto-grants on older Androids)
    if (statuses[Permission.bluetoothConnect]?.isDenied == true || 
        statuses[Permission.bluetoothScan]?.isDenied == true) {
      debugPrint('❌ NEARBY: Critical Bluetooth permissions denied');
      return false;
    }

    debugPrint('✅ NEARBY: Permissions granted');
    return true;
  }
}
