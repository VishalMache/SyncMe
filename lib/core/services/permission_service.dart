import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// Request Nearby Connections permissions (Bluetooth & Wifi)
  static Future<bool> requestNearbyPermissions() async {
    if (!Platform.isAndroid) return false;

    // Based on Android versions, different permissions are required
    // NearbyConnections needs Location, Bluetooth, and Wifi permissions.
    
    // Location is granted already: nearby sharing starts after location sharing.
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetooth,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.nearbyWifiDevices,
    ].request();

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
