import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'connectivity_service.dart';

enum NetworkQuality { excellent, good, poor, offline }

class NetworkQualityService {
  final ConnectivityService _connectivityService;
  NetworkQuality _currentQuality = NetworkQuality.excellent;
  Timer? _pingTimer;
  late final StreamController<NetworkQuality> _qualityController = StreamController<NetworkQuality>.broadcast();

  NetworkQuality get currentQuality => _currentQuality;
  Stream<NetworkQuality> get onQualityChanged => _qualityController.stream;

  NetworkQualityService({required ConnectivityService connectivityService})
      : _connectivityService = connectivityService {
    _init();
  }

  void _init() {
    _connectivityService.onConnectivityChanged.listen((isConnected) {
      if (!isConnected) {
        _updateQuality(NetworkQuality.offline);
      } else {
        _checkQuality();
      }
    });

    // Check quality every 15 seconds
    _pingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_connectivityService.isConnected) {
        _checkQuality();
      }
    });
    
    if (_connectivityService.isConnected) {
      _checkQuality();
    } else {
      _updateQuality(NetworkQuality.offline);
    }
  }

  Future<void> _checkQuality() async {
    try {
      final stopwatch = Stopwatch()..start();
      // Use a lightweight endpoint that returns 204 No Content
      final response = await http.get(Uri.parse('https://clients3.google.com/generate_204')).timeout(const Duration(seconds: 5));
      stopwatch.stop();

      if (response.statusCode == 204) {
        final latency = stopwatch.elapsedMilliseconds;
        if (latency < 150) {
          _updateQuality(NetworkQuality.excellent);
        } else if (latency < 500) {
          _updateQuality(NetworkQuality.good);
        } else {
          _updateQuality(NetworkQuality.poor);
        }
      } else {
        _updateQuality(NetworkQuality.poor);
      }
    } catch (e) {
      debugPrint('⚠️ NETWORK QUALITY: ping failed -> $e');
      _updateQuality(NetworkQuality.poor);
    }
  }

  void _updateQuality(NetworkQuality newQuality) {
    if (_currentQuality != newQuality) {
      _currentQuality = newQuality;
      _qualityController.add(newQuality);
      debugPrint('📶 NETWORK QUALITY: ${newQuality.name.toUpperCase()}');
    }
  }

  void dispose() {
    _pingTimer?.cancel();
    _qualityController.close();
  }
}
