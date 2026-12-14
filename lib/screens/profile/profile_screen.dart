// `pages/app/profile.vue` - the hub: what this child has done, who else is on
// the account, and the account itself. The one screen with the sign-off footer.
//
// This is also the only place ownership is checked - `PATCH /students/{id}`
// verifies the child belongs to the caller. Everywhere else the student arrives
// on the token.

import 'package:flutter/gestures.dart';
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

  /// Set when the refusal was "no room for another child", which has a way out.
  bool _limitReached = false;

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
      _limitReached = result.limitReached;
    });
  }

  Future<void> _logout() async {
    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);
    await auth.logout();
    router.go('/auth/login');
  }

  Widget _heading(String text, {Widget? action}) {
    final label = Text(
      text.toUpperCase(),
      style: AppText.body(size: 14, weight: FontWeight.w800, color: AppColors.ink400).copyWith(letterSpacing: 0.35),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: action == null
          ? label
          : Row(children: [Expanded(child: label), const SizedBox(width: 12), action]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final student = auth.student;
    final students = auth.students;
    final account = auth.account;
    final canAdd = (account?.studentSlotsFree ?? 1) > 0;
    final slots = account?.studentSlots;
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
          UiAlert(
            null,
            tone: _limitReached ? UiAlertTone.warning : UiAlertTone.error,
            child: _limitReached
                ? Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${_error!} ', style: AppText.body(size: 14, color: AppColors.accent600)),
                      GestureDetector(
                        onTap: () => context.push('/app/subscription'),
                        child: Text(
                          'See your plan',
                          style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.accent600)
                              .copyWith(decoration: TextDecoration.underline),
                        ),
                      ),
                    ],
                  )
                : Text(_error!, style: AppText.body(size: 14, color: AppColors.wrong700)),
          ),
          gap,
        ],

        if (student != null) ...[
          _heading("${student.name}'s record"),
          ProfileLinkTile(
            to: '/app/progress',
            icon: 'progress',
            emoji: '📊',
            title: 'Progress',
            description: 'Level, streak and every subject',
            badge: student.progress.streakCurrent > 0 ? '🔥 ${student.progress.streakCurrent}' : null,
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
            description: 'Class, school, district and state',
          ),
          gap,
        ],

        _heading(
          'Students on this account',
          // Secondary: adding a student is a once-a-year action. Hidden when
          // the plan has no room left - a button that can only be refused is
          // worse than none.
          action: students.isEmpty || !canAdd
              ? null
              : UiButton(
                  label: 'Add student',
                  size: UiButtonSize.sm,
                  variant: UiButtonVariant.secondary,
                  onPressed: () => _openForm(),
                ),
        ),
        if (students.isEmpty)
          // An account with no children yet - a parent who just registered.
          UiCard(
            child: UiEmptyState(
              emoji: '👋',
              title: 'Add your first student',
              description:
                  'Everything about learning belongs to a student — their class, their language, their points and their rank. Add one to begin.',
              child: UiButton(label: 'Add student', onPressed: () => _openForm()),
            ),
          )
        else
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
        // No room on the plan: say so quietly, with the one way to get more.
        if (students.isNotEmpty && !canAdd) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: slots == 1 ? 'Your plan covers one student. ' : 'Your plan covers ${slots ?? students.length} students. ',
                ),
                TextSpan(
                  text: 'See plans',
                  style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.brand700),
                  recognizer: TapGestureRecognizer()..onTap = () => context.go('/app/subscription'),
                ),
                const TextSpan(text: ' to add another.'),
              ]),
              style: AppText.body(size: AppText.sm, color: AppColors.ink500),
            ),
          ),
        ],
        gap,

        // The account, last: a parent looks for it once.
        _heading('Account'),
        // Not a plan feature: a lapsed family can still report a wrong question.
        const HelpDeskTile(),
        const SizedBox(height: 12),
        const ProfileLinkTile(
          to: '/app/subscription',
          emoji: '💳',
          title: 'Your plan',
          description: 'What your family is on, and what it covers',
        ),
        const SizedBox(height: 12),
        UiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row('Name', account?.name ?? '—'),
              const SizedBox(height: 12),
              _row('Email', account?.email ?? 'Not set'),
              const SizedBox(height: 12),
              _row('Phone', account?.phone ?? 'Not set'),
              const SizedBox(height: 16),
              UiButton(
                variant: UiButtonVariant.ghost,
                onPressed: _logout,
                child: Text('Log out', style: AppText.body(size: 15.2, weight: FontWeight.w700, color: AppColors.wrong600)),
              ),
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
