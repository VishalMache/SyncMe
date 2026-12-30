import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../sos/bloc/sos_bloc.dart';
import '../model/room_model.dart';
import 'share_location.dart';
import 'sos_confirmation_sheet.dart';

class SosButtonWidget extends StatelessWidget {
  static const _red = Color(0xFFC0392B);

  final RoomModel room;
  const SosButtonWidget({super.key, required this.room});

  void _trigger(BuildContext context) {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    final position = context.read<TripCubit>().state.position;
    context.read<SosBloc>().add(SosTriggerRequested(
          roomId: room.id,
          userId: auth.user.id,
          latitude: position?.latitude,
          longitude: position?.longitude,
        ));
    // Helpers need the position, also when it was not shared until now.
    startSharing(context, room);
  }

  Future<void> _cancel(BuildContext context) async {
    final bloc = context.read<SosBloc>();
    final safe = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Are you safe?'),
        content: const Text('Your group will be told that you no longer need help.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep SOS on')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('I am safe')),
        ],
      ),
    );
    if (safe == true) bloc.add(const SosCancelRequested());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SosBloc, SosState>(
      builder: (context, state) {
        final raised = state.isRaised;
        final cancelling = state.phase == SosPhase.cancelling;
        return Semantics(
          button: true,
          label: raised ? 'Cancel SOS' : 'Send SOS',
          child: GestureDetector(
            onTap: cancelling
                ? null
                : () => raised
                    ? _cancel(context)
                    : SosConfirmationSheet.show(context,
                        onTrigger: () => _trigger(context)),
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: raised ? Colors.white : _red,
                boxShadow: [
                  BoxShadow(
                    color: _red.withAlpha(80),
                    blurRadius: 16,
                    spreadRadius: raised ? 8 : 4,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: raised ? Border.all(color: _red, width: 4) : null,
              ),
              child: cancelling
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white))
                  : Icon(
                      raised ? Icons.close_rounded : Icons.sos_rounded,
                      color: raised ? _red : Colors.white,
                      size: 36,
                    ),
            ),
          ),
        );
      },
    );
  }
}
