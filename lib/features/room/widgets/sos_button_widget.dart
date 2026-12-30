import 'package:lucide_icons_flutter/lucide_icons.dart';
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
      {super.key, required this.room, this.size = 74, this.onSent});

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
    if (safe) bloc.add(const SosCancelRequested());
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
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: raised ? Colors.white : _red,
                border: Border.all(color: raised ? _red : Colors.white, width: 4),
                boxShadow: lakeShadow,
              ),
              child: cancelling
                  ? const CircularProgressIndicator(color: _red)
                  : raised
                      ? Icon(LucideIcons.x, color: _red, size: size * 0.46)
                      : Text('SOS',
                          style: AppTextStyles.headlineMedium.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: size * 0.26)),
            ),
          ),
        );
      },
    );
  }
}
