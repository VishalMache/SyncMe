import 'dart:io';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/image_picker_util.dart';
import '../bloc/group_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  File? _avatarFile;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final file = await ImagePickerUtil.pickAndValidateAvatar();
      if (file != null && mounted) setState(() => _avatarFile = file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    context.read<GroupBloc>().add(GroupCreateRequested(
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          avatarFile: _avatarFile,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<GroupBloc, GroupState>(
      listener: (context, state) {
        if (state is GroupCreated) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Group "${state.group.name}" created')),
          );
          context.openFromHome('/group/${state.group.id}');
        } else if (state is GroupError) {
          setState(() => _isSubmitting = false);
        }
      },
      child: LakePage(
        title: 'New group',
        bottom: ElevatedButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                      color: AppColors.onSurface, strokeWidth: 2),
                )
              : const Text('Create group'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Group cover',
                    child: Material(
                      color: AppColors.row,
                      borderRadius: BorderRadius.circular(18),
                      clipBehavior: Clip.antiAlias,
                      child: SizedBox.square(
                        dimension: 72,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (_avatarFile != null)
                              Image.file(_avatarFile!, fit: BoxFit.cover)
                            else
                              const Icon(LucideIcons.image,
                                  color: AppColors.onSurfaceMuted, size: 24),
                            // Above the picture, so the ripple shows on it.
                            Material(
                              type: MaterialType.transparency,
                              child: InkWell(onTap: _pickAvatar),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _pickAvatar,
                    style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48)),
                    child:
                        Text(_avatarFile == null ? 'Add cover' : 'Change cover'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _label('Name'),
              TextFormField(
                controller: _nameController,
                validator: Validators.validateGroupName,
                maxLength: Validators.maxGroupNameLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                style: AppTextStyles.bodyLarge,
                decoration: const InputDecoration(hintText: 'Weekend hikers'),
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
