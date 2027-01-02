import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../services/connectivity_service.dart';
import '../services/nearby_service.dart';

/// Slim yellow strip with an icon and one line about the connection.
class LakeNotice extends StatelessWidget {
  final IconData icon;
  final String text;
  const LakeNotice({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.notice,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.onSurface, size: 16),
            const SizedBox(width: 8),
            Flexible(
              child: Text(text,
                  style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.onSurface, fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      );
}

/// Tells the user when the signal is poor or gone. Shows nothing when it is good.
class NetworkStatusBanner extends StatelessWidget {
  const NetworkStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final qualityService = context.read<ConnectivityService>();
    final nearbyService = context.read<NearbyService>();

    return StreamBuilder<NetworkQuality>(
      stream: qualityService.onQualityChanged,
      initialData: qualityService.currentQuality,
      builder: (context, snapshot) {
        switch (snapshot.data ?? NetworkQuality.offline) {
          case NetworkQuality.good:
            return const SizedBox.shrink();
          case NetworkQuality.poor:
            return const SizedBox(
              width: double.infinity,
              child: LakeNotice(
                  icon: LucideIcons.signalLow,
                  text: 'Poor signal — Syncing may be slow'),
            );
          case NetworkQuality.offline:
            // Offline: say if other phones are near over Bluetooth.
            return StreamBuilder<int>(
              stream: nearbyService.peerCountUpdates,
              initialData: nearbyService.connectedPeerCount,
              builder: (context, peerSnapshot) {
                final peers = peerSnapshot.data ?? 0;
                return SizedBox(
                  width: double.infinity,
                  child: peers > 0
                      ? LakeNotice(
                          icon: LucideIcons.bluetoothConnected,
                          text:
                              'Offline — $peers peer${peers > 1 ? 's' : ''} nearby')
                      : const LakeNotice(
                          icon: LucideIcons.bluetoothSearching,
                          text: 'Offline — Your route is saved on this phone'),
                );
              },
            );
        }
      },
    );
  }
}
