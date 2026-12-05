import 'package:material_ui/material_ui.dart';

class LeaderboardsScreen extends StatelessWidget {
  const LeaderboardsScreen({super.key, required this.query});
  final Map<String, String> query;
  @override
  Widget build(BuildContext context) => const Center(child: Text('LeaderboardsScreen'));
}
