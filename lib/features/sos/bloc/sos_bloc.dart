import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/location_service.dart';
import 'sos_event.dart';
import 'sos_state.dart';

export 'sos_event.dart';
export 'sos_state.dart';

class SosBloc extends Bloc<SosEvent, SosState> {
  final LocationService _locationService;
  final SupabaseClient _client = Supabase.instance.client;

  SosBloc({required LocationService locationService})
      : _locationService = locationService,
        super(const SosIdle()) {
    on<SosTriggerRequested>(_onTriggerRequested);
    on<SosCancelRequested>(_onCancelRequested);
  }

  Future<void> _onTriggerRequested(
    SosTriggerRequested event,
    Emitter<SosState> emit,
  ) async {
    emit(const SosTriggering());
    
    // 1. Instantly start broadcasting SOS via LocationService (is_sos = true)
    _locationService.startSos();
    
    // 2. Invoke the Edge Function 'trigger-sos' to alert offline users via FCM
    try {
      final response = await _client.functions.invoke(
        'trigger-sos',
        body: {
          'room_id': event.roomId,
          'latitude': event.latitude,
          'longitude': event.longitude,
        },
      );
      
      final data = response.data;
      final String sosEventId = (data as Map)['sos_event_id'] as String;

      debugPrint('🚨 SOS BLOC: triggered cloud function successfully');
      emit(SosActive(DateTime.now(), sosEventId));
    } catch (e) {
      debugPrint('❌ SOS BLOC: failed to trigger function → $e');
      emit(SosError('Failed to trigger SOS notification: $e'));
      // Fallback: stay active on the map via realtime broadcast
      emit(SosActive(DateTime.now(), 'local-only')); 
    }
  }

  Future<void> _onCancelRequested(
    SosCancelRequested event,
    Emitter<SosState> emit,
  ) async {
    emit(const SosCancelling());
    
    // 1. Stop broadcasting SOS realtime
    _locationService.stopSos();
    
    // 2. Invoke edge function to send all-clear
    try {
      if (event.sosEventId != 'local-only') {
        await _client.functions.invoke(
          'cancel-sos',
          body: {
            'sos_event_id': event.sosEventId,
          },
        );
      }
      debugPrint('ℹ️ SOS BLOC: cancelled cloud function successfully');
      emit(const SosIdle());
    } catch (e) {
      debugPrint('❌ SOS BLOC: failed to cancel function → $e');
      emit(SosError('Failed to cancel SOS notification: $e'));
      // Fallback: idle state since realtime is already stopped
      emit(const SosIdle());
    }
  }
}
