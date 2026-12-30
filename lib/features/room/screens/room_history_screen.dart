import 'dart:async';
import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utils/route_utils.dart';
import '../model/room_member_model.dart';
import '../repository/room_repository.dart';
import '../repository/route_repository.dart';
import '../../../core/utils/api_errors.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/widgets/lake.dart';
import '../../../core/constants/app_text_styles.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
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

  String _getDisplayName(String userId) {
    final name = _members[userId]?.displayName?.trim() ?? '';
    return name.isEmpty ? 'Former member' : name;
  }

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
    final hasMap = !_isLoading && _error.isEmpty && _tracks.isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.surfaceVariant,
      body: Stack(
        children: [
          if (hasMap) ...[
            Positioned.fill(
              child: ValueListenableBuilder<double>(
                valueListenable: _time,
                builder: (context, time, _) => GoogleMap(
                  initialCameraPosition: CameraPosition(
                      target: _tracks.values.first.points.first, zoom: 13),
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
                ),
              ),
            ),
            DraggableScrollableSheet(
              initialChildSize: 0.45,
              minChildSize: 0.15,
              maxChildSize: 0.85,
              builder: (context, scrollController) => Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                  boxShadow: lakeShadow,
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  child: _sheet(),
                ),
              ),
            ),
          ] else
            Padding(
              padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 68),
              child: _isLoading
                  ? ShimmerLoading.list()
                  : _error.isNotEmpty
                      ? ErrorStateWidget(message: _error, onRetry: _load)
                      : const EmptyState(
                          icon: LucideIcons.history,
                          title: 'No Route History',
                          subtitle:
                              'Nobody shared a location during this trip, or it is older than 90 days.',
                        ),
            ),
          // Round white buttons and the title float over the map.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  LakeRoundButton(
                    icon: LucideIcons.arrowLeft,
                    label: 'Back',
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                  ),
                  Flexible(
                    child: Container(
                      height: 48,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: hasMap
                          ? BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: lakeShadow,
                            )
                          : null,
                      child: Center(
                        widthFactor: 1,
                        child: Text('Route history',
                            style: AppTextStyles.headlineSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  LakeRoundButton(
                    icon: LucideIcons.share2,
                    label: 'Share',
                    onTap: _shareSnapshot,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// What is inside the white sheet: name, numbers, slider and the routes.
  Widget _sheet() {
    final day = _date(_start);
    final selected = _selectedUserId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LakeHandle(),
        Text(widget.roomName,
            style: AppTextStyles.headlineMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        ValueListenableBuilder<double>(
          valueListenable: _time,
          builder: (context, time, _) {
            final sos = _tracks.values.fold(0, (sum, t) => sum + t.sosAt(time));
            final minutes = (time - _start) ~/ 60;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    '${day.day}/${day.month}/${day.year} · ${_timeRange(time)}',
                    style: AppTextStyles.bodySmall),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Stat(label: 'Distance', value: _km(_distance(time))),
                    _Stat(
                        label: 'Time',
                        value: '${minutes ~/ 60}h ${minutes % 60}m'),
                    _Stat(label: 'Members', value: '${_tracks.length}'),
                    _Stat(label: 'SOS', value: '$sos', isAlert: sos > 0),
                  ],
                ),
                if (_end > _start)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        ValueListenableBuilder<bool>(
                          valueListenable: _isPlaying,
                          builder: (context, isPlaying, _) => IconButton(
                            onPressed: _togglePlayback,
                            tooltip: isPlaying ? 'Pause' : 'Play',
                            color: AppColors.onSurface,
                            constraints: const BoxConstraints(
                                minWidth: 48, minHeight: 48),
                            icon: Icon(
                                isPlaying
                                    ? LucideIcons.pause
                                    : LucideIcons.play,
                                size: 24),
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: AppColors.primary,
                              inactiveTrackColor: AppColors.border,
                              thumbColor: AppColors.primary,
                              trackHeight: 4,
                            ),
                            child: Slider(
                              value: time.clamp(_start, _end),
                              min: _start,
                              max: _end,
                              onChanged: (value) => _time.value = value,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
            selected == null
                ? 'Member Routes'
                : 'Selected route · ${_getDisplayName(selected)}',
            style: AppTextStyles.headlineMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        for (final uid in _tracks.keys)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LakeRow(
              // The dot has the colour of this member's line on the map.
              leading: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                    color: _getColor(uid), shape: BoxShape.circle),
              ),
              title: _getDisplayName(uid),
              subtitle: _km(_tracks[uid]!.metres.last),
              color: selected == uid ? AppColors.tint : AppColors.row,
              trailing: Icon(
                  selected == uid ? LucideIcons.check : LucideIcons.chevronRight,
                  color: AppColors.onSurfaceMuted,
                  size: 20),
              onTap: () {
                setState(
                    () => _selectedUserId = selected == uid ? null : uid);
                _fitMap();
              },
            ),
          ),
      ],
    );
  }
}

/// One number with a small word under it.
class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final bool isAlert;

  const _Stat({required this.label, required this.value, this.isAlert = false});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: AppTextStyles.headlineMedium
                    .copyWith(color: isAlert ? AppColors.error : null)),
          ),
          Text(label, style: AppTextStyles.bodySmall, maxLines: 1),
        ],
      ),
    );
  }
}
