import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../model/room_model.dart';
import '../repository/room_repository.dart';

const _consentKey = 'location_consent';

/// Asks for everything location sharing needs and starts it.
/// Returns whether this phone now shares its location with [room].
Future<bool> startSharing(BuildContext context, RoomModel room) async {
  final trip = context.read<TripCubit>();
  final rooms = context.read<RoomRepository>();
  final auth = context.read<AuthBloc>().state;
  final messenger = ScaffoldMessenger.of(context);
  if (trip.state.isSharing(room.id)) return true;
  if (auth is! AuthAuthenticated) return false;

  final other = trip.state.trip;
  if (other != null) {
    final switchTrip = await _ask(
      context,
      title: 'Switch trip?',
      text: 'You are sharing your location with "${other.roomName}". '
          'That stops when you start sharing with "${room.name}".',
      yes: 'Switch',
    );
    if (!switchTrip || !context.mounted) return false;
  }

  // Google Play requires this explanation before the permission request.
  if (HiveService.appPrefs.get(_consentKey) != true) {
    final agreed = await _ask(
      context,
      title: 'Share your location?',
      text: 'SyncMe collects your precise location and battery level to show '
          'them to the members of "${room.name}" and to record your route, '
          'even when the app is closed or not in use.\n\n'
          'Sharing continues until you tap Stop sharing, leave the room, sign '
          'out, or the trip ends. A notification is visible the whole time.',
      yes: 'Agree',
      no: 'Not now',
    );
    if (!agreed) return false;
    await HiveService.appPrefs.put(_consentKey, true);
  }

  if (!await Geolocator.isLocationServiceEnabled()) {
    if (!context.mounted) return false;
    if (await _ask(context,
        title: 'Turn on location',
        text: 'Location is turned off on this phone.',
        yes: 'Open settings')) {
      await Geolocator.openLocationSettings();
    }
    return false;
  }

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    if (!context.mounted) return false;
    if (await _ask(context,
        title: 'Permission needed',
        text: 'Allow SyncMe to use your location in the app settings.',
        yes: 'Open settings')) {
      await Geolocator.openAppSettings();
    }
    return false;
  }
  if (permission == LocationPermission.denied) return false;

  await FlutterForegroundTask.requestNotificationPermission();
  String? meshKey;
  try {
    meshKey = await rooms.getMeshKey(room.id);
  } catch (_) {
    // Only sharing between nearby phones without internet needs the key.
  }
  final started = await trip.start(
    roomId: room.id,
    roomName: room.name,
    userId: auth.user.id,
    meshKey: meshKey,
  );
  if (!started) {
    messenger.showSnackBar(const SnackBar(
        content: Text('Location sharing did not start. Please try again.')));
  }
  return started;
}

Future<bool> _ask(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String no = 'Cancel',
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: Text(no)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;
