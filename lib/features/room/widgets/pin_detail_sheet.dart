import '../../../core/utils/api_errors.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../bloc/map_bloc.dart';
import '../model/shared_pin_model.dart';
import '../repository/pin_repository.dart';
import 'member_detail_sheet.dart' show distanceText, openDirections;

/// Slide-up sheet shown when a dropped pin is tapped.
class PinDetailSheet extends StatelessWidget {
  final SharedPinModel pin;
  final String roomCreatorId;

  const PinDetailSheet({
    super.key,
    required this.pin,
    required this.roomCreatorId,
  });

  static void show(
    BuildContext context, {
    required SharedPinModel pin,
    required String roomCreatorId,
  }) {
    showLakeSheet<void>(
      context,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<MapBloc>()),
        ],
        child: RepositoryProvider.value(
          value: context.read<PinRepository>(),
          child: PinDetailSheet(pin: pin, roomCreatorId: roomCreatorId),
        ),
      ),
    );
  }

  String get _typeLabel => switch (pin.type) {
        'meetup' => 'Meetup',
        'danger' => 'Danger',
        _ => 'Custom',
      };

  String _timeAgo() {
    final diff = DateTime.now().difference(pin.createdAt.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  String get _uid => Supabase.instance.client.auth.currentUser?.id ?? '';

  bool _canRemove() => pin.creatorId == _uid || roomCreatorId == _uid;

  @override
  Widget build(BuildContext context) {
    final mine = pin.creatorId == _uid;
    final me = context.read<MapBloc>().state.myLatLng;
    final meta = [
      _typeLabel,
      _timeAgo(),
      if (me != null)
        distanceText(Geolocator.distanceBetween(
            me.latitude, me.longitude, pin.latitude, pin.longitude)),
    ].join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(meta, style: AppTextStyles.bodySmall),
        const SizedBox(height: 4),
        Text(pin.label,
            style: AppTextStyles.displayMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
        if (pin.note != null && pin.note!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(pin.note!, style: AppTextStyles.bodyLarge),
        ],
        // The sheet only knows the id of who dropped it, so it can name you.
        if (mine) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              LakeAvatar(id: pin.creatorId, name: 'You', size: 24),
              const SizedBox(width: 8),
              Text('Dropped by you', style: AppTextStyles.bodySmall),
            ],
          ),
        ],
        const SizedBox(height: 20),
        ElevatedButton.icon(
          style: LakeButtons.quiet,
          // The sheet closes first, so a failure message is not hidden.
          onPressed: () {
            final messenger = ScaffoldMessenger.of(context);
            Navigator.of(context).pop();
            openDirections(messenger, pin.latitude, pin.longitude);
          },
          icon: const Icon(LucideIcons.route, size: 20),
          label: const Text('Directions'),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          style: LakeButtons.quiet,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (_canRemove()) ...[
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.error,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => _removePin(context),
            child: const Text('Remove pin'),
          ),
        ],
      ],
    );
  }

  Future<void> _removePin(BuildContext context) async {
    final pins = context.read<PinRepository>();
    final map = context.read<MapBloc>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    try {
      await pins.removePin(pin.id);
      if (!map.isClosed) map.add(MapPinRemoved(pin.id));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }
}
