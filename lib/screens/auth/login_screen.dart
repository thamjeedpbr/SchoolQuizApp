import 'package:material_ui/material_ui.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.next});
  final String? next;
  @override
  Widget build(BuildContext context) => const Center(child: Text('LoginScreen'));
}
