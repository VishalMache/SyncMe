import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../services/network_quality_service.dart';
import '../services/nearby_service.dart';

class NetworkStatusBanner extends StatelessWidget {
  const NetworkStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final qualityService = context.read<NetworkQualityService>();
    final nearbyService = context.read<NearbyService>();

    return StreamBuilder<NetworkQuality>(
      stream: qualityService.onQualityChanged,
      initialData: qualityService.currentQuality,
      builder: (context, snapshot) {
        final quality = snapshot.data ?? NetworkQuality.offline;
        
        Color bgColor;
        String text;
        IconData icon;

        switch (quality) {
          case NetworkQuality.excellent:
          case NetworkQuality.good:
            return const SizedBox.shrink(); // Hide if good/excellent
          case NetworkQuality.poor:
            bgColor = Colors.orange;
            text = 'POOR SIGNAL — Syncing may be slow';
            icon = Icons.signal_cellular_connected_no_internet_4_bar;
            break;
          case NetworkQuality.offline:
            bgColor = Colors.red;
            text = 'OFFLINE — Tracking locally';
            icon = Icons.cloud_off;
            break;
        }

        if (quality != NetworkQuality.offline) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: double.infinity,
            color: bgColor,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 14),
                const SizedBox(width: 8),
                Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }

        // When offline, we check nearby peer count
        return StreamBuilder<int>(
          stream: nearbyService.peerCountUpdates,
          initialData: nearbyService.connectedPeerCount,
          builder: (context, peerSnapshot) {
            final peers = peerSnapshot.data ?? 0;
            
            if (peers > 0) {
              bgColor = Colors.blue;
              text = 'OFFLINE — $peers peer${peers > 1 ? 's' : ''} connected via Mesh';
              icon = Icons.bluetooth_connected;
            } else {
              bgColor = Colors.red;
              text = 'OFFLINE — Searching for peers...';
              icon = Icons.bluetooth_searching;
            }

            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              color: bgColor,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 14),
                  const SizedBox(width: 8),
                  Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
