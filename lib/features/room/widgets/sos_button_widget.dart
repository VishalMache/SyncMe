import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/services/location_service.dart';
import '../../sos/bloc/sos_bloc.dart';
import 'sos_confirmation_sheet.dart';

class SosButtonWidget extends StatelessWidget {
  final String roomId;
  const SosButtonWidget({super.key, required this.roomId});

  void _triggerSos(BuildContext context) {
    final locationService = context.read<LocationService>();
    final pos = locationService.lastPosition;
    final lat = pos?.latitude ?? 0.0;
    final lng = pos?.longitude ?? 0.0;
    
    context.read<SosBloc>().add(
      SosTriggerRequested(roomId: roomId, latitude: lat, longitude: lng)
    );
  }

  void _openConfirmation(BuildContext context) {
    final sosState = context.read<SosBloc>().state;
    if (sosState is SosActive) {
      // Cancel SOS
      context.read<SosBloc>().add(SosCancelRequested(
        roomId: roomId,
        sosEventId: sosState.sosEventId,
      ));
    } else {
      SosConfirmationSheet.show(
        context,
        onTrigger: () => _triggerSos(context),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SosBloc, SosState>(
      builder: (context, state) {
        final isActive = state is SosActive;
        // Optionally show cancelling indicator
        final isCancelling = state is SosCancelling;
        
        return GestureDetector(
          onLongPress: isCancelling ? null : () => _openConfirmation(context),
          onTap: isCancelling ? null : () => _openConfirmation(context),
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? Colors.white : const Color(0xFFC0392B),
              boxShadow: [
                BoxShadow(
                  color: (isActive ? const Color(0xFFC0392B) : const Color(0xFFC0392B)).withAlpha(80),
                  blurRadius: 16,
                  spreadRadius: isActive ? 8 : 4,
                  offset: const Offset(0, 4),
                )
              ],
              border: isActive ? Border.all(color: const Color(0xFFC0392B), width: 4) : null,
            ),
            child: isCancelling
                ? const Center(child: CircularProgressIndicator(color: Colors.white))
                : Icon(
                    isActive ? Icons.close_rounded : Icons.sos_rounded,
                    color: isActive ? const Color(0xFFC0392B) : Colors.white,
                    size: 36,
                  ),
          ),
        );
      },
    );
  }
}
