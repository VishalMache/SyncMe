import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../../core/widgets/lake.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../sos/bloc/sos_bloc.dart';
import '../model/room_model.dart';
import 'share_location.dart';
import 'sos_confirmation_sheet.dart';

class SosButtonWidget extends StatelessWidget {
  static const _red = AppColors.error;

  final RoomModel room;
  final double size;

  /// Called after the SOS went out, for example to open the live map.
  final VoidCallback? onSent;
  const SosButtonWidget(
      {super.key, required this.room, this.size = 56, this.onSent});

  void _trigger(BuildContext context) {
    // The map can close during the countdown, for example when the trip ends.
    if (!context.mounted) return;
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
    onSent?.call();
  }

  Future<void> _cancel(BuildContext context) async {
    final bloc = context.read<SosBloc>();
    final safe = await lakeConfirm(
      context,
      title: 'Are you safe?',
      text: 'Your group will be told that you no longer need help.',
      yes: 'I am safe',
      no: 'Keep SOS on',
    );
    if (safe && !bloc.isClosed) bloc.add(const SosCancelRequested());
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
          child: Material(
            color: raised ? Colors.white : _red,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: raised
                  ? const BorderSide(color: _red, width: 2)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: cancelling
                  ? null
                  : () => raised
                      ? _cancel(context)
                      : SosConfirmationSheet.show(context,
                          onTrigger: () => _trigger(context)),
              child: SizedBox(
                width: size + 20,
                height: size,
                child: Center(
                  child: cancelling
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(
                              color: _red, strokeWidth: 3))
                      : Text(raised ? 'Cancel' : 'SOS',
                          style: AppTextStyles.labelLarge.copyWith(
                              color: raised ? _red : Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: raised ? 14 : 17)),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
