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

  void _share(String code) {
    Share.share(
      'Join my SyncMe group!\n\nCode: $code\nLink: ${_appLink(code)}',
      subject: 'SyncMe group invite',
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GroupBloc, GroupState>(
      builder: (context, state) {
        final code = state is GroupInviteReady ? state.inviteCode : null;
        return LakePage(
          title: 'Invite',
          bottom: code == null
              ? null
              : ElevatedButton.icon(
                  onPressed: () => _share(code),
                  icon: const Icon(LucideIcons.share2, size: 20),
                  label: const Text('Share invite link'),
                ),
          body: code != null
              ? _InviteBody(
                  inviteCode: code,
                  onRotate: () => context
                      .read<GroupBloc>()
                      .add(GroupInviteRotateRequested(widget.groupId)),
                )
              : state is GroupError
                  ? LakeState(
                      icon: LucideIcons.cloudOff,
                      title: state.message,
                      action: 'Retry',
                      onAction: () => context
                          .read<GroupBloc>()
                          .add(GroupInviteRequested(widget.groupId)),
                    )
                  : const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary)),
        );
      },
    );
  }
}

String _appLink(String code) => 'com.syncme.app://join/group/$code';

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

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.inviteCode));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _confirmRotate() async {
    final yes = await lakeConfirm(
      context,
      title: 'Make a new code?',
      text: 'The current code and link stop working. Members stay in the group.',
      yes: 'Make new code',
    );
    if (yes && mounted) widget.onRotate();
  }

  @override
  Widget build(BuildContext context) {
    final muted =
        AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        const LakeLabel('Group code'),
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SelectableText(
                  widget.inviteCode,
                  style: AppTextStyles.inviteCode
                      .copyWith(fontSize: 44, height: 1.1, letterSpacing: 6),
                ),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: _copy,
              style: LakeButtons.quiet.copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 16)),
              ),
              icon: Icon(_copied ? LucideIcons.check : LucideIcons.copy,
                  size: 18),
              label: Text(_copied ? 'Copied' : 'Copy'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              QrImageView(
                data: _appLink(widget.inviteCode),
                version: QrVersions.auto,
                size: 200,
                padding: EdgeInsets.zero,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square, color: AppColors.onSurface),
                dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppColors.onSurface),
              ),
              const SizedBox(height: 16),
              Text('Scan to join', style: muted),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _confirmRotate,
            style: TextButton.styleFrom(
                foregroundColor: AppColors.onSurface,
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 48)),
            child: const Text('Make a new code'),
          ),
        ),
        Text('Shared it with the wrong person? The old code stops working.',
            style: muted),
      ],
    );
  }
}
