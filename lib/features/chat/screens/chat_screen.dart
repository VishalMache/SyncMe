// lib/features/chat/screens/chat_screen.dart
import 'dart:ui';
import 'dart:math' as math;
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

class ChatScreen extends StatefulWidget {
  final String roomId;
  const ChatScreen({super.key, required this.roomId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with SingleTickerProviderStateMixin {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late final ChatBloc _chatBloc;
  late final FcmService _push;
  late AnimationController _topoController;

  String get _currentUid => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _chatBloc = context.read<ChatBloc>();
    _chatBloc.add(ChatStarted(widget.roomId));
    _push = context.read<FcmService>()..openChatRoom = widget.roomId;
    
    _topoController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _topoController.dispose();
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
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(100),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: AppBar(
              backgroundColor: Colors.white.withOpacity(0.8),
              elevation: 0,
              toolbarHeight: 80,
              centerTitle: false,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.secondary),
                onPressed: () => Navigator.pop(context),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Trek Chat',
                    style: AppTextStyles.headlineSmall.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.secondary,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8, height: 8,
                        decoration: const BoxDecoration(color: Color(0xFF2ECC71), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'LIVE SESSION',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: const Color(0xFF2ECC71),
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          // Background topographic pattern
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _topoController,
              builder: (context, child) {
                return CustomPaint(
                  painter: _ChatTopoPainter(
                    animationValue: _topoController.value,
                    color: Colors.black.withOpacity(0.02),
                  ),
                );
              },
            ),
          ),
          Column(
            children: [
              const SizedBox(height: 100),
              Expanded(
                child: BlocBuilder<ChatBloc, ChatState>(
                  builder: (context, state) {
                    if (state is ChatInitial) {
                      return ShimmerLoading.chat();
                    }
                    
                    if (state is ChatActive) {
                      if (state.messages.isEmpty) {
                        return const EmptyState(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Quiet on the Trail',
                          subtitle: 'Send a message to sync up with your trekking buddies!',
                        );
                      }
                      
                      final reversedMessages = state.messages.reversed.toList();
                      
                      return ListView.builder(
                        controller: _scrollController,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                        itemCount: reversedMessages.length,
                        itemBuilder: (context, index) {
                          final msg = reversedMessages[index];
                          final isMine = msg.senderId == _currentUid;
                          
                          // Check if we should show date header
                          bool showDateHeader = false;
                          if (index == reversedMessages.length - 1) {
                            showDateHeader = true;
                          } else {
                            final prevMsg = reversedMessages[index + 1];
                            if (!DateUtils.isSameDay(msg.timestamp, prevMsg.timestamp)) {
                              showDateHeader = true;
                            }
                          }

                          return Column(
                            children: [
                              if (showDateHeader) _buildDateHeader(msg.timestamp),
                              GestureDetector(
                                onTap: msg.status == MessageStatus.failed
                                    ? () => _chatBloc.add(ChatRetryRequested(msg.id))
                                    : null,
                                child: _MessageBubble(
                                  message: msg,
                                  isMine: isMine,
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
              _buildInputArea(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateHeader(DateTime date) {
    final now = DateTime.now();
    String label;
    if (DateUtils.isSameDay(date, now)) {
      label = 'TODAY';
    } else if (DateUtils.isSameDay(date, DateUtils.addDaysToDate(now, -1))) {
      label = 'YESTERDAY';
    } else {
      label = DateFormat('MMM d, y').format(date).toUpperCase();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.black.withOpacity(0.05), thickness: 1.5)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.onSurfaceMuted.withOpacity(0.5),
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
          ),
          Expanded(child: Divider(color: Colors.black.withOpacity(0.05), thickness: 1.5)),
        ],
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20, 12, 20, 
        MediaQuery.of(context).padding.bottom + 12
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        children: [
          // Input
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.black.withOpacity(0.03)),
              ),
              child: TextField(
                controller: _messageController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                maxLength: Validators.maxChatMessageLength,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                style: AppTextStyles.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Share an update...',
                  hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Send Button
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              width: 48, height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF8A65).withOpacity(0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessageModel message;
  final bool isMine;

  const _MessageBubble({
    required this.message,
    required this.isMine,
  });

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat.Hm().format(message.timestamp);
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.1),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)],
              ),
              child: Center(
                child: Text(
                  message.senderName.characters.first.toUpperCase(),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          
          Flexible(
            child: Column(
              crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMine)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      message.senderName,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ),
                
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: isMine 
                      ? const LinearGradient(
                          colors: [Color(0xFFFF9A6C), Color(0xFFFF6B35)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                    color: isMine ? null : Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(isMine ? 20 : 4),
                      bottomRight: Radius.circular(isMine ? 4 : 20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isMine 
                          ? AppColors.primary.withOpacity(0.2)
                          : Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        message.content,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: isMine ? Colors.white : AppColors.secondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            timeStr,
                            style: TextStyle(
                              fontSize: 9,
                              color: isMine ? Colors.white.withOpacity(0.8) : AppColors.onSurfaceMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (isMine) ...[
                            const SizedBox(width: 4),
                            _buildStatusIcon(),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIcon() {
    if (message.status == MessageStatus.pending) {
      return const Icon(Icons.access_time_rounded, size: 10, color: Colors.white70);
    }
    if (message.status == MessageStatus.failed) {
      return const Text('Not sent. Tap to retry.',
          style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold));
    }
    return const Icon(Icons.done_rounded, size: 12, color: Colors.white);
  }
}

class _ChatTopoPainter extends CustomPainter {
  final double animationValue;
  final Color color;

  _ChatTopoPainter({required this.animationValue, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final centerX = size.width * 0.8;
    final centerY = size.height * 0.2;

    for (int i = 1; i <= 10; i++) {
      final path = Path();
      final radius = (i * 60.0) + (animationValue * 60.0);
      
      for (int angle = 0; angle < 360; angle += 10) {
        final radian = angle * math.pi / 180;
        final distortion = 15 * math.sin(radian * 3 + animationValue * math.pi * 2);
        final x = centerX + (radius + distortion) * math.cos(radian);
        final y = centerY + (radius + distortion) * math.sin(radian);
        
        if (angle == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChatTopoPainter oldDelegate) => true;
}
