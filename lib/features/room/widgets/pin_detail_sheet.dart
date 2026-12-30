import '../../../core/utils/api_errors.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../bloc/map_bloc.dart';
import '../model/shared_pin_model.dart';
import '../repository/pin_repository.dart';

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

  bool _canRemove() {
    final uid = Supabase.instance.client.auth.currentUser?.id ?? '';
    return pin.creatorId == uid || roomCreatorId == uid;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LakeLabel('$_typeLabel · ${_timeAgo()}'),
        Text(pin.label,
            style: AppTextStyles.displayLarge,
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
        if (pin.note != null && pin.note!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(pin.note!,
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.onSurfaceMuted)),
        ],
        const SizedBox(height: 20),
        if (_canRemove())
          ElevatedButton(
            style: LakeButtons.quiet,
            onPressed: () => _removePin(context),
            child: const Text('Remove Pin'),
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
