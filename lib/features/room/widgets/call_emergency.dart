import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Works on mobile phones in India, the EU, and most other countries.
const emergencyNumber = '112';

/// Opens the phone's dialer with the number filled in. The user starts the call.
Future<void> callEmergency(ScaffoldMessengerState messenger) async {
  var opened = false;
  try {
    opened = await launchUrl(Uri(scheme: 'tel', path: emergencyNumber));
  } catch (e) {
    debugPrint('Dialer did not open: $e');
  }
  if (!opened) {
    messenger.showSnackBar(const SnackBar(
        content: Text('The dialer did not open. Call $emergencyNumber yourself.')));
  }
}
