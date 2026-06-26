import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/route_utils.dart';
import '../model/room_member_model.dart';
import '../model/route_log_model.dart';
import '../repository/route_repository.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/empty_state.dart';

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
  final ValueNotifier<double> _playbackTick = ValueNotifier<double>(0.0);
  
  // Synchronized Statistics Notifiers
  final ValueNotifier<String> _currentDistance = ValueNotifier<String>('0.0 km');
  final ValueNotifier<String> _currentDuration = ValueNotifier<String>('0m');
  final ValueNotifier<String> _currentTime = ValueNotifier<String>('--:--');
  final ValueNotifier<String> _currentSos = ValueNotifier<String>('0');
  
  Timer? _playbackTimer;
  int _maxPlaybackTicks = 0;

  // Selected member for highlighting
  String? _selectedUserId;

  DateTime? _roomStartedAt;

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

      final roomData = await Supabase.instance.client
          .from('rooms')
          .select('started_at')
          .eq('id', widget.roomId)
          .maybeSingle();

      for (final raw in rawMembers) {
        final dynamic userDataRaw = raw['users'];
        Map<String, dynamic> userData = {};

        if (userDataRaw is Map) {
          userData = Map<String, dynamic>.from(userDataRaw);
        } else if (userDataRaw is List && userDataRaw.isNotEmpty) {
          userData = Map<String, dynamic>.from(userDataRaw.first as Map);
        }

        final m = RoomMemberModel.fromJson({
          ...raw,
          'display_name': userData['display_name'] ?? 'SyncUp User',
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
          _roomStartedAt = roomData != null
              ? DateTime.tryParse(roomData['started_at'] as String? ?? '')
              : null;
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
      if (_playbackTick.value >= _maxPlaybackTicks.toDouble()) {
        _playbackTick.value = 0.0;
      }
      _startPlayback();
    }
  }

  void _startPlayback() {
    if (_maxPlaybackTicks == 0) return;
    _isPlaying.value = true;
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      double nextTick = _playbackTick.value + 0.04;
      if (nextTick >= _maxPlaybackTicks.toDouble()) {
        nextTick = _maxPlaybackTicks.toDouble();
        timer.cancel();
        _isPlaying.value = false;
      }
      _playbackTick.value = nextTick;
      _updateDisplayStats(_playbackTick.value);
    });
  }

  Future<void> _shareSnapshot() async {
    if (_mapController == null) return;
    
    try {
      // 1. Take Map Snapshot
      final Uint8List? imageBytes = await _mapController!.takeSnapshot();
      if (imageBytes == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to capture map.')));
        return;
      }
      
      // Compute full time range
      String timeRangeStr = '--:--';
      DateTime? earliest, latest;
      for (final log in _logs) {
        if (log.path.isEmpty) continue;
        final firstTs = DateTime.tryParse(log.path.first['ts'] as String? ?? '');
        final lastTs = DateTime.tryParse(log.path.last['ts'] as String? ?? '');
        if (firstTs != null && (earliest == null || firstTs.isBefore(earliest))) earliest = firstTs;
        if (lastTs != null && (latest == null || lastTs.isAfter(latest))) latest = lastTs;
      }
      if (earliest != null && latest != null) {
        final startLocal = earliest.toLocal();
        final endLocal = latest.toLocal();
        timeRangeStr = '${startLocal.hour.toString().padLeft(2, '0')}:${startLocal.minute.toString().padLeft(2, '0')} - ${endLocal.hour.toString().padLeft(2, '0')}:${endLocal.minute.toString().padLeft(2, '0')}';
      }

      // Compute full distance
      double fullDistance = 0.0;
      for (final path in _decodedRoutes.values) {
        fullDistance += RouteUtils.calculateTotalDistance(path);
      }
      final fullDistanceStr = '${(fullDistance / 1000.0).toStringAsFixed(1)} km';

      // 2. Prepare text
      final members = _decodedRoutes.length;
      final text = 'Check out my trek on SyncUp!\nRoute: ${widget.roomName}\nDistance: $fullDistanceStr\nTime: $timeRangeStr\nMembers: $members';
      
      // 3. Share using share_plus
      final xFile = XFile.fromData(
        imageBytes, 
        mimeType: 'image/png', 
        name: 'route_snapshot.png',
      );
      
      await Share.shareXFiles([xFile], text: text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to share: $e')));
      }
    }
  }

  void _updateDisplayStats(double tick) {
    if (_decodedRoutes.isEmpty) return;

    final isPlaying = _isPlaying.value;
    // When tick==0 and not playing (initial full-route view), show full path stats.
    // When tick>0 or actively playing, show stats up to the current playback position.
    final isScrubbing = isPlaying || tick > 0;
    final sourceRoutes = isScrubbing ? _getPlaybackRoutes(tick) : _decodedRoutes;

    double totalMeters = 0;
    int sosCount = 0;
    DateTime? firstTs;
    DateTime? currentTs;

    for (final path in sourceRoutes.values) {
      totalMeters += RouteUtils.calculateTotalDistance(path);
    }

    for (final log in _logs) {
      if (log.path.isEmpty) continue;

      // If scrubbing: use the playback tick clamped to this log's length.
      // If showing full route: use the actual last index of this log.
      final int currentIdx = isScrubbing
          ? (tick.floor() < log.path.length ? tick.floor() : log.path.length - 1)
          : log.path.length - 1;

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
      final startLocal = firstTs.toLocal();
      final currentLocal = currentTs.toLocal();
      final timeStr = '${startLocal.hour.toString().padLeft(2, '0')}:${startLocal.minute.toString().padLeft(2, '0')} - ${currentLocal.hour.toString().padLeft(2, '0')}:${currentLocal.minute.toString().padLeft(2, '0')}';
      _currentDuration.value = timeStr;
      _currentTime.value = timeStr;
    } else {
      _currentDuration.value = '--:-- - --:--';
      _currentTime.value = '--:-- - --:--';
    }
  }

  void _onSliderChanged(double value) {
    _playbackTick.value = value;
    _updateDisplayStats(value);
  }

  Map<String, List<LatLng>> _getPlaybackRoutes(double currentTick) {
    final newPlaybacks = <String, List<LatLng>>{};
    for (final entry in _decodedRoutes.entries) {
      final path = entry.value;
      if (path.isEmpty) continue;
      
      int floorTick = currentTick.floor();
      double remainder = currentTick - floorTick;
      
      if (floorTick >= path.length - 1) {
        newPlaybacks[entry.key] = List.from(path);
      } else {
        final subPath = path.sublist(0, floorTick + 1);
        LatLng p1 = path[floorTick];
        LatLng p2 = path[floorTick + 1];
        LatLng interp = LatLng(
           p1.latitude + (p2.latitude - p1.latitude) * remainder,
           p1.longitude + (p2.longitude - p1.longitude) * remainder,
        );
        subPath.add(interp);
        newPlaybacks[entry.key] = subPath;
      }
    }
    return newPlaybacks;
  }

  Set<Polyline> _buildPolylines(double tick, bool isPlaying) {
    // Show full decoded routes when at tick 0 and not playing (static history view).
    // Use playback-sliced routes when scrubbing or playing.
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

  Set<Marker> _buildMarkers(double tick, bool isPlaying) {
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

  String _getMemberDistance(String uid) {
    if (!_decodedRoutes.containsKey(uid)) return '0.0 km';
    double m = RouteUtils.calculateTotalDistance(_decodedRoutes[uid]!);
    return '${(m / 1000.0).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            const Text('Trek Route History', style: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold)),
            Text('Room ID: #${widget.roomId.substring(0, 8).toUpperCase()}', style: const TextStyle(color: AppColors.primary, fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded, color: AppColors.primary),
            onPressed: _shareSnapshot,
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error.isNotEmpty
              ? Center(child: Text(_error))
              : _logs.isEmpty
                  ? EmptyState(
                      icon: Icons.history_toggle_off_rounded,
                      title: 'No Route History',
                      subtitle: 'Once this trek session concludes, you will see the full route and member statistics here.',
                    )
                  : Stack(
                      children: [
                        // Full Screen Map Background
                        Positioned.fill(
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _isPlaying,
                            builder: (context, isPlaying, _) {
                              return ValueListenableBuilder<double>(
                                valueListenable: _playbackTick,
                                builder: (context, tick, _) {
                                  return GoogleMap(
                                    initialCameraPosition: const CameraPosition(target: LatLng(0, 0), zoom: 2),
                                    polylines: _buildPolylines(tick, isPlaying),
                                    markers: _buildMarkers(tick, isPlaying),
                                    onMapCreated: (c) {
                                      _mapController = c;
                                      _fitMapToBounds();
                                    },
                                    mapType: MapType.normal,
                                    zoomControlsEnabled: false,
                                    myLocationButtonEnabled: false,
                                    compassEnabled: false,
                                    zoomGesturesEnabled: true,
                                    scrollGesturesEnabled: true,
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        // Floating Play Button
                        if (_maxPlaybackTicks > 0)
                          Positioned(
                            top: 16,
                            right: 16,
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _isPlaying,
                              builder: (context, isPlaying, _) {
                                return FloatingActionButton(
                                  backgroundColor: Colors.white,
                                  onPressed: _togglePlayback,
                                  child: Icon(
                                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: AppColors.primary,
                                  ),
                                );
                              }
                            ),
                          ),
                        // Draggable Bottom Sheet for Stats and Controls
                        DraggableScrollableSheet(
                          initialChildSize: 0.35,
                          minChildSize: 0.15,
                          maxChildSize: 0.85,
                          builder: (context, scrollController) {
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 20,
                                    offset: const Offset(0, -5),
                                  )
                                ],
                              ),
                              child: SingleChildScrollView(
                                controller: scrollController,
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.all(AppSizes.spacingL),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Drag Handle
                                    Center(
                                      child: Container(
                                        width: 40,
                                        height: 5,
                                        margin: const EdgeInsets.only(bottom: 20),
                                        decoration: BoxDecoration(
                                          color: Colors.grey[300],
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                    Text(widget.roomName, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.secondary)),
                                    const SizedBox(height: 4),
                                    ValueListenableBuilder<String>(
                                      valueListenable: _currentDuration,
                                      builder: (context, timeRange, _) {
                                        final dateStr = _roomStartedAt != null
                                            ? '${_roomStartedAt!.toLocal().day}/${_roomStartedAt!.toLocal().month}/${_roomStartedAt!.toLocal().year}'
                                            : (_logs.isNotEmpty && _logs.first.path.isNotEmpty)
                                                ? '${DateTime.parse(_logs.first.path.first['ts'] as String).toLocal().day}/${DateTime.parse(_logs.first.path.first['ts'] as String).toLocal().month}/${DateTime.parse(_logs.first.path.first['ts'] as String).toLocal().year}'
                                                : 'Unknown date';
                                        return Row(
                                          children: [
                                            Text(dateStr, style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 14)),
                                            const SizedBox(width: 8),
                                            Container(width: 6, height: 6, decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.5), shape: BoxShape.circle)),
                                            const SizedBox(width: 8),
                                            Text(timeRange, style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 14)),
                                          ],
                                        );
                                      }
                                    ),
                                    const SizedBox(height: AppSizes.spacingL),

                                    // Stats Row
                                    Row(
                                      children: [
                                        _StatCard(icon: Icons.location_on_rounded, label: 'DIST', valueNotifier: _currentDistance),
                                        _StatCard(icon: Icons.timer_rounded, label: 'TIME', valueNotifier: _currentTime),
                                        _StatCard(icon: Icons.group_rounded, label: 'MEMB', value: '${_decodedRoutes.length}'),
                                        _StatCard(icon: Icons.emergency_rounded, label: 'SOS', valueNotifier: _currentSos, isAlertNotifier: _currentSos),
                                      ],
                                    ),
                                    const SizedBox(height: AppSizes.spacingXL),

                                    // Playback Controls
                                    if (_maxPlaybackTicks > 0) ...[
                                      ValueListenableBuilder<double>(
                                        valueListenable: _playbackTick,
                                        builder: (context, tick, _) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(20),
                                              border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                                            ),
                                            child: SliderTheme(
                                              data: SliderTheme.of(context).copyWith(
                                                activeTrackColor: AppColors.primary,
                                                inactiveTrackColor: AppColors.primary.withOpacity(0.3),
                                                thumbColor: AppColors.primary,
                                                trackHeight: 4.0,
                                              ),
                                              child: Slider(
                                                value: tick,
                                                min: 0, max: _maxPlaybackTicks.toDouble(),
                                                onChanged: _onSliderChanged,
                                              ),
                                            ),
                                          );
                                        }
                                      ),
                                      const SizedBox(height: AppSizes.spacingXL),
                                    ],

                                    // Member Routes
                                    Row(
                                      children: [
                                        const Icon(Icons.route_rounded, color: AppColors.primary),
                                        const SizedBox(width: 8),
                                        const Text('Member Routes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.secondary)),
                                      ],
                                    ),
                                    const SizedBox(height: AppSizes.spacingM),
                                    ..._decodedRoutes.keys.map((uid) {
                                       final color = _getColor(uid);
                                       final name = _getDisplayName(uid);
                                       final distance = _getMemberDistance(uid);
                                       final isSel = _selectedUserId == uid;
                                       return GestureDetector(
                                         onTap: () {
                                           setState(() {
                                              _selectedUserId = (_selectedUserId == uid ? null : uid);
                                              // Refit bounds when selecting a specific user
                                              if (_selectedUserId != null && _mapController != null) {
                                                final singleRoute = {_selectedUserId!: _decodedRoutes[_selectedUserId!]!};
                                                final bounds = RouteUtils.getCameraBounds(singleRoute);
                                                if (bounds != null) {
                                                  _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
                                                }
                                              } else {
                                                _fitMapToBounds();
                                              }
                                           });
                                         },
                                         child: AnimatedContainer(
                                           duration: const Duration(milliseconds: 200),
                                           margin: const EdgeInsets.only(bottom: 12),
                                           padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                           decoration: BoxDecoration(
                                             color: Colors.white,
                                             borderRadius: BorderRadius.circular(16),
                                             border: Border.all(color: isSel ? color : Colors.transparent, width: 2),
                                             boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
                                           ),
                                           child: Row(
                                             children: [
                                               Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                                               const SizedBox(width: 12),
                                               Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                                               Text(distance, style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 14)),
                                             ],
                                           ),
                                         ),
                                       );
                                    }),
                                    const SizedBox(height: 40),
                                  ],
                                ),
                              ),
                            );
                          },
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
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: activeAlert ? AppColors.error.withOpacity(0.08) : AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: activeAlert ? AppColors.error.withOpacity(0.2) : AppColors.primary.withOpacity(0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: activeAlert ? AppColors.error : AppColors.primary, size: 24),
            const SizedBox(height: 12),
            if (valueNotifier != null)
              ValueListenableBuilder<String>(
                valueListenable: valueNotifier!,
                builder: (context, val, _) => Text(val, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black)),
              )
            else
              Text(value ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF7F8C8D), fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}