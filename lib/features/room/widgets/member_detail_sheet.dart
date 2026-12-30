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

  String? _distanceLabel() {
    if (myLatLng == null) return null;
    final lat = (payload['latitude'] as num?)?.toDouble();
    final lng = (payload['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    final metres = Geolocator.distanceBetween(
      myLatLng!.latitude,
      myLatLng!.longitude,
      lat,
      lng,
    );
    if (metres < 1000) {
      return '${metres.toStringAsFixed(0)} m away';
    }
    return '${(metres / 1000).toStringAsFixed(1)} km away';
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
    // Only the facts we really have go in the status line.
    final status = [
      _statusLabel(),
      ?_distanceLabel(),
      if (_batteryPct != null) '$_batteryPct% battery',
    ].join(' · ');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            LakeAvatar(url: _avatarUrl, id: _userId, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Text(_displayName,
                  style: AppTextStyles.displayLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(status,
            style: AppTextStyles.bodyLarge.copyWith(
                color: _isSos ? AppColors.error : AppColors.onSurfaceMuted)),
        const SizedBox(height: 20),
        if (hasPhone)
          ElevatedButton.icon(
            onPressed: _call,
            icon: const Icon(LucideIcons.phone, size: 20),
            label: Text('Call ${_displayName.split(' ').first}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        const SizedBox(height: 4),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.onSurface,
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
