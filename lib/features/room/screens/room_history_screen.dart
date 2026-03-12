import "package:flutter/material.dart";
class RoomHistoryScreen extends StatelessWidget {
  final String roomId;
  const RoomHistoryScreen({super.key, required this.roomId});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Text("History: $roomId")));
}
