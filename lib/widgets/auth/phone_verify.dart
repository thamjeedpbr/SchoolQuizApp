// `components/auth/AuthPhoneVerify.vue` - "prove this number is yours".
//
// It does not know what the proof is for: the caller hands it [begin] (how to
// open a verification) and is told [onVerified] with the reference to spend.
//
//  - OTP: a six-digit code arrives on WhatsApp; the child types it in.
//  - WhatsApp: one big button opens WhatsApp with the message already typed;
//    the child presses send there, and this screen notices on its own by
//    polling. Nothing to copy, nothing to type.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../services/phone_verification.dart';
import '../../services/whatsapp_apps.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

class PhoneVerifyStep extends StatefulWidget {
  const PhoneVerifyStep({
    super.key,
    required this.phone,
    required this.service,
    required this.begin,
    required this.onVerified,
    required this.onBack,
    this.initial,
    this.launchNow = false,
    this.apps = const WhatsAppApps(),
  });

  final String phone;
  final PhoneVerification service;

  /// Opens a new verification (also used for "send again").
  final Future<PhoneVerificationStart> Function() begin;
  final ValueChanged<String> onVerified;
  final VoidCallback onBack;

  /// One the caller already opened - log-in starts it and launches WhatsApp
  /// in the same tap, so this step begins straight at "waiting".
  final PhoneVerificationStart? initial;

  /// Open WhatsApp straight away, without waiting for the button - log-in's
  /// one tap. Only for a WhatsApp-method [initial].
  final bool launchNow;

  /// Which WhatsApp apps the phone has. Replaced in tests.
  final WhatsAppApps apps;

  @override
  State<PhoneVerifyStep> createState() => _PhoneVerifyStepState();
}

class _PhoneVerifyStepState extends State<PhoneVerifyStep> {
  final _code = TextEditingController();

  PhoneVerificationStart? _verification;
  bool _starting = false;
  bool _checking = false;
  bool _expired = false;
  bool _opened = false;
  String? _error;

  /// The WhatsApp apps installed, when the phone can say (Android). Two means
  /// a choice: the message must go from the one that uses the typed number.
  List<WhatsAppApp> _apps = const [];
  bool get _choose => _apps.length > 1;

  /// "Send again" stays greyed out for a minute, matching the server's cooldown.
  DateTime _resendAt = DateTime.now().add(const Duration(seconds: 60));
  Timer? _ticker;
  Timer? _poller;
  bool _done = false;

  String get _masked {
    final p = widget.phone;
    return p.length < 4 ? p : '${p.substring(0, 2)}••••••${p.substring(p.length - 2)}';
  }

  int get _resendIn => _resendAt.difference(DateTime.now()).inSeconds.clamp(0, 60);

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      // Only while the countdown shows; after that there is nothing to redraw.
      if (mounted && _resendIn > 0) setState(() {});
    });
    final initial = widget.initial;
    if (initial != null) {
      _verification = initial;
      _schedulePoll();
      _loadApps(launch: widget.launchNow && initial.method == 'whatsapp');
    } else {
      _loadApps();
      _open();
    }
  }

  /// With [launch], opens WhatsApp straight away - unless there are two to
  /// choose between, which only the child can do.
  Future<void> _loadApps({bool launch = false}) async {
    final apps = await widget.apps.installed();
    if (!mounted) return;
    setState(() => _apps = apps);
    final v = _verification;
    if (!launch || v == null || _choose) return;
    _launch(v, apps.isEmpty ? null : apps.single);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _poller?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() {
      _starting = true;
      _error = null;
      _expired = false;
      _opened = false;
      _code.clear();
    });
    try {
      final v = await widget.begin();
      if (!mounted) return;
      setState(() {
        _verification = v;
        _resendAt = DateTime.now().add(const Duration(seconds: 60));
      });
      _schedulePoll();
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiError ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  /// Sends the child to WhatsApp with the message already written. If it will
  /// not open, the button and the number and text to send by hand are still
  /// on screen, so a failure here is never fatal.
  ///
  /// [app] opens that one exactly; without it the phone picks.
  Future<void> _launch(PhoneVerificationStart v, [WhatsAppApp? app]) async {
    final url = v.waUrl;
    if (url == null) return;
    setState(() => _opened = true);
    if (app != null && await widget.apps.open(app, number: v.waNumber, text: v.waText ?? '')) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      // See above: the manual route is right there.
    }
  }

  void _finish(String reference) {
    if (_done) return;
    _done = true;
    _poller?.cancel();
    widget.onVerified(reference);
  }

  Future<void> _submitCode() async {
    final v = _verification;
    if (v == null || _code.text.length != 6 || _checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await widget.service.verifyCode(v.reference, _code.text);
      _finish(v.reference);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is ApiError && e.code == 'PHONE_NOT_VERIFIED'
            ? 'That code is not right, or it has expired. Check it, or ask for a new one.'
            : 'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  /// Asks every two and a half seconds whether the message has arrived. Stops
  /// when it has, when the attempt expires, or when the screen goes.
  void _schedulePoll() {
    _poller?.cancel();
    if (_verification?.method != 'whatsapp') return;

    _poller = Timer(const Duration(milliseconds: 2500), () async {
      final current = _verification;
      if (current == null || !mounted) return;
      try {
        final result = await widget.service.status(current.reference);
        if (!mounted) return;
        if (result == 'verified') return _finish(current.reference);
        if (result == 'expired' || result == 'used') return setState(() => _expired = true);
      } catch (_) {
        // A blip in the connection: try again on the next tick.
      }
      if (mounted) _schedulePoll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = _verification;
    final body = AppText.body(size: 14, color: AppColors.ink600);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 16)],
        if (v == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: _starting
                ? Column(
                    children: [
                      const UiSpinner(),
                      const SizedBox(height: 12),
                      Text('Getting things ready…', style: body),
                    ],
                  )
                : UiButton(label: 'Try again', size: UiButtonSize.lg, block: true, onPressed: _open),
          )
        else if (v.method == 'otp') ...[
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'We sent a six-digit code on WhatsApp to '),
                TextSpan(
                  text: _masked,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink800),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            style: body,
          ),
          const SizedBox(height: 16),
          UiField(
            label: 'Six-digit code',
            hint: 'It works for 10 minutes.',
            required: true,
            child: UiInput(
              controller: _code,
              placeholder: '000000',
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              textAlign: TextAlign.center,
              style: AppText.body(
                size: 24,
                weight: FontWeight.w700,
                color: AppColors.ink800,
              ).copyWith(letterSpacing: 8),
              onChanged: (value) {
                final digits = value.replaceAll(RegExp(r'\D+'), '');
                final six = digits.length > 6 ? digits.substring(0, 6) : digits;
                if (six != value) {
                  _code.value = TextEditingValue(
                    text: six,
                    selection: TextSelection.collapsed(offset: six.length),
                  );
                }
                setState(() {});
                if (six.length == 6) _submitCode();
              },
            ),
          ),
          const SizedBox(height: 16),
          UiButton(
            label: 'Check my code',
            size: UiButtonSize.lg,
            block: true,
            loading: _checking,
            onPressed: _code.text.length == 6 ? _submitCode : null,
          ),
          const SizedBox(height: 8),
          UiButton(
            label: _resendIn > 0 ? 'Send a new code in ${_resendIn}s' : 'Send a new code',
            variant: UiButtonVariant.ghost,
            block: true,
            loading: _starting,
            onPressed: _resendIn > 0 ? null : _open,
          ),
        ] else if (!_expired) ...[
          for (final (i, step) in [
            _choose
                ? 'Choose the WhatsApp that uses $_masked. It opens with a message already written.'
                : 'Tap the button. WhatsApp opens with a message already written.',
            'Press send. It has to come from $_masked - if you have two WhatsApps, use the one with this number.',
            'Come back here. We will carry on by ourselves.',
          ].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: AppColors.brand50, shape: BoxShape.circle),
                    child: Text(
                      '${i + 1}',
                      style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.brand700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(step, style: AppText.body(size: 14, color: AppColors.ink700)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (_choose)
            for (final (i, app) in _apps.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              UiButton(
                label: 'Open ${app.label}',
                size: UiButtonSize.lg,
                block: true,
                variant: i == 0 ? UiButtonVariant.primary : UiButtonVariant.secondary,
                onPressed: v.waUrl == null ? null : () => _launch(v, app),
              ),
            ]
          else
            UiButton(
              label: 'Open WhatsApp',
              size: UiButtonSize.lg,
              block: true,
              onPressed: v.waUrl == null ? null : () => _launch(v, _apps.isEmpty ? null : _apps.single),
            ),
          if (_opened) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(16)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const UiSpinner(size: 16),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Waiting for your message…',
                      style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.brand700),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text('WhatsApp did not open? Send this message to +${v.waNumber ?? ''} from $_masked:', style: body),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: AppColors.ink50, borderRadius: BorderRadius.circular(12)),
            child: SelectableText(
              v.waText ?? '',
              textAlign: TextAlign.center,
              style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink800),
            ),
          ),
        ] else ...[
          const UiAlert(
            'We did not get your message in time. Start again and send it straight away.',
            title: 'That took too long',
            tone: UiAlertTone.warning,
          ),
          const SizedBox(height: 12),
          UiButton(label: 'Start again', size: UiButtonSize.lg, block: true, loading: _starting, onPressed: _open),
        ],
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: widget.onBack,
            child: Text(
              'Change the number',
              style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.brand700),
            ),
          ),
        ),
      ],
    );
  }
}
