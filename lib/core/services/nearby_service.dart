import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'permission_service.dart';

/// Proves membership of a room between two phones without internet.
///
/// The key is given out by the server to members only. The connection token is
/// different for every connection, so a recorded proof is useless later.
class MeshProof {
  final String key;
  const MeshProof(this.key);

  String _sign(String text) =>
      Hmac(sha256, utf8.encode(key)).convert(utf8.encode(text)).toString();

  /// Public name that lets phones of one room find each other without
  /// revealing the room.
  String get tag => _sign('tag').substring(0, 16);

  String make(String connectionToken, String userId) =>
      _sign('$connectionToken|$userId');

  bool check(String connectionToken, String userId, String proof) =>
      make(connectionToken, userId) == proof;
}

class _Peer {
  final String token;
  String? userId; // Set once the peer has proved to be a member.
  _Peer(this.token);
}

/// Shares positions directly between nearby phones of the same room.
class NearbyService {
  static const _serviceId = 'com.syncup.app.P2P';
  static const _strategy = Strategy.P2P_CLUSTER;

  final _updates = StreamController<Map<String, dynamic>>.broadcast();
  final _peerCounts = StreamController<int>.broadcast();
  final Map<String, _Peer> _peers = {};
  final Set<String> _inReach = {};

  String? _roomId;
  String? _userId;
  MeshProof? _proof;

  Stream<Map<String, dynamic>> get locationUpdates => _updates.stream;
  Stream<int> get peerCountUpdates => _peerCounts.stream;
  int get connectedPeerCount =>
      _peers.values.where((p) => p.userId != null).length;

  Future<void> start({
    required String roomId,
    required String userId,
    required String meshKey,
  }) async {
    if (_roomId == roomId) return;
    await stop();
    _roomId = roomId;
    if (!await PermissionService.requestNearbyPermissions()) {
      _roomId = null;
      return;
    }
    if (_roomId != roomId) return; // Stopped while the dialog was open.
    _userId = userId;
    final proof = _proof = MeshProof(meshKey);
    try {
      await Nearby().startAdvertising(
        proof.tag,
        _strategy,
        serviceId: _serviceId,
        onConnectionInitiated: _onInitiated,
        onConnectionResult: _onResult,
        onDisconnected: _onLost,
      );
      await Nearby().startDiscovery(
        proof.tag,
        _strategy,
        serviceId: _serviceId,
        onEndpointFound: (id, name, _) {
          if (name != proof.tag) return;
          _inReach.add(id);
          _request(id);
        },
        onEndpointLost: (id) => _inReach.remove(id),
      );
    } catch (e) {
      debugPrint('Nearby sharing is not available: $e');
      await stop();
    }
  }

  Future<void> stop() async {
    if (_roomId == null) return;
    _roomId = null;
    _proof = null;
    _peers.clear();
    _inReach.clear();
    _peerCounts.add(0);
    try {
      await Nearby().stopAdvertising();
      await Nearby().stopDiscovery();
      await Nearby().stopAllEndpoints();
    } catch (_) {}
  }

  /// Sends to every verified peer. This runs with and without internet,
  /// because the peer may be the one that is offline.
  Future<void> send(Map<String, dynamic> position) async {
    for (final entry in _peers.entries.toList()) {
      if (entry.value.userId != null) await _sendTo(entry.key, position);
    }
  }

  Future<void> _sendTo(String endpoint, Map<String, dynamic> data) async {
    try {
      await Nearby().sendBytesPayload(
          endpoint, Uint8List.fromList(utf8.encode(jsonEncode(data))));
    } catch (e) {
      debugPrint('Nearby send failed: $e');
    }
  }

  Future<void> _request(String endpoint) async {
    final proof = _proof;
    if (proof == null || _peers.containsKey(endpoint)) return;
    try {
      await Nearby().requestConnection(
        proof.tag,
        endpoint,
        onConnectionInitiated: _onInitiated,
        onConnectionResult: _onResult,
        onDisconnected: _onLost,
      );
    } catch (_) {
      _retry(endpoint);
    }
  }

  // Both phones often ask at the same moment and both fail, so wait a random time.
  void _retry(String endpoint) {
    Timer(Duration(seconds: 5 + Random().nextInt(15)), () {
      if (_inReach.contains(endpoint)) _request(endpoint);
    });
  }

  void _onInitiated(String endpoint, ConnectionInfo info) {
    if (info.endpointName != _proof?.tag) {
      Nearby().rejectConnection(endpoint).ignore();
      return;
    }
    _peers[endpoint] = _Peer(info.authenticationToken);
    Nearby()
        .acceptConnection(endpoint, onPayLoadRecieved: _onPayload)
        .ignore();
  }

  void _onResult(String endpoint, Status status) {
    final peer = _peers[endpoint];
    final proof = _proof;
    if (status != Status.CONNECTED || peer == null || proof == null) {
      _onLost(endpoint);
      return;
    }
    _sendTo(endpoint, {
      'hello': _userId,
      'proof': proof.make(peer.token, _userId!),
    });
  }

  void _onLost(String endpoint) {
    _peers.remove(endpoint);
    _peerCounts.add(connectedPeerCount);
    _retry(endpoint);
  }

  void _onPayload(String endpoint, Payload payload) {
    final peer = _peers[endpoint];
    final bytes = payload.bytes;
    if (peer == null || bytes == null || bytes.length > 4096) return;
    try {
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final hello = data['hello'];
      if (hello is String) {
        // Our own id would be our proof sent back to us.
        final ok = hello != _userId &&
            _proof!.check(peer.token, hello, data['proof'] as String);
        if (!ok) {
          _peers.remove(endpoint);
          Nearby().disconnectFromEndpoint(endpoint).ignore();
          return;
        }
        peer.userId = hello;
        _peerCounts.add(connectedPeerCount);
      } else if (peer.userId != null && data['user_id'] == peer.userId) {
        _updates.add(data);
      }
    } catch (e) {
      debugPrint('Ignored a broken nearby message: $e');
    }
  }

  void dispose() {
    stop();
    _updates.close();
    _peerCounts.close();
  }
}
