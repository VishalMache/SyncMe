import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/image_picker_util.dart';
import '../../../features/profile/bloc/profile_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/app_buttons.dart';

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
    // Pre-fill from loaded profile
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
          context
              .read<ProfileBloc>()
              .add(ProfileAvatarUploadRequested(_pickedImage!));
        }
      }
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
    context.read<ProfileBloc>().add(
          ProfileUpdateRequested(
            displayName: _nameController.text.trim(),
            phone: _phoneController.text.trim().isEmpty
                ? null
                : _phoneController.text.trim(),
            bio: _bioController.text.trim().isEmpty
                ? null
                : _bioController.text.trim(),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state is ProfileUpdateSuccess) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated!')),
          );
          context.pop();
        } else if (state is ProfileError) {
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
          title: const Text('Edit Profile'),
          backgroundColor: AppColors.secondary,
          foregroundColor: Colors.white,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.spacingXL),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(height: AppSizes.spacingM),

                // Avatar picker
                BlocBuilder<ProfileBloc, ProfileState>(
                  builder: (context, state) {
                    String? avatarUrl;
                    if (state is ProfileLoaded) avatarUrl = state.user.avatarUrl;
                    if (state is ProfileUpdating) avatarUrl = state.user.avatarUrl;

                    final isUploadingAvatar = state is ProfileUpdating;

                    return GestureDetector(
                      onTap: isUploadingAvatar ? null : _pickImage,
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 52,
                            backgroundColor: AppColors.primary,
                            backgroundImage: _pickedImage != null
                                ? FileImage(_pickedImage!)
                                : avatarUrl != null
                                    ? NetworkImage(avatarUrl)
                                    : null,
                            child: (_pickedImage == null && avatarUrl == null)
                                ? const Icon(
                                    Icons.person_rounded,
                                    size: 48,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                          if (isUploadingAvatar)
                            const Positioned.fill(
                              child: CircleAvatar(
                                backgroundColor: Colors.black38,
                                child: CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: AppSizes.spacingXXL),

                // Display name
                AppTextField(
                  label: 'Display Name',
                  controller: _nameController,
                  maxLength: 50,
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  validator: Validators.validateDisplayName,
                ),

                const SizedBox(height: AppSizes.spacingM),

                // Phone
                AppTextField(
                  label: 'Phone (optional)',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  prefixIcon: const Icon(Icons.phone_outlined),
                  validator: Validators.validatePhone,
                ),

                const SizedBox(height: AppSizes.spacingM),

                // Bio
                AppTextField(
                  label: 'Bio',
                  controller: _bioController,
                  validator: Validators.validateBio,
                  maxLength: Validators.maxBioLength,
                  maxLines: 3,
                ),

                const SizedBox(height: AppSizes.spacingXXL),

                // Save button
                SizedBox(
                  width: double.infinity,
                  child: AppButton.primary(
                    label: 'Save Changes',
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