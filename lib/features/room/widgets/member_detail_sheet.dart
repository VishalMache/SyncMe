import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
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
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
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

  String? get _avatarUrl => member?.avatarUrl ?? payload['avatar_url']?.toString();

  int? get _batteryPct => (payload['battery_pct'] as num?)?.toInt();

  bool get _isPaused => payload['is_paused'] as bool? ?? false;

  bool get _isSos => payload['is_sos'] as bool? ?? false;

  PinState get _pinState => PinStateX.from(
        payload: payload,
        currentUid: '', // show full info regardless of self
      );

  String _distanceLabel() {
    if (myLatLng == null) return '—';
    final lat = (payload['latitude'] as num?)?.toDouble();
    final lng = (payload['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return '—';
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

  Color _statusColor() {
    if (_isSos) return const Color(0xFFC0392B);
    if (_isPaused) return const Color(0xFF7F8C8D);
    if (_pinState == PinState.offline) return const Color(0xFF95A5A6);
    return const Color(0xFF27AE60);
  }

  Color _batteryColor() {
    final level = _batteryPct ?? 100;
    if (level <= 20) return const Color(0xFFC0392B);
    if (level <= 50) return const Color(0xFFF39C12);
    return const Color(0xFF27AE60);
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
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // drag handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              children: [
                // ── Avatar + name row ─────────────────────────────────────
                Row(
                  children: [
                    _Avatar(url: _avatarUrl, name: _displayName, size: 56),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Status badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _statusColor().withAlpha(25),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _statusLabel(),
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _statusColor(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // ── Stats row ─────────────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _Stat(
                      icon: Icons.place_rounded,
                      iconColor: const Color(0xFFFF8A65),
                      label: _distanceLabel(),
                      sublabel: 'Distance',
                    ),
                    _StatDivider(),
                    _Stat(
                      icon: Icons.battery_std_rounded,
                      iconColor: _batteryColor(),
                      label: _batteryPct == null ? '—' : '$_batteryPct%',
                      sublabel: 'Battery',
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Call button ───────────────────────────────────────────
                if (member?.phone != null && member!.phone!.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _call,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF27AE60),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.phone_rounded, size: 20),
                      label: Text(
                        'Call ${_displayName.split(' ').first}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;

  const _Avatar({required this.url, required this.name, required this.size});

  String _initials() {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFFF8A65),
      backgroundImage: url != null ? NetworkImage(url!) : null,
      child: url == null
          ? Text(
              _initials(),
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.3,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String sublabel;

  const _Stat({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.sublabel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 24),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Color(0xFF2C3E50),
          ),
        ),
        Text(
          sublabel,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: Color(0xFF7F8C8D),
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(height: 40, width: 1, color: Colors.grey[200]);
  }
}
