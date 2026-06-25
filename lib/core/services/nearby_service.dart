import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'permission_service.dart';

class NearbyService {
  final String _serviceId = "com.syncup.app.P2P"; // Unique ID for our app
  final Strategy _strategy = Strategy.P2P_CLUSTER; // Mesh topology
  
  final Map<String, String> _connectedEndpoints = {};
  
  // Stream for incoming payloads from peers
  final StreamController<Map<String, dynamic>> _updateController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get locationUpdates => _updateController.stream;

  final StreamController<int> _peerCountController = StreamController<int>.broadcast();
  Stream<int> get peerCountUpdates => _peerCountController.stream;

  bool _isActive = false;
  bool get isActive => _isActive;
  
  String? _currentRoomId;

  int get connectedPeerCount => _connectedEndpoints.length;

  Future<bool> startP2P(String roomId, String displayName) async {
    if (_isActive && _currentRoomId == roomId) return true;
    
    bool hasPermissions = await PermissionService.requestNearbyPermissions();
    if (!hasPermissions) {
      debugPrint('❌ NEARBY: Permissions denied, cannot start P2P');
      return false;
    }

    _currentRoomId = roomId;
    _isActive = true;
    
    // The username will be a combination of room ID and display name so we only connect to same-room peers
    // e.g. "roomID_displayName"
    String localEndpointName = "${roomId}_$displayName";

    try {
      await Nearby().startAdvertising(
        localEndpointName,
        _strategy,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
        serviceId: _serviceId,
      );
      debugPrint('📡 NEARBY: Started Advertising');

      await Nearby().startDiscovery(
        localEndpointName,
        _strategy,
        onEndpointFound: _onEndpointFound,
        onEndpointLost: _onEndpointLost,
        serviceId: _serviceId,
      );
      debugPrint('📡 NEARBY: Started Discovery');
      
      return true;
    } catch (e) {
      debugPrint('❌ NEARBY: Failed to start P2P -> $e');
      _isActive = false;
      return false;
    }
  }

  Future<void> stopP2P() async {
    if (!_isActive) return;
    
    debugPrint('🛑 NEARBY: Stopping P2P');
    await Nearby().stopAdvertising();
    await Nearby().stopDiscovery();
    await Nearby().stopAllEndpoints();
    
    _connectedEndpoints.clear();
    _peerCountController.add(0);
    _isActive = false;
    _currentRoomId = null;
  }

  Future<void> sendPayloadToAll(Map<String, dynamic> payload) async {
    if (!_isActive || _connectedEndpoints.isEmpty) return;

    try {
      final String jsonStr = jsonEncode(payload);
      final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonStr));
      
      for (final endpointId in _connectedEndpoints.keys) {
        await Nearby().sendBytesPayload(endpointId, bytes);
      }
      debugPrint('📤 NEARBY: Sent payload to ${_connectedEndpoints.length} peers');
    } catch (e) {
      debugPrint('⚠️ NEARBY: Failed to send payload -> $e');
    }
  }

  // ── Connection Callbacks ──

  void _onEndpointFound(String endpointId, String endpointName, String serviceId) {
    debugPrint('🔍 NEARBY: Found endpoint $endpointId ($endpointName)');
    
    // Only connect if the endpoint belongs to the same room
    if (_currentRoomId != null && endpointName.startsWith(_currentRoomId!)) {
      Nearby().requestConnection(
        endpointName, // use our own name as identifying info
        endpointId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      ).catchError((e) {
        debugPrint('⚠️ NEARBY: Failed to request connection -> $e');
      });
    }
  }

  void _onEndpointLost(String? endpointId) {
    debugPrint('💨 NEARBY: Lost endpoint $endpointId');
  }

  void _onConnectionInitiated(String endpointId, ConnectionInfo info) {
    debugPrint('🤝 NEARBY: Connection initiated with $endpointId (${info.endpointName})');
    
    // Auto-accept all connections from within our app (relying on room-prefix matching in discovery)
    Nearby().acceptConnection(
      endpointId,
      onPayLoadRecieved: _onPayloadReceived,
      onPayloadTransferUpdate: (id, update) {},
    ).catchError((e) {
      debugPrint('⚠️ NEARBY: Failed to accept connection -> $e');
    });
  }

  void _onConnectionResult(String endpointId, Status status) {
    if (status == Status.CONNECTED) {
      debugPrint('✅ NEARBY: Connected to $endpointId');
      _connectedEndpoints[endpointId] = "Connected";
      _peerCountController.add(_connectedEndpoints.length);
    } else {
      debugPrint('❌ NEARBY: Connection failed/rejected with $endpointId (Status: $status)');
      _connectedEndpoints.remove(endpointId);
      _peerCountController.add(_connectedEndpoints.length);
    }
  }

  void _onDisconnected(String endpointId) {
    debugPrint('🔌 NEARBY: Disconnected from $endpointId');
    _connectedEndpoints.remove(endpointId);
    _peerCountController.add(_connectedEndpoints.length);
  }

  // ── Payload Callbacks ──

  void _onPayloadReceived(String endpointId, Payload payload) {
    if (payload.type == PayloadType.BYTES && payload.bytes != null) {
      try {
        final String jsonStr = utf8.decode(payload.bytes!);
        final Map<String, dynamic> data = jsonDecode(jsonStr);
        debugPrint('📥 NEARBY: Received payload from $endpointId');
        
        // Pass it to the stream for MapBloc to consume
        _updateController.add(data);
      } catch (e) {
        debugPrint('⚠️ NEARBY: Failed to decode payload -> $e');
      }
    }
  }

  void dispose() {
    stopP2P();
    _updateController.close();
    _peerCountController.close();
  }
}
