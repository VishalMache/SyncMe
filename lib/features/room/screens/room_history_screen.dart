import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/route_utils.dart';
import '../model/room_member_model.dart';
import '../model/route_log_model.dart';
import '../repository/route_repository.dart';

class RoomHistoryScreen extends StatefulWidget {
  final String roomId;
  final String roomName;

  const RoomHistoryScreen({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  @override
  State<RoomHistoryScreen> createState() => _RoomHistoryScreenState();
}

class _RoomHistoryScreenState extends State<RoomHistoryScreen> {
  GoogleMapController? _mapController;

  bool _isLoading = true;
  String _error = '';

  List<RouteLogModel> _logs = [];
  Map<String, List<LatLng>> _decodedRoutes = {};
  Map<String, RoomMemberModel> _members = {};

  // Cache marker icons so we don't generate them 20 times a second
  Map<String, BitmapDescriptor> _markerIcons = {};

  // Use ValueNotifiers to update ONLY the map and slider, preventing full-page lag
  final ValueNotifier<bool> _isPlaying = ValueNotifier<bool>(false);
  final ValueNotifier<int> _playbackTick = ValueNotifier<int>(0);
  
  // Synchronized Statistics Notifiers
  final ValueNotifier<String> _currentDistance = ValueNotifier<String>('0.0 km');
  final ValueNotifier<String> _currentDuration = ValueNotifier<String>('0m');
  final ValueNotifier<String> _currentTime = ValueNotifier<String>('--:--');
  final ValueNotifier<String> _currentSos = ValueNotifier<String>('0');
  
  Timer? _playbackTimer;
  int _maxPlaybackTicks = 0;

  // Selected member for highlighting
  String? _selectedUserId;

  static const _palette = [
    Color(0xFFE74C3C), // Red
    Color(0xFF3498DB), // Blue
    Color(0xFF2ECC71), // Green
    Color(0xFF9B59B6), // Purple
    Color(0xFFF1C40F), // Yellow
    Color(0xFFE67E22), // Orange
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    _mapController?.dispose();
    _isPlaying.dispose();
    _playbackTick.dispose();
    _currentDistance.dispose();
    _currentDuration.dispose();
    _currentTime.dispose();
    _currentSos.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final repo = context.read<RouteRepository>();
      final logs = await repo.getRouteLogs(widget.roomId);

      final rawMembers = await Supabase.instance.client
          .from('room_members')
          .select('*, users(display_name, avatar_url)')
          .eq('room_id', widget.roomId);

      for (final raw in rawMembers) {
        final userData = raw['users'] as Map<String, dynamic>? ?? {};
        final m = RoomMemberModel.fromJson({
          ...raw,
          'display_name': userData['display_name'],
          'avatar_url': userData['avatar_url'],
          'phone': userData['phone'],
        });
        _members[m.userId] = m;
      }

      final decoded = await compute(RouteUtils.decodeRoutes, logs);

      if (mounted) {
        setState(() {
          _logs = logs;
          _decodedRoutes = decoded;
          _isLoading = false;
        });
        _generateMarkerIcons();
        _calculateMaxTicks();
        _updateDisplayStats(0);
        _fitMapToBounds();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _generateMarkerIcons() {
    for (final uid in _decodedRoutes.keys) {
      _markerIcons[uid] = BitmapDescriptor.defaultMarkerWithHue(
        _getHueForColor(_getColor(uid)),
      );
    }
  }

  void _calculateMaxTicks() {
    _maxPlaybackTicks = 0;
    for (final path in _decodedRoutes.values) {
      if (path.length > _maxPlaybackTicks) {
        _maxPlaybackTicks = path.length;
      }
    }
  }

  void _fitMapToBounds() {
    if (_mapController == null || _decodedRoutes.isEmpty) return;
    final bounds = RouteUtils.getCameraBounds(_decodedRoutes);
    if (bounds != null) {
      _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
    }
  }

  Color _getColor(String userId) {
    int idx = _members.keys.toList().indexOf(userId);
    if (idx < 0) idx = 0;
    return _palette[idx % _palette.length];
  }

  double _getHueForColor(Color color) {
    return HSLColor.fromColor(color).hue;
  }

  String _getDisplayName(String userId) {
    return _members[userId]?.displayName ?? 'Member';
  }

  int _getSosCount() => RouteUtils.countSosEvents(_logs);
  
  void _togglePlayback() {
    if (_isPlaying.value) {
      _playbackTimer?.cancel();
      _isPlaying.value = false;
    } else {
      if (_playbackTick.value >= _maxPlaybackTicks) {
        _playbackTick.value = 0;
      }
      _startPlayback();
    }
  }

  void _startPlayback() {
    if (_maxPlaybackTicks == 0) return;
    _isPlaying.value = true;
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (_playbackTick.value >= _maxPlaybackTicks) {
        timer.cancel();
        _isPlaying.value = false;
        return;
      }
      _playbackTick.value += 1;
      _updateDisplayStats(_playbackTick.value);
    });
  }

  void _updateDisplayStats(int tick) {
    if (_decodedRoutes.isEmpty) return;

    double totalMeters = 0;
    int sosCount = 0;
    DateTime? firstTs;
    DateTime? currentTs;

    final routes = _getPlaybackRoutes(tick);

    for (final path in routes.values) {
      totalMeters += RouteUtils.calculateTotalDistance(path);
    }

    for (final log in _logs) {
      if (log.path.isEmpty) continue;
      final currentIdx = tick < log.path.length ? tick : log.path.length - 1;
      if (currentIdx >= 0) {
        for (int i = 0; i <= currentIdx; i++) {
          if (log.path[i]['sos'] == true) sosCount++;
        }
      }
      final start = DateTime.tryParse(log.path.first['ts'] as String? ?? '');
      if (start != null) {
        if (firstTs == null || start.isBefore(firstTs)) firstTs = start;
      }
      if (currentIdx >= 0) {
        final current = DateTime.tryParse(log.path[currentIdx]['ts'] as String? ?? '');
        if (current != null) {
          if (currentTs == null || current.isAfter(currentTs)) currentTs = current;
        }
      }
    }

    _currentDistance.value = '${(totalMeters / 1000.0).toStringAsFixed(1)} km';
    _currentSos.value = sosCount.toString();
    
    if (firstTs != null && currentTs != null) {
      final dur = currentTs.difference(firstTs);
      _currentDuration.value = dur.inHours > 0 
          ? '${dur.inHours}h ${dur.inMinutes % 60}m'
          : '${dur.inMinutes}m';
      final local = currentTs.toLocal();
      _currentTime.value = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    } else if (tick == 0) {
      _currentDistance.value = '0.0 km';
      _currentDuration.value = '0m';
      _currentTime.value = '--:--';
      _currentSos.value = '0';
    }
  }

  void _onSliderChanged(double value) {
    final tick = value.toInt();
    _playbackTick.value = tick;
    _updateDisplayStats(tick);
  }

  Map<String, List<LatLng>> _getPlaybackRoutes(int currentTick) {
    final newPlaybacks = <String, List<LatLng>>{};
    for (final entry in _decodedRoutes.entries) {
      final path = entry.value;
      final subLen = currentTick < path.length ? currentTick : path.length;
      newPlaybacks[entry.key] = path.sublist(0, subLen);
    }
    return newPlaybacks;
  }

  Set<Polyline> _buildPolylines(int tick, bool isPlaying) {
    final source = (isPlaying || tick > 0) ? _getPlaybackRoutes(tick) : _decodedRoutes;
    final Set<Polyline> lines = {};

    for (final entry in source.entries) {
      if (entry.value.length < 2) continue;
      final isSelected = _selectedUserId == entry.key;
      final isFaded = _selectedUserId != null && !isSelected;
      lines.add(Polyline(
        polylineId: PolylineId(entry.key),
        points: entry.value,
        color: _getColor(entry.key).withOpacity(isFaded ? 0.2 : 1.0),
        width: isSelected ? 6 : 4,
        zIndex: isSelected ? 2 : 1,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        patterns: isSelected ? [PatternItem.dash(20), PatternItem.gap(10)] : <PatternItem>[],
      ));
      if (isSelected) {
        lines.add(Polyline(
          polylineId: PolylineId('${entry.key}_glow'),
          points: entry.value,
          color: _getColor(entry.key).withOpacity(0.3),
          width: 12,
          zIndex: 1,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ));
      }
    }
    return lines;
  }

  Set<Marker> _buildMarkers(int tick, bool isPlaying) {
    final source = (isPlaying || tick > 0) ? _getPlaybackRoutes(tick) : _decodedRoutes;
    final Set<Marker> markers = {};
    for (final entry in source.entries) {
      if (entry.value.isEmpty) continue;
      final isSelected = _selectedUserId == entry.key;
      final isFaded = _selectedUserId != null && !isSelected;
      if (isFaded) continue;
      final lastPoint = entry.value.last;
      markers.add(Marker(
        markerId: MarkerId(entry.key),
        position: lastPoint,
        icon: _markerIcons[entry.key] ?? BitmapDescriptor.defaultMarker,
        infoWindow: InfoWindow(title: _getDisplayName(entry.key)),
        zIndex: isSelected ? 3.0 : 2.0,
      ));
    }
    return markers;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Room History', style: TextStyle(fontSize: 16)),
            Text(widget.roomName, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
        backgroundColor: const Color(0xFF2C3E50),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error.isNotEmpty
              ? Center(child: Text(_error))
              : _logs.isEmpty
                  ? const Center(child: Text('No route history found for this room.', style: TextStyle(fontFamily: 'Poppins')))
                  : Column(
                      children: [
                        Expanded(
                          flex: 6,
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _isPlaying,
                            builder: (context, isPlaying, _) {
                              return ValueListenableBuilder<int>(
                                valueListenable: _playbackTick,
                                builder: (context, tick, _) {
                                  return Stack(
                                    children: [
                                      GoogleMap(
                                        initialCameraPosition: const CameraPosition(target: LatLng(0, 0), zoom: 2),
                                        polylines: _buildPolylines(tick, isPlaying),
                                        markers: _buildMarkers(tick, isPlaying),
                                        onMapCreated: (c) {
                                          _mapController = c;
                                          _fitMapToBounds();
                                        },
                                        mapType: MapType.normal,
                                        zoomControlsEnabled: false,
                                      ),
                                      if (_maxPlaybackTicks > 0)
                                        Positioned(
                                          bottom: 16, left: 16, right: 16,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withOpacity(0.95),
                                              borderRadius: BorderRadius.circular(30),
                                              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 10, offset: const Offset(0, 4))],
                                            ),
                                            child: Row(
                                              children: [
                                                Material(
                                                  color: Colors.transparent,
                                                  child: InkWell(
                                                    borderRadius: BorderRadius.circular(20),
                                                    onTap: _togglePlayback,
                                                    child: Padding(
                                                      padding: const EdgeInsets.all(8.0),
                                                      child: Icon(
                                                        isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                                        color: isPlaying ? Colors.redAccent : Colors.indigoAccent,
                                                        size: 28,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: SliderTheme(
                                                    data: SliderTheme.of(context).copyWith(
                                                      activeTrackColor: Colors.indigoAccent,
                                                      inactiveTrackColor: Colors.indigoAccent.withOpacity(0.2),
                                                      thumbColor: Colors.indigoAccent,
                                                      trackHeight: 4.0,
                                                    ),
                                                    child: Slider(
                                                      value: tick.toDouble(),
                                                      min: 0, max: _maxPlaybackTicks.toDouble(),
                                                      onChanged: _onSliderChanged,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 50,
                                                  child: ValueListenableBuilder<String>(
                                                    valueListenable: _currentTime,
                                                    builder: (context, time, _) {
                                                      return Column(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              const Icon(Icons.access_time_filled_rounded, size: 10, color: Color(0xFF7F8C8D)),
                                                              const SizedBox(width: 4),
                                                              Text(time, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF2C3E50))),
                                                            ],
                                                          ),
                                                          Text('${((tick / _maxPlaybackTicks) * 100).toInt()}%', style: const TextStyle(fontSize: 9, color: Color(0xFF7F8C8D))),
                                                        ],
                                                      );
                                                    }
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))]),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Room Summary', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2C3E50))),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    _StatCard(icon: Icons.route_rounded, label: 'Total Distance', valueNotifier: _currentDistance),
                                    const SizedBox(width: 8),
                                    _StatCard(icon: Icons.timer_rounded, label: 'Duration', valueNotifier: _currentDuration),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    _StatCard(icon: Icons.group_rounded, label: 'Members', value: '${_decodedRoutes.length}'),
                                    const SizedBox(width: 8),
                                    _StatCard(icon: Icons.warning_rounded, label: 'SOS Events', valueNotifier: _currentSos, isAlertNotifier: _currentSos),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                const Text('Participants (Tap to isolate)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF7F8C8D))),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: _decodedRoutes.keys.length,
                                    itemBuilder: (context, index) {
                                      final uid = _decodedRoutes.keys.elementAt(index);
                                      final color = _getColor(uid);
                                      final isSel = _selectedUserId == uid;
                                      return GestureDetector(
                                        onTap: () {
                                          setState(() => _selectedUserId = (_selectedUserId == uid ? null : uid));
                                        },
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          margin: const EdgeInsets.only(right: 12),
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: isSel ? color.withOpacity(0.1) : Colors.white,
                                            border: Border.all(color: isSel ? color : Colors.grey.shade300, width: isSel ? 2 : 1),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                                              const SizedBox(width: 8),
                                              Text(_getDisplayName(uid), style: TextStyle(fontWeight: isSel ? FontWeight.bold : FontWeight.normal, color: isSel ? color : const Color(0xFF34495E))),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final ValueNotifier<String>? valueNotifier;
  final bool isAlert;
  final ValueNotifier<String>? isAlertNotifier;

  const _StatCard({
    required this.icon,
    required this.label,
    this.value,
    this.valueNotifier,
    this.isAlert = false,
    this.isAlertNotifier,
  });

  @override
  Widget build(BuildContext context) {
    if (isAlertNotifier != null) {
      return ValueListenableBuilder<String>(
        valueListenable: isAlertNotifier!,
        builder: (context, val, _) {
          final activeAlert = val != '0';
          return _buildStatic(activeAlert);
        },
      );
    }
    return _buildStatic(isAlert);
  }

  Widget _buildStatic(bool activeAlert) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: activeAlert ? const Color(0xFFFADBD8) : const Color(0xFFF2F4F4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: activeAlert ? const Color(0xFFC0392B) : const Color(0xFF7F8C8D), size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF7F8C8D))),
                  if (valueNotifier != null)
                    ValueListenableBuilder<String>(
                      valueListenable: valueNotifier!,
                      builder: (context, val, _) => Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: activeAlert ? const Color(0xFFC0392B) : const Color(0xFF2C3E50))),
                    )
                  else
                    Text(value ?? '', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: activeAlert ? const Color(0xFFC0392B) : const Color(0xFF2C3E50))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}