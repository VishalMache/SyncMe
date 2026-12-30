import '../../../core/utils/api_errors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../bloc/map_bloc.dart';
import '../model/shared_pin_model.dart';
import '../repository/pin_repository.dart';

/// Slide-up sheet shown when a dropped pin is tapped.
class PinDetailSheet extends StatelessWidget {
  final SharedPinModel pin;
  final String roomCreatorId;

  const PinDetailSheet({
    super.key,
    required this.pin,
    required this.roomCreatorId,
  });

  static void show(
    BuildContext context, {
    required SharedPinModel pin,
    required String roomCreatorId,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<MapBloc>()),
        ],
        child: RepositoryProvider.value(
          value: context.read<PinRepository>(),
          child: PinDetailSheet(pin: pin, roomCreatorId: roomCreatorId),
        ),
      ),
    );
  }

  Color get _typeColor => switch (pin.type) {
        'meetup' => const Color(0xFF27AE60),
        'danger' => const Color(0xFFE67E22),
        _ => const Color(0xFF2980B9),
      };

  String get _typeLabel => switch (pin.type) {
        'meetup' => '📍 Meetup',
        'danger' => '⚠️ Danger',
        _ => '🔵 Custom',
      };

  String _timeAgo() {
    final diff = DateTime.now().difference(pin.createdAt.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  bool _canRemove() {
    final uid = Supabase.instance.client.auth.currentUser?.id ?? '';
    return pin.creatorId == uid || roomCreatorId == uid;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _typeColor.withAlpha(25),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.push_pin_rounded,
                          color: _typeColor, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pin.label,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _typeColor.withAlpha(20),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _typeLabel,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: _typeColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _timeAgo(),
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  color: Color(0xFF95A5A6),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (pin.note != null && pin.note!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Text(
                    pin.note!,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: Color(0xFF5D6D7E),
                    ),
                  ),
                ],

                if (_canRemove()) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () => _removePin(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFC0392B),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.delete_rounded, size: 18),
                      label: const Text(
                        'Remove Pin',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _removePin(BuildContext context) async {
    final pins = context.read<PinRepository>();
    final map = context.read<MapBloc>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    try {
      await pins.removePin(pin.id);
      if (!map.isClosed) map.add(MapPinRemoved(pin.id));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }
}
