// lib/features/chat/screens/chat_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../bloc/chat_bloc.dart';
import '../model/chat_message_model.dart';
import '../../../core/services/fcm_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/lake.dart';

class ChatScreen extends StatefulWidget {
  final String roomId;
  const ChatScreen({super.key, required this.roomId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late final ChatBloc _chatBloc;
  late final FcmService _push;

  String get _currentUid => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _chatBloc = context.read<ChatBloc>();
    _chatBloc.add(ChatStarted(widget.roomId));
    _push = context.read<FcmService>()..openChatRoom = widget.roomId;
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _chatBloc.add(ChatStopped(widget.roomId));
    if (_push.openChatRoom == widget.roomId) _push.openChatRoom = null;
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty || _chatBloc.state is! ChatActive) return;
    _chatBloc.add(ChatMessageSent(text));
    _messageController.clear();
    
    // Scroll to bottom
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LakePage(
      title: 'Trip chat',
      body: Column(
        children: [
          Expanded(
            child: BlocBuilder<ChatBloc, ChatState>(
              builder: (context, state) {
                if (state is ChatInitial) return ShimmerLoading.chat();
                if (state is! ChatActive) return const SizedBox.shrink();
                if (state.messages.isEmpty) {
                  return const EmptyState(
                    icon: LucideIcons.messageCircle,
                    title: 'No messages yet',
                    subtitle: 'Say hello to everyone on this trip.',
                  );
                }
                final messages = state.messages.reversed.toList();
                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    // The list is upside down, so the older message is next.
                    final firstOfDay = index == messages.length - 1 ||
                        !DateUtils.isSameDay(
                            msg.timestamp, messages[index + 1].timestamp);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (firstOfDay) _dateHeader(msg.timestamp),
                        GestureDetector(
                          onTap: msg.status == MessageStatus.failed
                              ? () => _chatBloc.add(ChatRetryRequested(msg.id))
                              : null,
                          child: _MessageBubble(
                            message: msg,
                            isMine: msg.senderId == _currentUid,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          _inputArea(),
        ],
      ),
    );
  }

  Widget _dateHeader(DateTime date) {
    final now = DateTime.now();
    final label = DateUtils.isSameDay(date, now)
        ? 'TODAY'
        : DateUtils.isSameDay(date, DateUtils.addDaysToDate(now, -1))
            ? 'YESTERDAY'
            : DateFormat('MMM d, y').format(date);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: LakeLabel(label),
    );
  }

  Widget _inputArea() {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 5,
              maxLength: Validators.maxChatMessageLength,
              buildCounter: (_,
                      {required currentLength,
                      required isFocused,
                      maxLength}) =>
                  null,
              style: AppTextStyles.bodyLarge,
              decoration: const InputDecoration(hintText: 'Share an update...'),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _sendMessage,
            tooltip: 'Send',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onSurface,
              fixedSize: const Size.square(52),
            ),
            icon: const Icon(LucideIcons.send, size: 22),
          ),
        ],
      ),
    );
  }
}

/// One message. Mine is on the right in a warm box; others have a face.
class _MessageBubble extends StatelessWidget {
  final ChatMessageModel message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    final time = DateFormat.Hm().format(message.timestamp);
    final failed = message.status == MessageStatus.failed;
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isMine ? AppColors.tint : Colors.white,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  '${isMine ? 'You' : message.senderName} · $time',
                  style: AppTextStyles.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isMine && !failed) ...[
                const SizedBox(width: 6),
                Icon(
                  message.status == MessageStatus.pending
                      ? LucideIcons.clock
                      : LucideIcons.check,
                  size: 14,
                  color: AppColors.onSurfaceMuted,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(message.content, style: AppTextStyles.bodyLarge),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMine)
            const SizedBox(width: 56)
          else ...[
            LakeAvatar(id: message.senderId, size: 44),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                bubble,
                if (isMine && failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 4),
                    child: Text('Not sent. Tap to retry.',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.error)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
