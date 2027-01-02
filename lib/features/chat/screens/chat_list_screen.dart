import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/api_errors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/lake.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../room/model/room_model.dart';
import '../../room/repository/room_repository.dart';

/// Chats of the trips the user is in.
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  late Future<List<RoomModel>> _rooms = _load();

  Future<List<RoomModel>> _load() =>
      context.read<RoomRepository>().getMyRecentRooms();

  @override
  Widget build(BuildContext context) {
    return LakePage(
      title: 'Chats',
      body: FutureBuilder<List<RoomModel>>(
        future: _rooms,
        builder: (context, snapshot) {
          final done = snapshot.connectionState == ConnectionState.done;
          // A reload keeps the list on screen.
          if (!done && !snapshot.hasData) return ShimmerLoading.list();
          if (done && snapshot.hasError) {
            return ErrorStateWidget(
              message: errorText(snapshot.error!),
              onRetry: () => setState(() => _rooms = _load()),
            );
          }
          final rooms = snapshot.data!;
          if (rooms.isEmpty) {
            return EmptyState(
              icon: LucideIcons.messageCircle,
              title: 'No chats yet',
              subtitle: 'Every trip has its own chat. Join or start a trip.',
              actionLabel: 'Go to trips',
              onAction: () => context.go('/home'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: rooms.length,
            separatorBuilder: (_, _) => const Divider(
                height: 1, thickness: 1, indent: 78, color: AppColors.border),
            itemBuilder: (context, i) => _ChatRow(
              room: rooms[i],
              onTap: () async {
                await context.push('/room/${rooms[i].id}/chat');
                if (mounted) setState(() => _rooms = _load());
              },
            ),
          );
        },
      ),
    );
  }
}

/// One trip chat: letter tile, name, and whether the trip is live.
class _ChatRow extends StatelessWidget {
  final RoomModel room;
  final VoidCallback onTap;
  const _ChatRow({required this.room, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final live = room.status == RoomStatus.active;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44, height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.onSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    lakeInitials(room.name).characters.take(1).toString(),
                    style: AppTextStyles.headlineSmall
                        .copyWith(color: Colors.white),
                  ),
                ),
                if (live)
                  Positioned(
                    right: -3, bottom: -3,
                    child: Container(
                      width: 14, height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.background, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.name,
                      style: AppTextStyles.headlineSmall.copyWith(fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    switch (room.status) {
                      RoomStatus.active => 'Live now',
                      RoomStatus.ended => 'Trip ended',
                      _ => 'Not started yet',
                    },
                    style: live
                        ? AppTextStyles.bodySmall.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600)
                        : AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(LucideIcons.chevronRight,
                color: AppColors.onSurfaceMuted, size: 20),
          ],
        ),
      ),
    );
  }
}
