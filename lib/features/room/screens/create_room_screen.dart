import "package:flutter/material.dart";
class CreateRoomScreen extends StatelessWidget {
  final String groupId;
  const CreateRoomScreen({super.key, required this.groupId});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Text("Create Room: $groupId")));
}
