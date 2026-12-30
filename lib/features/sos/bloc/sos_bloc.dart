import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/trip/trip_engine.dart';
import '../../../core/trip/trip_models.dart';
import '../../../core/trip/trip_store.dart';
import '../../../core/utils/api_errors.dart';
import 'sos_event.dart';
import 'sos_state.dart';

export 'sos_event.dart';
export 'sos_state.dart';

/// Raises and cancels an SOS. The request is saved first and then sent until
/// the server confirms it, by this bloc and by the background tracker.
class SosBloc extends Bloc<SosEvent, SosState> {
  final TripStore _store;
  final SosSender _sender;

  /// Tells the tracker to report immediately.
  final void Function() _wakeTracker;
  Timer? _timer;
  bool _sending = false;

  SosBloc({
    required TripStore store,
    required SosSender sender,
    required void Function() wakeTracker,
  })  : _store = store,
        _sender = sender,
        _wakeTracker = wakeTracker,
        super(const SosState()) {
    on<SosTriggerRequested>((e, emit) async {
      if (state.isRaised) return;
      await _store.saveSos(SosRequest(
        id: const Uuid().v4(),
        roomId: e.roomId,
        userId: e.userId,
        latitude: e.latitude,
        longitude: e.longitude,
      ));
      _wakeTracker();
      await _check(emit);
    });
    on<SosCancelRequested>((e, emit) async {
      final request = await _store.sos();
      if (request == null) return;
      await _store.saveSos(request.cancel());
      _wakeTracker();
      await _check(emit);
    });
    on<SosChecked>((e, emit) => _check(emit));
  }

  Future<void> _check(Emitter<SosState> emit) async {
    await _show(emit);
    if (state.phase == SosPhase.idle || _sending) return;
    _timer ??= Timer.periodic(
        const Duration(seconds: 5), (_) => add(const SosChecked()));
    _sending = true;
    try {
      await _sender.flush();
      await _show(emit);
    } catch (e) {
      debugPrint('SOS not delivered yet: $e');
      await _show(emit, failing: true);
    } finally {
      _sending = false;
    }
  }

  Future<void> _show(Emitter<SosState> emit, {bool? failing}) async {
    final request = await _store.sos();
    final receipt = await _store.receipt();
    final answered =
        request != null && receipt != null && receipt.answers(request);
    if (request == null ||
        (answered && (request.cancelled || receipt.error != null))) {
      _timer?.cancel();
      _timer = null;
      if (request != null) await _store.clearSos();
      emit(SosState(
        error: receipt?.error == null || request == null || request.cancelled
            ? null
            : errorText(RuleException(receipt!.error!)),
      ));
      return;
    }
    emit(SosState(
      phase: request.cancelled
          ? SosPhase.cancelling
          : answered
              ? SosPhase.active
              : SosPhase.sending,
      roomId: request.roomId,
      notified: answered ? receipt.notified : 0,
      failing: !answered && (failing ?? state.failing),
    ));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
