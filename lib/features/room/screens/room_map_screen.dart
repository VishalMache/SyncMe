import "package:flutter/material.dart";
class RoomMapScreen extends StatelessWidget {
  final String roomId;
  const RoomMapScreen({super.key, required this.roomId});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Text("Map: $roomId")));
}
