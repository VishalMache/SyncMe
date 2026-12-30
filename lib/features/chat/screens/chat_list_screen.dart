import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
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
          if (snapshot.connectionState != ConnectionState.done) {
            return ShimmerLoading.list();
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
              icon: LucideIcons.messageCircle,
              title: 'No chats yet',
              subtitle: 'Every trip has a chat. Join or start a trip first.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            itemCount: rooms.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final room = rooms[i];
              return LakeRow(
                icon: LucideIcons.messageCircle,
                title: room.name,
                subtitle: switch (room.status) {
                  RoomStatus.active => 'Live now',
                  RoomStatus.ended => 'Trip ended',
                  _ => 'Not started yet',
                },
                trailing: const Icon(LucideIcons.chevronRight,
                    color: AppColors.onSurfaceMuted, size: 20),
                onTap: () => context.push('/room/${room.id}/chat'),
              );
            },
          );
        },
      ),
    );
  }
}
