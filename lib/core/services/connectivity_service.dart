import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityService {
  final Connectivity _connectivity = Connectivity();
  late final StreamController<bool> _controller =
      StreamController<bool>.broadcast();

  bool _isConnected = true;
  bool get isConnected => _isConnected;
  Stream<bool> get onConnectivityChanged => _controller.stream;

  ConnectivityService() {
    _init();
  }

  Future<void> _init() async {
    // Check initial state
    final result = await _connectivity.checkConnectivity();
    _isConnected = _isOnline(result);

    // Listen to changes
    _connectivity.onConnectivityChanged.listen((result) {
      final connected = _isOnline(result);
      if (connected != _isConnected) {
        _isConnected = connected;
        _controller.add(_isConnected);
        debugPrint(
          _isConnected
              ? '✅ CONNECTIVITY: online'
              : '❌ CONNECTIVITY: offline',
        );
      }
    });
  }

  bool _isOnline(List<ConnectivityResult> result) {
    return result.any((r) =>
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.ethernet);
  }

  void dispose() {
    _controller.close();
  }
}