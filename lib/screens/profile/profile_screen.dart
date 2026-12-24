// `pages/app/profile.vue` - the hub: what this child has done, and the account
// itself. The one screen with the sign-off footer.
//
// One account is one student, so there is no "Add student". Two older cases
// stay: a family that already had several still sees and switches between them,
// and an account with no student at all can set its one up.
//
// This is also the only place ownership is checked - `PATCH /students/{id}`
// verifies the child belongs to the caller. Everywhere else the student arrives
// on the token.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../models/models.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/support/support_widgets.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/app/push_card.dart';
import '../../widgets/profile/account_email_sheet.dart';
import '../../widgets/profile/profile_child_hero.dart';
import '../../widgets/profile/profile_link_tile.dart';
import '../../widgets/profile/student_form_sheet.dart';
import '../../widgets/shared.dart';
import '../../widgets/student/student_card.dart';
import '../../widgets/ui/ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int? _switchingId;
  String? _notice;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await context.read<AuthService>().refreshAccount();
    } catch (_) {
      // The cached account is good enough to render; a stale name is not a failure.
    }
  }

  Future<void> _switch(Student student) async {
    setState(() {
      _switchingId = student.id;
      _error = null;
    });

    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);

    try {
      await auth.switchStudent(student.id);
      router.go('/app');
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, 'Could not switch student.'));
    } finally {
      if (mounted) setState(() => _switchingId = null);
    }
  }

  Future<void> _openForm([Student? student]) async {
    final result = await showStudentFormSheet(context, student: student);
    if (result == null || !mounted) return;

    setState(() {
      _notice = result.notice;
      _error = result.error;
    });
  }

  Future<void> _editEmail(String? current) async {
    final notice = await showAccountEmailSheet(context, current: current);
    if (notice == null || !mounted) return;
    setState(() {
      _notice = notice;
      _error = null;
    });
  }

  Future<void> _logout() async {
    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);
    await auth.logout();
    router.go('/auth/login');
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text.toUpperCase(),
          style: AppText.body(size: 14, weight: FontWeight.w800, color: AppColors.ink600).copyWith(letterSpacing: 0.35),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final student = auth.student;
    final students = auth.students;
    final account = auth.account;
    const gap = SizedBox(height: 24);

    return AppPage(
      onRefresh: _refresh,
      children: [
        const SizedBox(height: 16),

        // The acting child leads the screen: their name IS the title.
        if (student != null) ...[
          ProfileChildHero(
            student: student,
            canSwitch: auth.hasSeveralChildren,
            onEdit: () => _openForm(student),
          ),
          gap,
        ],

        if (_notice != null) ...[UiAlert(_notice, tone: UiAlertTone.success), gap],
        if (_error != null) ...[
          UiAlert(_error, tone: UiAlertTone.error),
          gap,
        ],

        if (student != null) ...[
          _heading("${student.name}'s record"),
          ProfileLinkTile(
            to: '/app/progress',
            icon: 'progress',
            emoji: '📊',
            title: 'Progress',
            description: 'Accuracy, marks and every subject',
          ),
          const SizedBox(height: 12),
          const ProfileLinkTile(
            to: '/app/rewards',
            icon: 'rewards',
            emoji: '🎁',
            title: 'Rewards',
            description: 'Every badge, earned and still to come',
          ),
          const SizedBox(height: 12),
          const ProfileLinkTile(
            to: '/app/leaderboards',
            icon: 'rank',
            emoji: '🏆',
            title: 'Leaderboards',
            description: 'School, sub-district, district and state',
          ),
          gap,
        ],

        if (students.isEmpty) ...[
          // An account with no student yet.
          UiCard(
            child: UiEmptyState(
              emoji: '👋',
              title: 'Set up the student',
              description: 'Tell us who is studying and which class they are in, and you can begin.',
              child: UiButton(label: 'Start', onPressed: () => _openForm()),
            ),
          ),
          gap,
        ] else if (auth.hasSeveralChildren) ...[
          _heading('Students on this account'),
          for (final (i, s) in students.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            StudentCard(
              student: s,
              active: s.id == student?.id,
              switching: _switchingId == s.id,
              onSwitch: () => _switch(s),
              onEdit: () => _openForm(s),
            ),
          ],
          gap,
        ],

        // The account, last: a parent looks for it once.
        _heading('Account'),
        const ProfileLinkTile(
          to: '/app/tutorial',
          icon: 'tutorial',
          emoji: '📖',
          title: 'Tutorial',
          description: 'How to use the app, step by step',
        ),
        const SizedBox(height: 12),
        // Not a plan feature: a lapsed family can still report a wrong question.
        const HelpDeskTile(),
        const SizedBox(height: 12),
        ProfileLinkTile(
          to: '/app/subscription',
          icon: 'plan',
          emoji: '💳',
          title: context.watch<AuthStore>().hasSeveralChildren ? 'Plans' : 'Your plan',
          description: context.watch<AuthStore>().hasSeveralChildren
              ? "Each child's plan, and time left"
              : 'Time left, and what it covers',
        ),
        const SizedBox(height: 12),
        const PushCard(manage: true),
        gap,
        _heading('Your details'),
        UiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row('Name', account?.name ?? '—'),
              const SizedBox(height: 12),
              _row('Email', account?.email ?? 'Not set'),
              Align(
                alignment: Alignment.centerRight,
                child: UiButton(
                  variant: UiButtonVariant.ghost,
                  onPressed: () => _editEmail(account?.email),
                  child: Text(
                    account?.email == null ? 'Add email' : 'Change email',
                    style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _row('Phone', account?.phone ?? 'Not set'),
            ],
          ),
        ),
        gap,

        // Apart from the details above: leaving, and the small print.
        _heading('More'),
        UiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Google Play requires the privacy policy to be reachable in the app,
              // and a way to ask for the account to be deleted. There is no
              // self-serve endpoint yet: the page explains the request.
              UiButton(
                variant: UiButtonVariant.ghost,
                onPressed: () => launchUrl(
                  Uri.parse('${AppConfig.siteUrl}/privacy'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text('Privacy policy', style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink500)),
              ),
              UiButton(
                variant: UiButtonVariant.ghost,
                onPressed: () => launchUrl(
                  Uri.parse('${AppConfig.siteUrl}/delete-account'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text('Delete account', style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink500)),
              ),
              const SizedBox(height: 4),
              UiButton(
                variant: UiButtonVariant.ghost,
                onPressed: _logout,
                child: Text('Log out', style: AppText.body(size: 15.2, weight: FontWeight.w700, color: AppColors.wrong600)),
              ),
            ],
          ),
        ),

        const AppFooter(),
      ],
    );
  }

  Widget _row(String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.body(size: 14, color: AppColors.ink500)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink800),
            ),
          ),
        ],
      );
}
