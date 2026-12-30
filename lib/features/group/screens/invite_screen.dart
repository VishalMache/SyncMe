import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../bloc/group_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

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
    return LakePage(
      title: 'Invite Members',
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading || state is GroupInitial) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }

          if (state is GroupError) {
            return LakeState(
              icon: LucideIcons.cloudOff,
              title: state.message,
              action: 'Retry',
              onAction: () => context
                  .read<GroupBloc>()
                  .add(GroupInviteRequested(widget.groupId)),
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

class _InviteBody extends StatefulWidget {
  final String inviteCode;
  final VoidCallback onRotate;

  const _InviteBody({
    required this.inviteCode,
    required this.onRotate,
  });

  @override
  State<_InviteBody> createState() => _InviteBodyState();
}

class _InviteBodyState extends State<_InviteBody> {
  bool _copied = false;

  String get _appLink => 'com.syncme.app://join/group/${widget.inviteCode}';

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.inviteCode));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _share() {
    Share.share(
      'Join my SyncMe group!\n\nCode: ${widget.inviteCode}\nLink: $_appLink',
      subject: 'SyncMe group invite',
    );
  }

  void _confirmRotate() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Make a new code?'),
        content: const Text(
            'The current code and link stop working. Members stay in the group.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onRotate();
            },
            child: const Text('Make new code'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const Center(child: LakeLabel('Scan to join')),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(19),
            ),
            child: QrImageView(
              data: _appLink,
              version: QrVersions.auto,
              size: 168,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square, color: AppColors.onSurface),
              dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: AppColors.onSurface),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Center(child: LakeLabel('Group code')),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Same width as the copy button, so the code stays in the middle.
            const SizedBox(width: 48),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SelectableText(widget.inviteCode,
                    style: AppTextStyles.displayLarge),
              ),
            ),
            IconButton(
              onPressed: _copy,
              tooltip: 'Copy Code',
              icon: Icon(_copied ? LucideIcons.circleCheck : LucideIcons.copy,
                  size: 22,
                  color: _copied ? AppColors.success : AppColors.onSurface),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Works until you make a new code',
          textAlign: TextAlign.center,
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
        ),
        const SizedBox(height: 32),
        ElevatedButton.icon(
          onPressed: _share,
          icon: const Icon(LucideIcons.share2, size: 20),
          label: const Text('Share Invite Link'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _confirmRotate,
          style: TextButton.styleFrom(
              foregroundColor: AppColors.tintText,
              minimumSize: const Size.fromHeight(48)),
          child: const Text('Make a new code'),
        ),
      ],
    );
  }
}
