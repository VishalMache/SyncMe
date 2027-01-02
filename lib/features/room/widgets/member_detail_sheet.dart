import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';
import '../model/pin_state.dart';
import '../model/room_member_model.dart';

/// "850 m away" or "2.4 km away".
String distanceText(double metres) => metres < 1000
    ? '${metres.toStringAsFixed(0)} m away'
    : '${(metres / 1000).toStringAsFixed(1)} km away';

/// "Last seen 4 min ago" when the position is older than a minute, else null.
String? lastSeenText(Map<String, dynamic> payload, {DateTime? now}) {
  final seen = DateTime.tryParse(payload['timestamp'] as String? ?? '');
  if (seen == null) return null;
  final age = (now ?? DateTime.now()).difference(seen);
  if (age.inMinutes < 1) return null;
  if (age.inMinutes < 60) return 'Last seen ${age.inMinutes} min ago';
  if (age.inHours < 24) return 'Last seen ${age.inHours} h ago';
  return 'Last seen ${age.inDays} d ago';
}

/// Opens Google Maps with the way to a place. Only ever called from a tap,
/// because it hands a position to another app.
Future<void> openDirections(
    ScaffoldMessengerState messenger, double lat, double lng) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'),
      mode: LaunchMode.externalApplication,
    );
  } catch (e) {
    debugPrint('Maps did not open: $e');
  }
  if (!opened) {
    messenger.showSnackBar(
        const SnackBar(content: Text('Google Maps did not open.')));
  }
}

/// Slide-up bottom sheet shown when a member pin is tapped.
class MemberDetailSheet extends StatelessWidget {
  final RoomMemberModel? member;
  final Map<String, dynamic> payload;
  final LatLng? myLatLng;

  const MemberDetailSheet({
    super.key,
    required this.member,
    required this.payload,
    required this.myLatLng,
  });

  // ── Public helper ─────────────────────────────────────────────────────────
  static void show(
    BuildContext context, {
    required RoomMemberModel? member,
    required Map<String, dynamic> payload,
    required LatLng? myLatLng,
  }) {
    showLakeSheet<void>(
      context,
      builder: (_) => MemberDetailSheet(
        member: member,
        payload: payload,
        myLatLng: myLatLng,
      ),
    );
  }

  // ── Derived values ────────────────────────────────────────────────────────
  String get _displayName {
    final name = member?.displayName ?? payload['display_name']?.toString();
    if (name != null && name.trim().isNotEmpty) return name;
    return 'Member';
  }

  String? get _userId => member?.userId ?? payload['user_id']?.toString();

  String? get _avatarUrl => member?.avatarUrl ?? payload['avatar_url']?.toString();

  int? get _batteryPct => (payload['battery_pct'] as num?)?.toInt();

  bool get _isPaused => payload['is_paused'] as bool? ?? false;

  bool get _isSos => payload['is_sos'] as bool? ?? false;

  PinState get _pinState => PinStateX.from(
        payload: payload,
        currentUid: '', // show full info regardless of self
      );

  double? get _lat => (payload['latitude'] as num?)?.toDouble();
  double? get _lng => (payload['longitude'] as num?)?.toDouble();

  String? _distanceLabel() {
    final (lat, lng) = (_lat, _lng);
    if (myLatLng == null || lat == null || lng == null) return null;
    return distanceText(Geolocator.distanceBetween(
        myLatLng!.latitude, myLatLng!.longitude, lat, lng));
  }

  String _statusLabel() {
    if (_isSos) return 'SOS';
    if (_isPaused) return 'Paused';
    switch (_pinState) {
      case PinState.offline:
        return 'Offline';
      default:
        return 'Active';
    }
  }

  Future<void> _call() async {
    final phone = member?.phone;
    if (phone == null || phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = member?.phone != null && member!.phone!.isNotEmpty;
    final firstName = _displayName.trim().split(RegExp(r'\s+')).first;
    // Only the facts we really have go in the status line.
    final status = [
      _statusLabel(),
      ?lastSeenText(payload),
      ?_distanceLabel(),
      if (_batteryPct != null) '$_batteryPct% battery',
    ].join(' · ');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isSos) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.error,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.siren, color: Colors.white, size: 22),
                const SizedBox(width: 12),
                Text('Needs help',
                    style: AppTextStyles.headlineSmall
                        .copyWith(color: Colors.white)),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        Row(
          children: [
            LakeAvatar(
                url: _avatarUrl, id: _userId, name: _displayName, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_displayName,
                      style: AppTextStyles.displayMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(status,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                          color: _isSos
                              ? AppColors.error
                              : AppColors.onSurfaceMuted)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (hasPhone)
          ElevatedButton.icon(
            onPressed: _call,
            icon: const Icon(LucideIcons.phone, size: 20),
            label: Text('Call $firstName',
                maxLines: 1, overflow: TextOverflow.ellipsis),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('$firstName has not shared a phone number.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.onSurfaceMuted)),
          ),
        if (_lat != null && _lng != null) ...[
          const SizedBox(height: 8),
          ElevatedButton.icon(
            style: LakeButtons.quiet,
            // The sheet closes first, so a failure message is not hidden.
            onPressed: () {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.of(context).pop();
              openDirections(messenger, _lat!, _lng!);
            },
            icon: const Icon(LucideIcons.route, size: 20),
            label: const Text('Directions'),
          ),
        ],
        const SizedBox(height: 8),
        ElevatedButton(
          style: LakeButtons.quiet,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
