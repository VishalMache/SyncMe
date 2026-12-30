import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import '../constants/supabase_constants.dart';

enum NetworkQuality { good, poor, offline }

/// Knows whether the SyncMe server can be reached. Being connected to Wi-Fi is
/// not enough: a hut router without internet also counts as connected.
class ConnectivityService with WidgetsBindingObserver {
  final _online = StreamController<bool>.broadcast();
  final _quality = StreamController<NetworkQuality>.broadcast();
  late final StreamSubscription<List<ConnectivityResult>> _radioSub;
  late final Timer _timer;

  NetworkQuality _current = NetworkQuality.good;
  int _failures = 0;
  bool _probing = false;

  NetworkQuality get currentQuality => _current;
  bool get isConnected => _current != NetworkQuality.offline;
  Stream<bool> get onConnectivityChanged => _online.stream;
  Stream<NetworkQuality> get onQualityChanged => _quality.stream;

  ConnectivityService() {
    WidgetsBinding.instance.addObserver(this);
    _radioSub = Connectivity().onConnectivityChanged.listen((radios) {
      if (radios.every((r) => r == ConnectivityResult.none)) {
        _set(NetworkQuality.offline);
      } else {
        check();
      }
    });
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      // No need to spend battery while nobody looks at the app.
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        check();
      }
    });
    check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  Future<void> check() async {
    if (_probing) return;
    _probing = true;
    final watch = Stopwatch()..start();
    try {
      final res = await http.get(
        Uri.parse('${SupabaseConstants.supabaseUrl}/auth/v1/health'),
        headers: {'apikey': SupabaseConstants.supabaseAnonKey},
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode >= 500) throw http.ClientException('server error');
      _failures = 0;
      _set(watch.elapsedMilliseconds < 1500
          ? NetworkQuality.good
          : NetworkQuality.poor);
    } catch (_) {
      // One lost request is a weak signal, two in a row is no connection.
      _failures++;
      _set(_failures > 1 ? NetworkQuality.offline : NetworkQuality.poor);
      if (_failures == 1) Timer(const Duration(seconds: 3), check);
    } finally {
      _probing = false;
    }
  }

  void _set(NetworkQuality quality) {
    if (_online.isClosed || quality == _current) return;
    final wasOnline = isConnected;
    _current = quality;
    _quality.add(quality);
    if (wasOnline != isConnected) _online.add(isConnected);
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _radioSub.cancel();
    _timer.cancel();
    _online.close();
    _quality.close();
  }
}
