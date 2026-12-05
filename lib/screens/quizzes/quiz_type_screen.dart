import 'package:material_ui/material_ui.dart';

class QuizTypeScreen extends StatelessWidget {
  const QuizTypeScreen({super.key, required this.type});
  final String type;
  @override
  Widget build(BuildContext context) => const Center(child: Text('QuizTypeScreen'));
}
