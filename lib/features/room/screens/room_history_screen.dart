import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utils/route_utils.dart';
import '../model/room_member_model.dart';
import '../repository/room_repository.dart';
import '../repository/route_repository.dart';
import '../../../core/utils/api_errors.dart';
import '../../../core/widgets/shimmer_loading.dart' show ErrorStateWidget;
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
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

  Map<String, RouteTrack> _tracks = {};
  Map<String, RoomMemberModel> _members = {};

  /// First and last recorded moment of the trip, in seconds since 1970.
  double _start = 0;
  double _end = 0;

  /// The moment on screen. Every member is shown where they were at that time.
  final _time = ValueNotifier<double>(0);
  final _isPlaying = ValueNotifier<bool>(false);
  Timer? _timer;

  /// Playing the whole trip takes this long.
  static const _playSeconds = 30;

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
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _mapController?.dispose();
    _isPlaying.dispose();
    _time.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });
    final routes = context.read<RouteRepository>();
    final rooms = context.read<RoomRepository>();
    try {
      final tracks = await routes.getTracks(widget.roomId);
      final members = await rooms.getAllMembers(widget.roomId);
      if (!mounted) return;
      setState(() {
        _tracks = tracks;
        _members = {for (final m in members) m.userId: m};
        if (tracks.isNotEmpty) {
          _start = tracks.values.map((t) => t.times.first).reduce(math.min);
          _end = tracks.values.map((t) => t.times.last).reduce(math.max);
          _time.value = _end; // The whole route first.
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _isLoading = false;
      });
    }
  }

  void _fitMap() {
    final selected = _tracks[_selectedUserId];
    final bounds = boundsOf(selected?.points ??
        [for (final track in _tracks.values) ...track.points]);
    if (bounds != null) {
      _mapController?.animateCamera(CameraUpdate.newLatLngBounds(bounds, 50));
    }
  }

  Color _getColor(String userId) {
    final index = _tracks.keys.toList().indexOf(userId);
    return _palette[(index < 0 ? 0 : index) % _palette.length];
  }

  String _getDisplayName(String userId) =>
      _members[userId]?.displayName ?? 'Former member';

  void _togglePlayback() {
    _timer?.cancel();
    if (_isPlaying.value) {
      _isPlaying.value = false;
      return;
    }
    if (_time.value >= _end) _time.value = _start;
    _isPlaying.value = true;
    const step = Duration(milliseconds: 50);
    final seconds =
        (_end - _start) * step.inMilliseconds / (_playSeconds * 1000);
    _timer = Timer.periodic(step, (timer) {
      _time.value = math.min(_time.value + seconds, _end);
      if (_time.value >= _end) {
        timer.cancel();
        _isPlaying.value = false;
      }
    });
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static DateTime _date(double seconds) =>
      DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round());

  String _timeRange(double until) {
    final a = _date(_start), b = _date(until);
    return '${_two(a.hour)}:${_two(a.minute)} - ${_two(b.hour)}:${_two(b.minute)}';
  }

  static String _km(double metres) => '${(metres / 1000).toStringAsFixed(1)} km';

  /// The longest route. Adding up all members would count one trip many times.
  double _distance(double until) =>
      _tracks.values.map((t) => t.metresAt(until)).fold(0, math.max);

  Future<void> _shareSnapshot() async {
    try {
      final image = await _mapController?.takeSnapshot();
      if (image == null) return;
      await Share.shareXFiles(
        [XFile.fromData(image, mimeType: 'image/png', name: 'route.png')],
        text: 'Our trip on SyncMe: ${widget.roomName}\n'
            'Distance: ${_km(_distance(_end))}\n'
            'Time: ${_timeRange(_end)}\n'
            'Members: ${_tracks.length}',
      );
    } catch (e) {
      debugPrint('Snapshot was not shared: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('The picture could not be shared.')));
      }
    }
  }

  Set<Polyline> _buildPolylines(double time) {
    final lines = <Polyline>{};
    for (final MapEntry(key: uid, value: track) in _tracks.entries) {
      final points = track.pathAt(time);
      if (points.length < 2) continue;
      final selected = _selectedUserId == uid;
      final faded = _selectedUserId != null && !selected;
      lines.add(Polyline(
        polylineId: PolylineId(uid),
        points: points,
        color: _getColor(uid).withValues(alpha: faded ? 0.2 : 1),
        width: selected ? 6 : 4,
        zIndex: selected ? 2 : 1,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      ));
    }
    return lines;
  }

  Set<Marker> _buildMarkers(double time) => {
        for (final MapEntry(key: uid, value: track) in _tracks.entries)
          if (_selectedUserId == null || _selectedUserId == uid)
            if (track.positionAt(time) case final position?)
              Marker(
                markerId: MarkerId(uid),
                position: position,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                    HSLColor.fromColor(_getColor(uid)).hue),
                infoWindow: InfoWindow(title: _getDisplayName(uid)),
              ),
      };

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
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: Column(
          children: [
            const Text('Route history', style: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold)),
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
              ? ErrorStateWidget(message: _error, onRetry: _load)
              : _tracks.isEmpty
                  ? EmptyState(
                      icon: Icons.history_toggle_off_rounded,
                      title: 'No Route History',
                      subtitle: 'Nobody shared a location during this trip, or it is older than 90 days.',
                    )
                  : Stack(
                      children: [
                        // Full Screen Map Background
                        Positioned.fill(
                          child: ValueListenableBuilder<double>(
                                valueListenable: _time,
                                builder: (context, time, _) {
                                  return GoogleMap(
                                    initialCameraPosition: CameraPosition(target: _tracks.values.first.points.first, zoom: 13),
                                    polylines: _buildPolylines(time),
                                    markers: _buildMarkers(time),
                                    onMapCreated: (c) {
                                      _mapController = c;
                                      _fitMap();
                                    },
                                    mapType: MapType.normal,
                                    zoomControlsEnabled: false,
                                    myLocationButtonEnabled: false,
                                    compassEnabled: false,
                                    zoomGesturesEnabled: true,
                                    scrollGesturesEnabled: true,
                                  );
                                },
                          ),
                        ),
                        // Floating Play Button
                        if (_end > _start)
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
                                    ValueListenableBuilder<double>(
                                      valueListenable: _time,
                                      builder: (context, time, _) {
                                        final day = _date(_start);
                                        final dateStr = '${day.day}/${day.month}/${day.year}';
                                        final timeRange = _timeRange(time);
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
                                    ValueListenableBuilder<double>(
                                      valueListenable: _time,
                                      builder: (context, time, _) {
                                        final sos = _tracks.values.fold(0, (sum, t) => sum + t.sosAt(time));
                                        final minutes = (time - _start) ~/ 60;
                                        return Row(
                                          children: [
                                            _StatCard(icon: Icons.location_on_rounded, label: 'Distance', value: _km(_distance(time))),
                                            _StatCard(icon: Icons.timer_rounded, label: 'Time', value: '${minutes ~/ 60}h ${minutes % 60}m'),
                                            _StatCard(icon: Icons.group_rounded, label: 'Members', value: '${_tracks.length}'),
                                            _StatCard(icon: Icons.emergency_rounded, label: 'SOS', value: '$sos', isAlert: sos > 0),
                                          ],
                                        );
                                      },
                                    ),
                                    const SizedBox(height: AppSizes.spacingXL),

                                    // Playback Controls
                                    if (_end > _start) ...[
                                      ValueListenableBuilder<double>(
                                        valueListenable: _time,
                                        builder: (context, time, _) {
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
                                                value: time.clamp(_start, _end),
                                                min: _start, max: _end,
                                                onChanged: (value) => _time.value = value,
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
                                    ..._tracks.keys.map((uid) {
                                       final color = _getColor(uid);
                                       final name = _getDisplayName(uid);
                                       final distance = _km(_tracks[uid]!.metres.last);
                                       final isSel = _selectedUserId == uid;
                                       return GestureDetector(
                                         onTap: () {
                                           setState(() {
                                              _selectedUserId = (_selectedUserId == uid ? null : uid);
                                           });
                                           _fitMap();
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
  final String value;
  final bool isAlert;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    this.isAlert = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isAlert ? AppColors.error.withOpacity(0.08) : AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isAlert ? AppColors.error.withOpacity(0.2) : AppColors.primary.withOpacity(0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isAlert ? AppColors.error : AppColors.primary, size: 24),
            const SizedBox(height: 12),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black)),
            const SizedBox(height: 4),
            FittedBox(child: Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF7F8C8D), fontWeight: FontWeight.bold))),
          ],
        ),
      ),
    );
  }
}