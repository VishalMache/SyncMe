import '../../../core/utils/api_errors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../bloc/map_bloc.dart';
import '../repository/pin_repository.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/lake.dart';

/// Bottom sheet triggered by a long-press on the map.
class DropPinSheet extends StatefulWidget {
  final LatLng position;
  final String roomId;

  const DropPinSheet({
    super.key,
    required this.position,
    required this.roomId,
  });

  static Future<void> show(
    BuildContext context, {
    required LatLng position,
    required String roomId,
  }) {
    return showLakeSheet<void>(
      context,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<MapBloc>()),
        ],
        child: RepositoryProvider.value(
          value: context.read<PinRepository>(),
          child: DropPinSheet(position: position, roomId: roomId),
        ),
      ),
    );
  }

  @override
  State<DropPinSheet> createState() => _DropPinSheetState();
}

class _DropPinSheetState extends State<DropPinSheet> {
  final _formKey = GlobalKey<FormState>();
  final _labelController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedType = 'meetup';
  bool _isLoading = false;

  static const _maxPins = 10;

  // The three kinds of pin: id sent to the server, name, icon.
  static const _types = [
    ('meetup', 'Meetup', LucideIcons.mapPin),
    ('danger', 'Danger', LucideIcons.triangleAlert),
    ('custom', 'Custom', LucideIcons.bookmark),
  ];

  @override
  void dispose() {
    _labelController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _drop() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final repo = context.read<PinRepository>();
      final pin = await repo.dropPin(
        roomId: widget.roomId,
        type: _selectedType,
        label: _labelController.text.trim(),
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        latitude: widget.position.latitude,
        longitude: widget.position.longitude,
      );
      if (!mounted) return;
      context.read<MapBloc>().add(MapPinAdded(pin));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinCount = context.select((MapBloc b) => b.state.pinCount);
    final atLimit = pinCount >= _maxPins;
    final muted =
        AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted);

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Drop a Pin', style: AppTextStyles.headlineMedium),
              ),
              Text('$pinCount / $_maxPins',
                  style: atLimit
                      ? muted.copyWith(color: AppColors.error)
                      : muted),
            ],
          ),
          const SizedBox(height: 4),
          Text(atLimit ? 'Limit reached' : 'Mark a location on the map',
              style: muted),
          const SizedBox(height: 20),
          if (atLimit)
            const LakeRow(
              icon: LucideIcons.triangleAlert,
              iconColor: AppColors.error,
              color: AppColors.row,
              title: 'Pin Limit Reached',
              subtitle: 'Remove a pin to add a new one.',
            )
          else ...[
            const LakeLabel('Pin category'),
            Row(
              children: [
                for (final (id, label, icon) in _types)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: id == 'meetup' ? 0 : 8),
                      child: _TypeChip(
                        label: label,
                        icon: icon,
                        selected: _selectedType == id,
                        onTap: () => setState(() => _selectedType = id),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Label *',
              hintText: 'e.g. Base Camp',
              controller: _labelController,
              maxLength: Validators.maxPinLabelLength,
              validator: Validators.validatePinLabel,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Note (optional)',
              hintText: 'Add extra info...',
              controller: _noteController,
              maxLines: 2,
              maxLength: Validators.maxPinNoteLength,
              validator: Validators.validatePinNote,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _drop,
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Drop Pin'),
            ),
          ],
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurface,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(atLimit ? 'Close' : 'Cancel'),
          ),
        ],
      ),
    );
  }
}

/// One pin category. The chosen one is black, the others are grey.
class _TypeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _TypeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Colors.white : AppColors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.onSurface : AppColors.row,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLarge.copyWith(color: ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
