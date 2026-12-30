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
        title: 'Start a Trip',
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              LakeCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Live location', style: AppTextStyles.headlineMedium),
                    const SizedBox(height: 8),
                    Text(
                      'People on this trip can share their live location until the trip ends.',
                      style: AppTextStyles.bodyLarge
                          .copyWith(color: AppColors.onSurfaceMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _label('Trip name'),
              TextFormField(
                controller: _nameController,
                validator: Validators.validateRoomName,
                maxLength: Validators.maxRoomNameLength,
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 12),
              _label('Description (optional)'),
              TextFormField(
                controller: _descriptionController,
                validator: Validators.validateDescription,
                maxLength: Validators.maxDescriptionLength,
                minLines: 3,
                maxLines: 3,
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 8),
              // The whole row is one switch: tap anywhere to change it.
              MergeSemantics(
                child: InkWell(
                  borderRadius: BorderRadius.circular(19),
                  onTap: () =>
                      setState(() => _startImmediately = !_startImmediately),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _startImmediately,
                          onChanged: (v) =>
                              setState(() => _startImmediately = v ?? false),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Start Immediately',
                                  style: AppTextStyles.headlineSmall
                                      .copyWith(fontSize: 16)),
                              Text('The trip goes live as soon as you create it',
                                  style: AppTextStyles.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                            color: AppColors.onSurface, strokeWidth: 2),
                      )
                    : const Text('Create Trip'),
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
            style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
      );
}
