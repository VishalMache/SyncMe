import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../bloc/group_bloc.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_cards.dart';

class InviteScreen extends StatefulWidget {
  final String groupId;
  const InviteScreen({super.key, required this.groupId});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(GroupInviteRequested(widget.groupId));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Back',
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.secondary, size: 18),
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Invite Members',
          style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary),
        ),
      ),
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading || state is GroupInitial) {
            return ShimmerLoading.list(itemCount: 2);
          }

          if (state is GroupError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.message, style: AppTextStyles.bodyLarge),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context
                        .read<GroupBloc>()
                        .add(GroupInviteRequested(widget.groupId)),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          if (state is! GroupInviteReady) return const SizedBox.shrink();

          return _InviteBody(
            inviteCode: state.inviteCode,
            onRotate: () => context
                .read<GroupBloc>()
                .add(GroupInviteRotateRequested(widget.groupId)),
          );
        },
      ),
    );
  }
}

class _InviteBody extends StatelessWidget {
  final String inviteCode;
  final VoidCallback onRotate;

  const _InviteBody({
    required this.inviteCode,
    required this.onRotate,
  });

  String get _appLink => 'com.syncme.app://join/group/$inviteCode';

  void _share() {
    Share.share(
      'Join my SyncMe group!\n\nCode: $inviteCode\nLink: $_appLink',
      subject: 'SyncMe group invite',
    );
  }

  void _confirmRotate(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Make a new code?'),
        content: const Text('The current code and link stop working. Members stay in the group.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              onRotate();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Make new code', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSizes.spacingXL),
      child: Column(
        children: [
          // INP-004 Code Display Box
          AppCodeDisplayBox(
            code: inviteCode,
            label: 'GROUP CODE',
            caption: 'Works until you make a new code',
          ),

          const SizedBox(height: AppSizes.spacingXL),

          // CRD-001 QR Code Card
          AppCard(
            padding: const EdgeInsets.all(AppSizes.spacingXL),
            child: Column(
              children: [
                Text(
                  'SCAN TO JOIN',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.onSurfaceMuted,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: AppSizes.spacingM),
                QrImageView(
                  data: _appLink,
                  version: QrVersions.auto,
                  size: 200,
                  backgroundColor: AppColors.surface,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppColors.secondary,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(height: AppSizes.spacingS),
                Text(
                  'Or enter the code in SyncMe',
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSizes.spacingXL),

          AppButton.primary(
            label: 'Share Invite Link',
            icon: Icons.share_rounded,
            onPressed: _share,
          ),

          const SizedBox(height: AppSizes.spacingXL),

          // BTN-002 Regenerate
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _confirmRotate(context),
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text('Make a new code'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary, width: 1.5),
                textStyle: AppTextStyles.labelLarge,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.borderXL,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}