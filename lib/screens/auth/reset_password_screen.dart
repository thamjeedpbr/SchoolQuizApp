import 'package:material_ui/material_ui.dart';

class ResetPasswordScreen extends StatelessWidget {
  const ResetPasswordScreen({super.key, this.login});
  final String? login;
  @override
  Widget build(BuildContext context) => const Center(child: Text('ResetPasswordScreen'));
}
