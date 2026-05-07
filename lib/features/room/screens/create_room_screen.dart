import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/room_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_cards.dart';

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
          context.pop();
        } else if (state is RoomError) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Create Room'),
          backgroundColor: AppColors.secondary,
          foregroundColor: Colors.white,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.spacingL),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSizes.spacingS),
                AppCard(
                  padding: const EdgeInsets.all(AppSizes.spacingM),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: AppColors.accent, size: AppSizes.iconSM),
                      const SizedBox(width: AppSizes.spacingM),
                      Expanded(
                        child: Text(
                          'A Room is a live session where members share location in real-time.',
                          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.accent),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.spacingXL),
                // Room name
                AppTextField(
                  label: 'Room Name',
                  controller: _nameController,
                  validator: Validators.validateRoomName,
                  maxLength: Validators.maxRoomNameLength,
                ),
                const SizedBox(height: AppSizes.spacingM),
                // Description
                AppTextField(
                  label: 'Description (optional)',
                  controller: _descriptionController,
                  validator: Validators.validateDescription,
                  maxLength: Validators.maxDescriptionLength,
                  maxLines: 3,
                ),
                const SizedBox(height: AppSizes.spacingS),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingM, vertical: AppSizes.spacingXS),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Start Immediately', style: AppTextStyles.labelLarge),
                            Text(
                              'Room goes live as soon as it is created',
                              style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _startImmediately,
                        activeColor: AppColors.primary,
                        onChanged: (v) => setState(() => _startImmediately = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.spacingXXL),
                SizedBox(
                  width: double.infinity,
                  child: AppButton.primary(
                    label: 'Create Room',
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
