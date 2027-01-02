import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import '../services/connectivity_service.dart';
import 'lake.dart';
import 'network_status_banner.dart';

/// Puts a small notice at the top of every screen while there is no internet.
class OfflineBanner extends StatelessWidget {
  final ConnectivityService connectivityService;
  final Widget child;

  /// False on the live map, which has its own notice with more detail.
  final bool show;

  const OfflineBanner({
    super.key,
    required this.connectivityService,
    required this.child,
    this.show = true,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: connectivityService.onConnectivityChanged,
      initialData: connectivityService.isConnected,
      builder: (context, snapshot) {
        final isOnline = snapshot.data ?? true;
        return Stack(
          children: [
            child,
            if (!isOnline && show)
              Positioned(
                top: MediaQuery.of(context).padding.top + 4,
                left: 20,
                right: 20,
                // Taps go through to the buttons under the notice.
                child: const IgnorePointer(
                  child: Center(
                    child: Material(
                      type: MaterialType.transparency,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                          boxShadow: lakeShadow,
                        ),
                        child: LakeNotice(
                            icon: LucideIcons.wifiOff,
                            text: 'No internet connection'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
