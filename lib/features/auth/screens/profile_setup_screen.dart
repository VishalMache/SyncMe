// lib/features/auth/screens/profile_setup_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/image_picker_util.dart';
import '../../../features/profile/bloc/profile_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_inputs.dart';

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
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated!')));
          context.pop();
        } else if (state is ProfileError) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message), backgroundColor: AppColors.error));
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
              child: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.secondary, size: 18),
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Setup Profile',
            style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 32),
                // Avatar Section
                _buildAvatarPicker(),
                const SizedBox(height: 12),
                Text(
                  'Tap to change photo',
                  style: AppTextStyles.labelSmall.copyWith(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 40),
                
                // Form Section
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ACCOUNT DETAILS', style: AppTextStyles.labelSmall.copyWith(color: AppColors.secondary.withOpacity(0.5), fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                      const SizedBox(height: 24),
                      AppTextField(
                        label: 'Display Name',
                        controller: _nameController,
                        maxLength: 50,
                        prefixIcon: const Icon(Icons.person_outline_rounded, color: AppColors.secondary),
                        validator: Validators.validateDisplayName,
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Phone Number',
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.secondary),
                        validator: Validators.validatePhone,
                      ),
                      const SizedBox(height: 20),
                      Text('BIO', style: AppTextStyles.labelSmall.copyWith(color: AppColors.secondary.withOpacity(0.5), fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                      const SizedBox(height: 12),
                      AppTextField(
                        label: 'Tell us about your treks...',
                        controller: _bioController,
                        validator: Validators.validateBio,
                        maxLength: Validators.maxBioLength,
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                
                // Submit Button
                GestureDetector(
                  onTap: _isSubmitting ? null : _submit,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFFFF8A65).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10)),
                      ],
                    ),
                    child: Center(
                      child: _isSubmitting 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                        : const Text('Save Changes', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5)),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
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
        if (state is ProfileLoaded) avatarUrl = state.user.avatarUrl;
        if (state is ProfileUpdating) avatarUrl = state.user.avatarUrl;
        final isUploadingAvatar = state is ProfileUpdating;

        return GestureDetector(
          onTap: isUploadingAvatar ? null : _pickImage,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer Glow
              Container(
                width: 120, height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.08),
                ),
              ),
              // Profile Image
              Container(
                width: 100, height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))],
                  image: _pickedImage != null
                      ? DecorationImage(image: FileImage(_pickedImage!), fit: BoxFit.cover)
                      : avatarUrl != null
                          ? DecorationImage(image: NetworkImage(avatarUrl), fit: BoxFit.cover)
                          : null,
                ),
                child: (_pickedImage == null && avatarUrl == null)
                    ? const Icon(Icons.person_rounded, size: 48, color: AppColors.onSurfaceMuted)
                    : null,
              ),
              // Uploading Overlay
              if (isUploadingAvatar)
                Container(
                  width: 100, height: 100,
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), shape: BoxShape.circle),
                  child: const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
                ),
              // Camera Badge
              Positioned(
                bottom: 4, right: 4,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)],
                  ),
                  child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}