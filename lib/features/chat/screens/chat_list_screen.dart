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

/// Chats of the rooms the user is in.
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
              subtitle: 'Every room has a chat. Join or create a room first.',
            );
          }
          return ListView(
            children: [
              for (final room in rooms)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: Icon(Icons.chat_bubble_rounded,
                        color: Colors.white, size: 18),
                  ),
                  title: Text(room.name, style: AppTextStyles.bodyLarge),
                  subtitle: Text(room.status == RoomStatus.active
                      ? 'Live now'
                      : room.status == RoomStatus.ended
                          ? 'Trip ended'
                          : 'Not started yet'),
                  onTap: () => context.push('/room/${room.id}/chat'),
                ),
            ],
          );
        },
      ),
    );
  }
}
