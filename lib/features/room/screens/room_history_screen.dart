import 'dart:async';
import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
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

  /// The same colour this person has everywhere else in the app.
  Color _getColor(String userId) => AppColors.person(userId);

  String _getDisplayName(String userId) {
    final member = _members[userId];
    final name = member?.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return member == null ? 'Former member' : 'Member';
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
    // A trip over midnight says on which day it ended.
    final nextDay = DateUtils.isSameDay(a, b)
        ? ''
        : ' (${DateFormat('d MMM').format(b)})';
    return '${_two(a.hour)}:${_two(a.minute)} – ${_two(b.hour)}:${_two(b.minute)}$nextDay';
  }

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
            'Distance: ${formatDistance(_distance(_end))}\n'
            'Time: ${formatDuration(_end - _start)} (${_timeRange(_end)})\n'
            'People with a route: ${_tracks.length}',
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
      backgroundColor: AppColors.background,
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
              initialChildSize: 0.5,
              minChildSize: 0.15,
              maxChildSize: 0.85,
              builder: (context, scrollController) => Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: lakeShadow,
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.only(bottom: 32),
                  child: _sheet(),
                ),
              ),
            ),
          ] else
            Padding(
              padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 72),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: Text(widget.roomName,
                        style: AppTextStyles.displayLarge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ),
                  Expanded(
                    child: _isLoading
                        ? ShimmerLoading.list()
                        : _error.isNotEmpty
                            ? ErrorStateWidget(message: _error, onRetry: _load)
                            : const EmptyState(
                                icon: LucideIcons.route,
                                title: 'No route recorded',
                                subtitle:
                                    'Nobody shared a location during this trip, or it is older than 90 days.',
                              ),
                  ),
                ],
              ),
            ),
          // Back and share float over the map.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  LakeRoundButton(
                    icon: LucideIcons.arrowLeft,
                    label: 'Back',
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                  ),
                  if (hasMap)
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
    final selected = _selectedUserId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LakeHandle(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.roomName,
                  style: AppTextStyles.headlineMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              ValueListenableBuilder<double>(
                valueListenable: _time,
                builder: (context, time, _) => _numbers(time),
              ),
              const SizedBox(height: 24),
              Text('Routes', style: AppTextStyles.headlineSmall),
              const SizedBox(height: 8),
            ],
          ),
        ),
        for (final uid in _tracks.keys)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Material(
              color: selected == uid ? AppColors.tint : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  setState(
                      () => _selectedUserId = selected == uid ? null : uid);
                  _fitMap();
                },
                child: Semantics(
                  selected: selected == uid,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          // The dot has the colour of this member's line.
                          Container(
                            width: 12, height: 12,
                            decoration: BoxDecoration(
                                color: _getColor(uid), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(_getDisplayName(uid),
                                style: AppTextStyles.bodyLarge
                                    .copyWith(fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(width: 12),
                          // Average speed while moving, stops left out.
                          Text(
                              [
                                if (_tracks[uid]!.averageSpeed case final v?)
                                  formatSpeed(v),
                                formatDistance(_tracks[uid]!.metres.last),
                              ].join(' · '),
                              style: AppTextStyles.labelLarge
                                  .copyWith(color: AppColors.onSurface)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_members.keys.where((id) => !_tracks.containsKey(id)).length
            case final silent when silent > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
                silent == 1
                    ? '1 member did not share a location.'
                    : '$silent members did not share a location.',
                style: AppTextStyles.bodySmall),
          ),
      ],
    );
  }

  /// The date, the numbers and the playback row for one moment of the trip.
  Widget _numbers(double time) {
    final sos = _tracks.values.fold(0, (sum, t) => sum + t.sosAt(time));
    const line = SizedBox(
        height: 36,
        child: VerticalDivider(
            width: 25, thickness: 1, color: AppColors.border));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            '${DateFormat('d MMM y').format(_date(_start))} · ${_timeRange(time)}',
            style: AppTextStyles.bodySmall),
        const SizedBox(height: 20),
        Row(
          children: [
            _Stat(label: 'Distance', value: formatDistance(_distance(time))),
            line,
            _Stat(label: 'Time', value: formatDuration(time - _start)),
            line,
            _Stat(label: 'People', value: '${_tracks.length}'),
            line,
            _Stat(label: 'SOS', value: '$sos', isAlert: sos > 0),
          ],
        ),
        if (_end > _start)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Row(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _isPlaying,
                  builder: (context, isPlaying, _) => IconButton(
                    onPressed: _togglePlayback,
                    tooltip: isPlaying ? 'Pause' : 'Play',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.onSurface,
                      foregroundColor: Colors.white,
                      fixedSize: const Size.square(48),
                    ),
                    icon: Icon(
                        isPlaying ? LucideIcons.pause : LucideIcons.play,
                        size: 20),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: AppColors.onSurface,
                      inactiveTrackColor: AppColors.border,
                      thumbColor: AppColors.signal,
                      overlayColor: AppColors.row,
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
  }
}

/// One big number with a small word under it.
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
            alignment: Alignment.centerLeft,
            child: Text(value,
                maxLines: 1,
                style: AppTextStyles.displayMedium.copyWith(
                    fontSize: 22,
                    color: isAlert ? AppColors.error : null)),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.bodySmall, maxLines: 1),
        ],
      ),
    );
  }
}
