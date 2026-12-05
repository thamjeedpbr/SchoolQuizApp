import 'package:material_ui/material_ui.dart';

class PlayScreen extends StatelessWidget {
  const PlayScreen({super.key, required this.query});
  final Map<String, String> query;
  @override
  Widget build(BuildContext context) => const Center(child: Text('PlayScreen'));
}
