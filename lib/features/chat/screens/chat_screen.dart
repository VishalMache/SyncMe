// lib/features/chat/screens/chat_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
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
import '../../room/model/room_model.dart';
import '../../room/repository/room_repository.dart';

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

  /// Only for the name in the header. The chat works without it.
  late final Future<RoomModel> _room =
      context.read<RoomRepository>().getRoom(widget.roomId);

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

  static const _quickReplies = [
    'On my way',
    'Wait for me',
    'Reached',
    'Taking a break',
    'Running late',
    'All good',
  ];

  /// When each quick reply was last sent, to drop a double tap.
  final _lastQuickTap = <String, DateTime>{};

  void _sendMessage() {
    if (_send(_messageController.text)) _messageController.clear();
  }

  void _sendQuick(String text) {
    final now = DateTime.now();
    final last = _lastQuickTap[text];
    if (last != null && now.difference(last) < const Duration(seconds: 1)) {
      return;
    }
    if (_send(text)) _lastQuickTap[text] = now;
  }

  /// The one way a message leaves this screen. False when nothing was sent.
  bool _send(String raw) {
    final text = raw.trim();
    if (text.isEmpty || _chatBloc.state is! ChatActive) return false;
    _chatBloc.add(ChatMessageSent(text));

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
    return true;
  }

  /// Short trip messages, one tap each. Gone while the user types their own.
  Widget _quickReplyRow() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _messageController,
      builder: (context, value, _) {
        if (value.text.isNotEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _quickReplies.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final text = _quickReplies[i];
              return Semantics(
                button: true,
                label: 'Send "$text"',
                excludeSemantics: true,
                // 48 high to tap, 36 high to see.
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 36,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(text,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onSurface)),
                    ),
                    // Above the chip, so the ripple shows on it.
                    Positioned.fill(
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () => _sendQuick(text),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(),
            const Divider(height: 1, thickness: 1, color: AppColors.border),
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
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      // The list is upside down, so the older message is next.
                      final older = index == messages.length - 1
                          ? null
                          : messages[index + 1];
                      final newer = index == 0 ? null : messages[index - 1];
                      bool sameGroup(ChatMessageModel? other) =>
                          other != null &&
                          other.senderId == msg.senderId &&
                          DateUtils.isSameDay(other.timestamp, msg.timestamp);
                      final firstOfDay = older == null ||
                          !DateUtils.isSameDay(msg.timestamp, older.timestamp);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (firstOfDay) _dateHeader(msg.timestamp),
                          GestureDetector(
                            onTap: msg.status == MessageStatus.failed
                                ? () =>
                                    _chatBloc.add(ChatRetryRequested(msg.id))
                                : null,
                            child: _MessageBubble(
                              message: msg,
                              isMine: msg.senderId == _currentUid,
                              first: !sameGroup(older),
                              last: !sameGroup(newer),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _quickReplyRow(),
            _inputArea(),
          ],
        ),
      ),
    );
  }

  /// Back arrow, the trip name, and whether the trip is live.
  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(LucideIcons.arrowLeft,
                  color: AppColors.onSurface),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: FutureBuilder<RoomModel>(
                future: _room,
                builder: (context, snapshot) {
                  final room = snapshot.data;
                  final live = room?.status == RoomStatus.active;
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(room?.name ?? 'Trip chat',
                          style: AppTextStyles.headlineSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      if (room != null)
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
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateHeader(DateTime date) {
    final now = DateTime.now();
    final label = DateUtils.isSameDay(date, now)
        ? 'Today'
        : DateUtils.isSameDay(date, DateUtils.addDaysToDate(now, -1))
            ? 'Yesterday'
            : DateFormat('d MMM y').format(date);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(label,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySmall.copyWith(fontSize: 12)),
    );
  }

  Widget _inputArea() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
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
                decoration: InputDecoration(
                  hintText: 'Message',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  border: _fieldBorder,
                  enabledBorder: _fieldBorder,
                  focusedBorder: _fieldBorder,
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            // The main colour only when there is something to send.
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _messageController,
              builder: (context, value, _) {
                final hasText = value.text.trim().isNotEmpty;
                return IconButton(
                  onPressed: _sendMessage,
                  tooltip: 'Send',
                  style: IconButton.styleFrom(
                    backgroundColor:
                        hasText ? AppColors.signal : AppColors.row,
                    foregroundColor: hasText
                        ? AppColors.onSurface
                        : AppColors.onSurfaceMuted,
                    fixedSize: const Size.square(48),
                  ),
                  icon: const Icon(LucideIcons.arrowUp, size: 22),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static final _fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: const BorderSide(color: AppColors.border),
  );
}

/// One message. Mine is dark on the right; others are white with a face.
class _MessageBubble extends StatelessWidget {
  final ChatMessageModel message;
  final bool isMine;

  /// First and last message of a run by the same sender.
  final bool first;
  final bool last;

  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.first,
    required this.last,
  });

  @override
  Widget build(BuildContext context) {
    final time = DateFormat.Hm().format(message.timestamp);
    final failed = message.status == MessageStatus.failed;
    const round = Radius.circular(18);
    const tight = Radius.circular(4);
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMine ? AppColors.onSurface : Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: !isMine && first ? tight : round,
          topRight: round,
          bottomLeft: round,
          bottomRight: isMine && last ? tight : round,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMine && first)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                message.senderName.trim().split(RegExp(r'\s+')).first,
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.person(message.senderId)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Text(message.content,
              style: AppTextStyles.bodyLarge
                  .copyWith(color: isMine ? Colors.white : null)),
        ],
      ),
    );
    final small = AppTextStyles.bodySmall.copyWith(fontSize: 11);
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 12 : 3),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMine)
            const SizedBox(width: 64)
          else ...[
            // The face shows once per run; the gap keeps the bubbles in line.
            if (first)
              LakeAvatar(
                  id: message.senderId, name: message.senderName, size: 32)
            else
              const SizedBox(width: 32),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                bubble,
                if (isMine && failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 4),
                    child: Text('Not sent. Tap to retry.',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.error)),
                  )
                else if (last)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(time, style: small),
                        if (isMine) ...[
                          const SizedBox(width: 4),
                          Icon(
                            message.status == MessageStatus.pending
                                ? LucideIcons.clock
                                : LucideIcons.check,
                            size: 12,
                            color: AppColors.onSurfaceMuted,
                            semanticLabel:
                                message.status == MessageStatus.pending
                                    ? 'Sending'
                                    : 'Sent',
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (!isMine) const SizedBox(width: 40),
        ],
      ),
    );
  }
}
