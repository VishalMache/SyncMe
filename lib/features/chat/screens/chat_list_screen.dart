import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/api_errors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/shimmer_loading.dart' show ErrorStateWidget;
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
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Chats',
            style: AppTextStyles.headlineSmall.copyWith(
                fontWeight: FontWeight.w900, color: AppColors.secondary)),
      ),
      body: FutureBuilder<List<RoomModel>>(
        future: _rooms,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorStateWidget(
              message: errorText(snapshot.error!),
              onRetry: () => setState(() => _rooms = _load()),
            );
          }
          final rooms = snapshot.data!;
          if (rooms.isEmpty) {
            return const EmptyState(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'No chats yet',
              subtitle: 'Every trip has a chat. Join or start a trip first.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(24),
            itemCount: rooms.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _ChatCard(room: rooms[i]),
          );
        },
      ),
    );
  }
}

class _ChatCard extends StatelessWidget {
  final RoomModel room;
  const _ChatCard({required this.room});

  @override
  Widget build(BuildContext context) {
    final live = room.status == RoomStatus.active;
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: live ? const Color(0xFF2C8C7C) : const Color(0xFF5A6A85),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.chat_bubble_rounded,
              color: Colors.white, size: 22),
        ),
        title: Text(room.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold)),
        subtitle: Text(
          live
              ? 'Live now'
              : room.status == RoomStatus.ended
                  ? 'Trip ended'
                  : 'Not started yet',
          style: AppTextStyles.bodySmall.copyWith(
              color: live ? AppColors.success : AppColors.onSurfaceMuted),
        ),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.onSurfaceMuted),
        onTap: () => context.push('/room/${room.id}/chat'),
      ),
    );
  }
}
