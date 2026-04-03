import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../bloc/group_bloc.dart';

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
      backgroundColor: const Color(0xFFE0F2F1),
      appBar: AppBar(
        title: const Text('Invite Members'),
        backgroundColor: const Color(0xFF2C3E50),
        foregroundColor: Colors.white,
      ),
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading || state is GroupInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is GroupError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.message),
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
            inviteLink: state.inviteLink,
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
  final String inviteLink;
  final VoidCallback onRotate;

  const _InviteBody({
    required this.inviteCode,
    required this.inviteLink,
    required this.onRotate,
  });

  void _copyCode(BuildContext context) {
    Clipboard.setData(ClipboardData(text: inviteCode));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Invite code copied!')),
    );
  }

  String get _appLink => 'com.syncup.app://join/group/$inviteCode';

  void _copyLink(BuildContext context) {
    Clipboard.setData(ClipboardData(text: _appLink));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Invite link copied!')),
    );
  }

  void _share() {
    Share.share(
      'Join my SyncUp group!\n\nCode: $inviteCode\nLink: $_appLink',
      subject: 'SyncUp Group Invite',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 16),

          // ── Invite code card ─────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                const Text(
                  'INVITE CODE',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7F8C8D),
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => _copyCode(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF8A65).withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFFF8A65).withAlpha(80),
                      ),
                    ),
                    child: Text(
                      inviteCode,
                      style: const TextStyle(
                        fontFamily: 'Courier New',
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF8A65),
                        letterSpacing: 8.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Tap code to copy',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Color(0xFF7F8C8D),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── QR Code card ─────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                const Text(
                  'SCAN TO JOIN',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7F8C8D),
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 16),
                QrImageView(
                  data: _appLink,
                  version: QrVersions.auto,
                  size: 180,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF2C3E50),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF2C3E50),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Point camera to scan',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Color(0xFF7F8C8D),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Action buttons ───────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.copy_rounded,
                  label: 'Copy Code',
                  onTap: () => _copyCode(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionButton(
                  icon: Icons.link_rounded,
                  label: 'Copy Link',
                  onTap: () => _copyLink(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionButton(
                  icon: Icons.share_rounded,
                  label: 'Share',
                  onTap: _share,
                  isPrimary: true,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ── Revoke & Rotate invite ─────────────────────────────────────────
          OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Rotating invite code. Old code revoked.')),
              );
              onRotate();
            },
            icon: const Icon(Icons.security_update_warning_rounded, size: 18, color: Colors.deepOrange),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.deepOrange),
              foregroundColor: Colors.deepOrange,
            ),
            label: const Text(
              'Rotate Invite Code',
              style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold),
            ),
          ),

          const SizedBox(height: 24),

          // ── Instructions ─────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF5D8AA8).withAlpha(20),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How to invite',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2C3E50),
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '1. Share the code or link with your group\n'
                  '2. They open SyncUp and tap "Join Group"\n'
                  '3. Enter the 6-digit code to join',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: Color(0xFF5D8AA8),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isPrimary ? const Color(0xFFFF8A65) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isPrimary
                ? const Color(0xFFFF8A65)
                : const Color(0xFFDDDDDD),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isPrimary ? Colors.white : const Color(0xFF2C3E50),
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isPrimary ? Colors.white : const Color(0xFF2C3E50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}