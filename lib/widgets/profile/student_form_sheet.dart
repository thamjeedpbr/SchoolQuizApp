// The add/edit-child sheet on the profile (the web's `<UiModal>` around
// `<StudentForm>`), with the save logic from `pages/app/profile.vue`.
//
// The sheet owns pending/errors because it is its own route: the page's
// setState would not reach it. A failure that is not about a field is shown
// inside the sheet (on the web it sat on the page, behind the modal); the one
// exception is "no room for another child", which closes the sheet so the page
// can show the way out ("See your plan").

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../student/student_form.dart';

class StudentSheetResult {
  const StudentSheetResult({this.notice, this.error, this.limitReached = false});
  final String? notice;
  final String? error;
  final bool limitReached;
}

Future<StudentSheetResult?> showStudentFormSheet(BuildContext context, {Student? student}) {
  return showModalBottomSheet<StudentSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    backgroundColor: AppColors.white,
    barrierColor: AppColors.ink900.withValues(alpha: 0.5),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92, maxWidth: 448),
    builder: (_) => _StudentFormSheet(student: student),
  );
}

class _StudentFormSheet extends StatefulWidget {
  const _StudentFormSheet({this.student});
  final Student? student;

  @override
  State<_StudentFormSheet> createState() => _StudentFormSheetState();
}

class _StudentFormSheetState extends State<_StudentFormSheet> {
  bool _pending = false;
  Map<String, String> _errors = {};
  String? _error;

  Future<void> _save(Map<String, dynamic> values) async {
    setState(() {
      _pending = true;
      _errors = {};
      _error = null;
    });

    final api = context.read<ApiClient>();
    final auth = context.read<AuthService>();
    final nav = Navigator.of(context);
    final editing = widget.student;

    try {
      if (editing != null) {
        await api.patch('students/${editing.id}', body: values);
      } else {
        await api.post('students', body: values);
      }

      await auth.refreshAccount();
      nav.pop(StudentSheetResult(notice: editing != null ? 'Saved.' : 'Student added.'));
    } on ApiError catch (e) {
      if (!mounted) return;
      // A limit is not a failure - it is a thing they can fix, so say how.
      if (e.code == 'STUDENT_LIMIT_REACHED') {
        nav.pop(StudentSheetResult(error: e.message, limitReached: true));
        return;
      }
      setState(() {
        _error = e.errors.isEmpty ? e.message : null;
        _errors = {
          for (final entry in e.errors.entries)
            if (entry.value.isNotEmpty) entry.key: entry.value.first,
        };
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.student;

    return PopScope(
      canPop: !_pending,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      student != null ? 'Edit ${student.name}' : 'Add student',
                      style: AppText.display(size: 20, weight: FontWeight.w700),
                    ),
                  ),
                  Semantics(
                    label: 'Close',
                    button: true,
                    child: InkResponse(
                      onTap: _pending ? null : () => Navigator.of(context).maybePop(),
                      radius: 22,
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(Icons.close_rounded, size: 18, color: AppColors.ink400),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: StudentForm(
                key: ValueKey(student?.id ?? 'new'),
                student: student,
                pending: _pending,
                errors: _errors,
                error: _error,
                onSubmit: _save,
                onCancel: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
