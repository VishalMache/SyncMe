import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/room_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

class CreateRoomScreen extends StatefulWidget {
  final String groupId;
  const CreateRoomScreen({super.key, required this.groupId});

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  bool _startImmediately = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    context.read<RoomBloc>().add(RoomCreateRequested(
          groupId: widget.groupId,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          startImmediately: _startImmediately,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<RoomBloc, RoomState>(
      listener: (context, state) {
        if (state is RoomCreated) {
          setState(() => _isSubmitting = false);
          context.pushReplacement('/room/${state.room.id}');
        } else if (state is RoomError) {
          setState(() => _isSubmitting = false);
        }
      },
      child: LakePage(
        title: 'New trip',
        bottom: ElevatedButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                      color: AppColors.onSurface, strokeWidth: 2),
                )
              : Text(_startImmediately ? 'Create and start trip' : 'Create trip'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Everyone on the trip sees each other on one map until it ends.',
                style: AppTextStyles.bodyLarge
                    .copyWith(color: AppColors.onSurfaceMuted),
              ),
              const SizedBox(height: 24),
              _label('Name'),
              TextFormField(
                controller: _nameController,
                validator: Validators.validateRoomName,
                maxLength: Validators.maxRoomNameLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                style: AppTextStyles.bodyLarge,
                decoration: const InputDecoration(hintText: 'Saturday ridge walk'),
              ),
              const SizedBox(height: 8),
              _label('Description (optional)'),
              TextFormField(
                controller: _descriptionController,
                validator: Validators.validateDescription,
                maxLength: Validators.maxDescriptionLength,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 3,
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 8),
              // The whole block is one switch: tap anywhere to change it.
              Material(
                color: AppColors.row,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  value: _startImmediately,
                  onChanged: (v) => setState(() => _startImmediately = v),
                  activeThumbColor: AppColors.background,
                  activeTrackColor: AppColors.onSurface,
                  inactiveThumbColor: AppColors.background,
                  inactiveTrackColor: AppColors.border,
                  trackOutlineColor:
                      const WidgetStatePropertyAll(Colors.transparent),
                  contentPadding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
                  title: Text('Start immediately',
                      style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
                  subtitle: Text('The trip goes live as soon as you create it.',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.onSurfaceMuted)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.onSurfaceMuted)),
      );
}
