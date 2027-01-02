// lib/features/auth/screens/profile_setup_screen.dart
import 'dart:io';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/image_picker_util.dart';
import '../../../features/profile/bloc/profile_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/lake.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bioController = TextEditingController();
  File? _pickedImage;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<ProfileBloc>().state;
    if (state is ProfileLoaded) {
      _nameController.text = state.user.displayName;
      _phoneController.text = state.user.phone ?? '';
      _bioController.text = state.user.bio ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final file = await ImagePickerUtil.pickAndValidateAvatar();
      if (file != null) {
        setState(() => _pickedImage = file);
        if (mounted) {
          context.read<ProfileBloc>().add(ProfileAvatarUploadRequested(_pickedImage!));
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppColors.error),
      );
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    context.read<ProfileBloc>().add(
          ProfileUpdateRequested(
            displayName: _nameController.text.trim(),
            phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
            bio: _bioController.text.trim().isEmpty ? null : _bioController.text.trim(),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state is ProfileUpdateSuccess) {
          // A new photo saves itself. Stay here, the form may have changes.
          if (!_isSubmitting) return;
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
          context.pop();
        } else if (state is ProfileError) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message), backgroundColor: AppColors.error));
        }
      },
      child: LakePage(
        title: 'Your profile',
        // Save waits for a photo upload: both answers look the same here.
        bottom: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) => ElevatedButton(
            onPressed:
                _isSubmitting || state is! ProfileLoaded ? null : _submit,
            child: _isSubmitting
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('Save'),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAvatarPicker(),
                const SizedBox(height: 28),
                AppTextField(
                  label: 'Name',
                  controller: _nameController,
                  maxLength: 50,
                  textCapitalization: TextCapitalization.words,
                  validator: Validators.validateDisplayName,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Phone',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  validator: Validators.validatePhone,
                ),
                const SizedBox(height: 6),
                Text('Optional. Trip members see it so they can call you.',
                    style: AppTextStyles.bodySmall),
                const SizedBox(height: 20),
                AppTextField(
                  label: 'Bio',
                  hintText: 'A line about you',
                  controller: _bioController,
                  validator: Validators.validateBio,
                  maxLength: Validators.maxBioLength,
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarPicker() {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        String? avatarUrl;
        String? userId;
        if (state is ProfileLoaded) {
          avatarUrl = state.user.avatarUrl;
          userId = state.user.id;
        }
        if (state is ProfileUpdating) {
          avatarUrl = state.user.avatarUrl;
          userId = state.user.id;
        }
        final isUploadingAvatar = state is ProfileUpdating;

        return Semantics(
          button: true,
          label: 'Change photo',
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: isUploadingAvatar ? null : _pickImage,
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 96,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The photo just picked, or the saved one.
                      if (_pickedImage != null)
                        ClipOval(
                            child: Image.file(_pickedImage!, fit: BoxFit.cover))
                      else
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _nameController,
                          builder: (context, name, _) => LakeAvatar(
                              url: avatarUrl,
                              id: userId,
                              name: name.text,
                              size: 96),
                        ),
                      if (isUploadingAvatar)
                        const DecoratedBox(
                          decoration: BoxDecoration(
                              color: Colors.black38, shape: BoxShape.circle),
                          child: Center(
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 3)),
                        ),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Container(
                          width: 32, height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.onSurface,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: AppColors.background, width: 2.5),
                          ),
                          child: const Icon(LucideIcons.camera,
                              size: 15, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Change photo', style: AppTextStyles.headlineSmall),
                      const SizedBox(height: 2),
                      Text('Your group sees it on the map and in chat.',
                          style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
