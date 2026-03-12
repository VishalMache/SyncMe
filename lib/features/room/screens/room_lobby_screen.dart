import "package:flutter/material.dart";
class RoomLobbyScreen extends StatelessWidget {
  final String roomId;
  const RoomLobbyScreen({super.key, required this.roomId});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Text("Lobby: $roomId")));
}
