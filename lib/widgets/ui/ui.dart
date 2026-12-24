import 'dart:math' as math;

// The UI kit - one Flutter widget per `components/ui/Ui*.vue` in the web app.
//
// Same names, same variants, same sizes, so a screen ported from Vue reads the
// same: `<UiButton variant="secondary" size="lg">` is
// `UiButton(variant: UiButtonVariant.secondary, size: UiButtonSize.lg, ...)`.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';

import 'english_input.dart';

// ---------------------------------------------------------------------------
// UiButton
// ---------------------------------------------------------------------------

/// Tailwind's default transition curve, `cubic-bezier(.4, 0, .2, 1)`.
const kTwEase = Cubic(0.4, 0, 0.2, 1);

/// The web's bounce, `cubic-bezier(.34, 1.56, .64, 1)` (`animate-pop-in`).
const kPopEase = Cubic(0.34, 1.56, 0.64, 1);

/// [ms], or nothing when the phone asks for reduced motion - the web's
/// `prefers-reduced-motion` rule collapses every transition the same way.
Duration motionMs(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

enum UiButtonVariant { primary, secondary, ghost, white, danger, success }

enum UiButtonSize { sm, md, lg }

/// Every button in the app. Primary is PINK, not purple - purple is what the
/// app is; pink is what it wants you to do.
class UiButton extends StatefulWidget {
  const UiButton({
    super.key,
    this.label,
    this.child,
    this.onPressed,
    this.variant = UiButtonVariant.primary,
    this.size = UiButtonSize.md,
    this.loading = false,
    this.disabled = false,
    this.block = false,
    this.icon,
    this.trailing,
  });

  final String? label;
  final Widget? child;
  final VoidCallback? onPressed;
  final UiButtonVariant variant;
  final UiButtonSize size;

  /// Shows a spinner and blocks taps. Keeps its width, so nothing jumps.
  final bool loading;
  final bool disabled;
  final bool block;
  final Widget? icon;
  final Widget? trailing;

  @override
  State<UiButton> createState() => _UiButtonState();
}

class _UiButtonState extends State<UiButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.disabled || widget.loading || widget.onPressed == null;

    final (Color bg, Color fg, Color? border, List<BoxShadow>? shadow) = switch (widget.variant) {
      UiButtonVariant.primary => (_down ? AppColors.pink700 : AppColors.pink500, AppColors.white, null, AppShadows.lift),
      UiButtonVariant.secondary => (_down ? AppColors.brand100 : AppColors.white, AppColors.brand600, AppColors.brand600, null),
      UiButtonVariant.ghost => (_down ? AppColors.ink200 : Colors.transparent, AppColors.ink600, null, null),
      UiButtonVariant.white => (_down ? AppColors.brand100 : AppColors.white, AppColors.brand700, null, AppShadows.card),
      UiButtonVariant.danger => (_down ? AppColors.wrong700 : AppColors.wrong600, AppColors.white, null, null),
      UiButtonVariant.success => (_down ? AppColors.correct700 : AppColors.correct600, AppColors.white, null, null),
    };

    final (double h, double px, double fs, double gap) = switch (widget.size) {
      UiButtonSize.sm => (36.0, 14.0, 14.0, 6.0),
      UiButtonSize.md => (44.0, 20.0, 15.2, 8.0),
      UiButtonSize.lg => (56.0, 28.0, 18.0, 10.0),
    };

    final text = widget.child ??
        Text(
          widget.label ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.body(size: fs, weight: FontWeight.w700, color: fg),
        );

    final content = Row(
      mainAxisSize: widget.block ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading) ...[
          UiSpinner(size: 16, color: fg),
          SizedBox(width: gap),
        ] else if (widget.icon != null) ...[
          IconTheme(data: IconThemeData(color: fg, size: fs + 4), child: widget.icon!),
          SizedBox(width: gap),
        ],
        Flexible(child: DefaultTextStyle.merge(style: AppText.body(size: fs, weight: FontWeight.w700, color: fg), child: text)),
        if (widget.trailing != null) ...[
          SizedBox(width: gap),
          IconTheme(data: IconThemeData(color: fg, size: fs + 4), child: widget.trailing!),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: !isDisabled,
      child: GestureDetector(
        onTapDown: isDisabled ? null : (_) => setState(() => _down = true),
        onTapUp: isDisabled ? null : (_) => setState(() => _down = false),
        onTapCancel: isDisabled ? null : () => setState(() => _down = false),
        onTap: isDisabled ? null : widget.onPressed,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: motionMs(context, 150),
          curve: kTwEase,
          // The web does not transition opacity: disabled snaps to half.
          child: Opacity(
            opacity: (widget.disabled || (widget.onPressed == null && !widget.loading)) ? 0.5 : (widget.loading ? 0.5 : 1),
            child: AnimatedContainer(
              duration: motionMs(context, 150),
              curve: kTwEase,
              height: h,
              width: widget.block ? double.infinity : null,
              padding: EdgeInsets.symmetric(horizontal: px),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: AppRadii.pillBorder,
                border: border == null ? null : Border.all(color: border, width: 2),
                boxShadow: shadow,
              ),
              alignment: Alignment.center,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiCard
// ---------------------------------------------------------------------------

/// `rounded-card bg-white shadow-card`, padded `p-4` by default.
class UiCard extends StatelessWidget {
  const UiCard({super.key, required this.child, this.padded = true, this.padding, this.onTap, this.color});

  final Widget child;
  final bool padded;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding ?? (padded ? const EdgeInsets.all(16) : EdgeInsets.zero),
      decoration: BoxDecoration(
        color: color ?? AppColors.white,
        borderRadius: AppRadii.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: child,
    );

    if (onTap == null) return box;

    return Pressable(onTap: onTap!, child: box);
  }
}

/// A tap target that shrinks a touch when pressed - the web app's
/// `active:scale-[0.97]` / hover lift, as one reusable wrapper.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.scale = 0.97, this.enabled = true});
  final Widget child;
  final VoidCallback onTap;
  final double scale;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: motionMs(context, 150),
          curve: kTwEase,
          child: widget.child,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiChip
// ---------------------------------------------------------------------------

enum UiTone { neutral, brand, accent, correct, wrong, outline }

class UiChip extends StatelessWidget {
  const UiChip(this.text, {super.key, this.tone = UiTone.neutral, this.small = true, this.leading});
  final String text;
  final UiTone tone;
  final bool small;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color? border) = switch (tone) {
      UiTone.neutral => (AppColors.ink100, AppColors.ink600, null),
      UiTone.brand => (AppColors.brand100, AppColors.brand700, null),
      UiTone.accent => (AppColors.accent300.withValues(alpha: 0.4), AppColors.accent600, null),
      UiTone.correct => (AppColors.correct50, AppColors.correct700, null),
      UiTone.wrong => (AppColors.wrong50, AppColors.wrong700, null),
      UiTone.outline => (Colors.transparent, AppColors.white, AppColors.white.withValues(alpha: 0.4)),
    };

    return Container(
      padding: small ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2) : const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.pillBorder,
        border: border == null ? null : Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Text(text, style: AppText.body(size: small ? 12 : 14, weight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiAlert
// ---------------------------------------------------------------------------

enum UiAlertTone { error, success, info, warning }

class UiAlert extends StatelessWidget {
  const UiAlert(this.message, {super.key, this.tone = UiAlertTone.info, this.title, this.child});
  final String? message;
  final UiAlertTone tone;
  final String? title;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border, String icon) = switch (tone) {
      UiAlertTone.error => (AppColors.wrong50, AppColors.wrong700, AppColors.wrong200, '⚠️'),
      UiAlertTone.success => (AppColors.correct50, AppColors.correct700, AppColors.correct200, '✅'),
      UiAlertTone.info => (AppColors.brand50, AppColors.brand700, AppColors.brand200, 'ℹ️'),
      UiAlertTone.warning => (AppColors.accent300.withValues(alpha: 0.3), AppColors.accent600, AppColors.accent300, '💡'),
    };

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) Text(title!, style: AppText.body(size: 14, weight: FontWeight.w700, color: fg)),
                  if (message != null) Text(message!, style: AppText.body(size: 14, color: fg)),
                  ?child,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiAvatar
// ---------------------------------------------------------------------------

enum UiAvatarSize { sm, md, lg }

class UiAvatar extends StatelessWidget {
  const UiAvatar({super.key, required this.name, this.src, this.gender, this.size = UiAvatarSize.md, this.ring = true});
  final String name;
  final String? src;

  /// 'male' or 'female' picks the artwork. Anything else falls back to the initial.
  final String? gender;
  final UiAvatarSize size;
  final bool ring;

  static const _palette = [
    AppColors.brand500,
    AppColors.quizPhoto,
    AppColors.quizTrueFalse,
    AppColors.quizMatch,
    AppColors.quizBlank,
    AppColors.quizMcq,
  ];

  @override
  Widget build(BuildContext context) {
    final (double d, double fs) = switch (size) {
      UiAvatarSize.sm => (36.0, 14.0),
      UiAvatarSize.md => (48.0, 18.0),
      UiAvatarSize.lg => (64.0, 24.0),
    };

    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
    final sum = name.codeUnits.fold<int>(0, (t, c) => t + c);
    final tone = _palette[sum % _palette.length];

    final character = src == null
        ? (gender == 'male' ? 'assets/images/mascot-boy.png' : gender == 'female' ? 'assets/images/mascot-girl.png' : null)
        : null;

    Widget fallback() => Center(
          child: Text(initial, style: AppText.display(size: fs, weight: FontWeight.w700, color: AppColors.white)),
        );

    Widget inner;
    Color bg;
    if (src != null) {
      bg = AppColors.white;
      inner = CachedNetworkImage(imageUrl: src!, fit: BoxFit.cover, errorWidget: (_, _, _) => fallback());
    } else if (character != null) {
      bg = AppColors.brand100;
      inner = Transform.scale(
        scale: 1.25,
        alignment: Alignment.topCenter,
        child: Image.asset(character, fit: BoxFit.cover, alignment: Alignment.topCenter, errorBuilder: (_, _, _) => fallback()),
      );
    } else {
      bg = tone;
      inner = fallback();
    }

    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        border: ring ? Border.all(color: AppColors.white.withValues(alpha: 0.7), width: 3) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipOval(child: SizedBox.expand(child: inner)),
    );
  }
}

// ---------------------------------------------------------------------------
// UiEmptyState
// ---------------------------------------------------------------------------

class UiEmptyState extends StatelessWidget {
  const UiEmptyState({super.key, required this.emoji, required this.title, this.description, this.child});
  final String emoji;
  final String title;
  final String? description;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: AppText.display(size: 18, weight: FontWeight.w700, color: AppColors.ink800)),
          if (description != null) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: Text(description!, textAlign: TextAlign.center, style: AppText.body(size: 14, color: AppColors.ink500)),
            ),
          ],
          if (child != null) ...[const SizedBox(height: 20), child!],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiField + UiInput
// ---------------------------------------------------------------------------

class UiField extends StatelessWidget {
  const UiField({super.key, required this.label, required this.child, this.error, this.hint, this.required = false});
  final String label;
  final Widget child;
  final String? error;
  final String? hint;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: label),
              if (required) TextSpan(text: ' *', style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600)),
            ]),
            style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink700),
          ),
        ),
        child,
        if (hint != null && error == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(hint!, style: AppText.body(size: 12, color: AppColors.ink500)),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(error!, style: AppText.body(size: 14, weight: FontWeight.w500, color: AppColors.wrong600)),
          ),
      ],
    );
  }
}

InputDecoration uiInputDecoration({String? placeholder, bool invalid = false, Widget? prefix, Widget? suffix}) {
  OutlineInputBorder b(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));

  return InputDecoration(
    hintText: placeholder,
    hintStyle: AppText.body(size: 16, color: AppColors.ink400),
    filled: true,
    fillColor: AppColors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    prefixIcon: prefix,
    suffixIcon: suffix,
    enabledBorder: b(invalid ? AppColors.wrong500 : AppColors.ink200),
    focusedBorder: b(invalid ? AppColors.wrong600 : AppColors.brand500, 1.5),
    disabledBorder: b(AppColors.ink200),
    border: b(AppColors.ink200),
  );
}

class UiInput extends StatelessWidget {
  const UiInput({
    super.key,
    this.controller,
    this.placeholder,
    this.invalid = false,
    this.keyboardType,
    this.obscure = false,
    this.autofillHints,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.suffix,
    this.prefix,
    this.maxLength,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
    this.style,
    this.focusNode,
    this.english,
  });

  /// Keeps the field to English letters: the sign-up form.
  final EnglishFormatter? english;
  final TextEditingController? controller;
  final String? placeholder;
  final bool invalid;
  final TextInputType? keyboardType;
  final bool obscure;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final Widget? suffix;
  final Widget? prefix;
  final int? maxLength;
  final bool autofocus;
  final TextAlign textAlign;
  final TextStyle? style;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      enabled: enabled,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: textInputAction,
      maxLength: maxLength,
      autofocus: autofocus,
      textAlign: textAlign,
      autocorrect: false,
      inputFormatters: english == null ? null : [english!],
      textCapitalization: (english?.capitals ?? false) ? TextCapitalization.characters : TextCapitalization.none,
      style: style ?? AppText.body(size: 16, color: AppColors.ink800),
      decoration: uiInputDecoration(placeholder: placeholder, invalid: invalid, suffix: suffix, prefix: prefix)
          .copyWith(counterText: '', fillColor: enabled ? AppColors.white : AppColors.ink100),
    );
  }
}

// ---------------------------------------------------------------------------
// UiSelect - a native-feeling picker: tap opens a bottom sheet of options.
// ---------------------------------------------------------------------------

class UiOption<T> {
  const UiOption(this.value, this.label);
  final T value;
  final String label;
}

class UiSelect<T> extends StatelessWidget {
  const UiSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.placeholder,
    this.invalid = false,
    this.disabled = false,
    this.icon,
    this.artwork,
    this.title,
  });

  final List<UiOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? placeholder;
  final bool invalid;
  final bool disabled;

  /// An emoji shown on the left, as in the "Class 5" / "Science" pickers.
  final String? icon;

  /// Artwork in `assets/icons/` drawn in place of [icon], which stays as its fallback.
  final String? artwork;

  /// Heading of the picker sheet.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final selected = options.where((o) => o.value == value).firstOrNull;

    return Pressable(
      enabled: !disabled,
      scale: 0.99,
      onTap: () async {
        final picked = await showUiSheet<T>(
          context,
          title: title ?? placeholder,
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final o in options)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(ctx).pop(o.value),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: o.value == value ? AppColors.brand50 : null,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            o.label,
                            style: AppText.body(
                              size: 16,
                              weight: o.value == value ? FontWeight.w700 : FontWeight.w600,
                              color: o.value == value ? AppColors.brand700 : AppColors.ink800,
                            ),
                          ),
                        ),
                        if (o.value == value) const Icon(Icons.check_rounded, color: AppColors.brand600, size: 20),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
        if (picked != null) onChanged(picked);
      },
      child: Container(
        height: 50,
        padding: EdgeInsets.only(left: icon != null || artwork != null ? 12 : 16, right: 14),
        decoration: BoxDecoration(
          color: disabled ? AppColors.ink100 : AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: invalid ? AppColors.wrong500 : AppColors.ink200),
        ),
        child: Row(
          children: [
            if (artwork != null) ...[
              UiIcon(artwork!, size: 28, fallback: Emoji(icon ?? '', size: 20)),
              const SizedBox(width: 8),
            ] else if (icon != null) ...[
              Text(icon!, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                selected?.label ?? placeholder ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(
                  size: 16,
                  weight: FontWeight.w600,
                  color: disabled ? AppColors.ink400 : (selected == null ? AppColors.ink400 : AppColors.ink800),
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.ink400, size: 20),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiModal - a sheet from the bottom on a phone, as the web app's UiModal.
// ---------------------------------------------------------------------------

/// The web's `<UiModal>` on a phone: a panel at the bottom with rounded top
/// corners. It does not slide up - the backdrop fades (200ms) and
/// the panel pops in (280ms, scale .94 -> 1, up 6px, fading in) on the web's
/// bounce curve. Opened on the root navigator, above the floating bottom nav.
Future<T?> showUiModal<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
  double maxHeightFactor = 0.88,
}) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: dismissible,
    barrierLabel: 'Close',
    barrierColor: AppColors.ink900.withValues(alpha: 0.5),
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 200),
    transitionBuilder: (ctx, animation, _, child) =>
        FadeTransition(opacity: CurvedAnimation(parent: animation, curve: kTwEase), child: child),
    pageBuilder: (ctx, _, _) {
      final mq = MediaQuery.of(ctx);
      return SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 448, maxHeight: (mq.size.height - mq.padding.top) * maxHeightFactor),
            child: _PopInPanel(
              child: Material(
                color: AppColors.white,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                clipBehavior: Clip.antiAlias,
                child: Builder(builder: builder),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _PopInPanel extends StatefulWidget {
  const _PopInPanel({required this.child});
  final Widget child;

  @override
  State<_PopInPanel> createState() => _PopInPanelState();
}

class _PopInPanelState extends State<_PopInPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        // CSS runs every property of the keyframe through the same curve.
        final k = kPopEase.transform(_c.value);
        return Opacity(
          opacity: k.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - k)),
            child: Transform.scale(scale: 0.94 + 0.06 * k, alignment: Alignment.bottomCenter, child: child),
          ),
        );
      },
    );
  }
}

Future<T?> showUiSheet<T>(
  BuildContext context, {
  String? title,
  bool dismissible = true,
  required WidgetBuilder builder,
}) {
  return showUiModal<T>(
    context,
    dismissible: dismissible,
    builder: (ctx) => PopScope(
      canPop: dismissible,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.paddingOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null || dismissible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: title == null
                            ? const SizedBox()
                            : Text(title, style: AppText.display(size: 20, weight: FontWeight.w700)),
                      ),
                      if (dismissible)
                        Semantics(
                          label: 'Close',
                          button: true,
                          child: InkResponse(
                            onTap: () => Navigator.of(ctx).maybePop(),
                            radius: 20,
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.close_rounded, size: 18, color: AppColors.ink400),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              builder(ctx),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// UiProgressBar
// ---------------------------------------------------------------------------

enum UiBarTone { brand, accent, correct, white }

class UiProgressBar extends StatelessWidget {
  const UiProgressBar({super.key, required this.value, this.max = 100, this.tone = UiBarTone.brand, this.small = false, this.track});
  final num value;
  final num max;
  final UiBarTone tone;
  final bool small;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final pct = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0).toDouble();
    final fill = switch (tone) {
      UiBarTone.brand => AppColors.brand600,
      UiBarTone.accent => AppColors.accent400,
      UiBarTone.correct => AppColors.correct500,
      UiBarTone.white => AppColors.white,
    };

    return Semantics(
      value: '${(pct * 100).round()}%',
      child: Container(
        height: small ? 6 : 10,
        decoration: BoxDecoration(
          color: track ?? AppColors.ink200.withValues(alpha: 0.7),
          borderRadius: AppRadii.pillBorder,
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.centerLeft,
        // Drawn at its value on first paint, as on the web; only a change
        // animates (500ms, Tailwind `ease-out`).
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: pct, end: pct),
          duration: motionMs(context, 500),
          curve: const Cubic(0, 0, 0.2, 1),
          builder: (_, v, _) => FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(color: fill, borderRadius: AppRadii.pillBorder)),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiSkeleton / UiSpinner
// ---------------------------------------------------------------------------

class UiSkeleton extends StatefulWidget {
  const UiSkeleton({super.key, this.height = 16, this.width, this.radius = 8});
  final double height;
  final double? width;

  /// 8 = `rounded-lg`, 20 = `rounded-card`, 999 = `rounded-pill`.
  final double radius;

  @override
  State<UiSkeleton> createState() => _UiSkeletonState();
}

class _UiSkeletonState extends State<UiSkeleton> with SingleTickerProviderStateMixin {
  // `animate-pulse`: 1 -> .5 -> 1 over 2s, cubic-bezier(.4, 0, .6, 1).
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.5).animate(CurvedAnimation(parent: _c, curve: const Cubic(0.4, 0, 0.6, 1))),
        child: Container(
          height: widget.height,
          width: widget.width ?? double.infinity,
          decoration: BoxDecoration(
            color: AppColors.ink200.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}

/// The web's spinner: a faint full ring with a quarter arc on top, turning
/// once a second (`animate-spin`, linear). Still when motion is reduced.
class UiSpinner extends StatefulWidget {
  const UiSpinner({super.key, this.size = 24, this.color = AppColors.brand600});
  final double size;
  final Color color;

  @override
  State<UiSpinner> createState() => _UiSpinnerState();
}

class _UiSpinnerState extends State<UiSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: RotationTransition(
          turns: _c,
          child: CustomPaint(painter: _SpinnerPainter(widget.color)),
        ),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 24, r = 10, stroke 3.
    final unit = size.width / 24;
    final stroke = 3 * unit;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: 10 * unit);
    final track = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);
    // From 12 o'clock to 3 o'clock, as `M12 2a10 10 0 0 1 10 10`.
    canvas.drawArc(rect, -math.pi / 2, math.pi / 2, false, arc);
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.color != color;
}

// ---------------------------------------------------------------------------
// UiIcon - artwork from assets/icons, with an emoji fallback
// ---------------------------------------------------------------------------

class UiIcon extends StatelessWidget {
  const UiIcon(this.name, {super.key, this.size = 44, this.fallback});

  /// File basename in `assets/icons/`, without the extension.
  final String name;
  final double size;

  /// Shown when the PNG does not exist (an emoji, usually).
  final Widget? fallback;

  /// The icons that ship. Anything else goes straight to the fallback without a
  /// failed asset lookup on every build.
  static const available = {
    'accuracy', 'any-mix', 'certificate', 'daily-quiz', 'fill-blank-quiz', 'filter',
    'group-quiz', 'group-read_and_answer', 'group-watch_and_answer', 'invite', 'journey',
    'level', 'match-quiz', 'mcq-quiz', 'new-questions', 'notification', 'period-all-time',
    'period-month', 'period-today', 'period-week', 'photo-quiz', 'plan', 'points', 'profile',
    'progress', 'random-quiz', 'rank', 'replay', 'rewards', 'scope-class', 'scope-district',
    'scope-everyone', 'scope-school', 'scope-state', 'scope-sub-district', 'smart-revision',
    'start-quiz', 'subject-english', 'subject-evs', 'subject-gk', 'subject-malayalam',
    'subject-maths', 'subject-wise', 'timed-quiz', 'true-false-quiz', 'tutorial', 'updates',
  };

  @override
  Widget build(BuildContext context) {
    if (!available.contains(name)) {
      return SizedBox(width: size, height: size, child: Center(child: fallback ?? const SizedBox()));
    }
    return ExcludeSemantics(
      child: Image.asset(
        'assets/icons/$name.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size, child: Center(child: fallback)),
      ),
    );
  }
}

/// An emoji rendered at a given size - the fallback `UiIcon` usually takes.
class Emoji extends StatelessWidget {
  const Emoji(this.char, {super.key, this.size = 24});
  final String char;
  final double size;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: Text(char, style: TextStyle(fontSize: size, height: 1)));
}

// ---------------------------------------------------------------------------
// UiLockBadge
// ---------------------------------------------------------------------------

class UiLockBadge extends StatelessWidget {
  const UiLockBadge({super.key, this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) {
    final d = small ? 24.0 : 30.0;
    return ExcludeSemantics(
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          color: AppColors.accent400,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.white, width: 2),
          boxShadow: AppShadows.sm,
        ),
        child: Icon(Icons.lock_rounded, size: small ? 14 : 16, color: AppColors.ink900),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiLogo - never re-drawn; always the real artwork.
// ---------------------------------------------------------------------------

enum UiLogoSize { sm, md, lg }

class UiLogo extends StatelessWidget {
  const UiLogo({super.key, this.onDark = false, this.withTagline = false, this.size = UiLogoSize.md});

  /// Uses the white-detailed artwork, for brand-coloured backgrounds.
  final bool onDark;

  /// Includes the "LEARNING" descriptor under the wordmark.
  final bool withTagline;
  final UiLogoSize size;

  @override
  Widget build(BuildContext context) {
    final h = withTagline
        ? switch (size) { UiLogoSize.sm => 36.0, UiLogoSize.md => 44.0, UiLogoSize.lg => 56.0 }
        : switch (size) { UiLogoSize.sm => 24.0, UiLogoSize.md => 32.0, UiLogoSize.lg => 40.0 };
    final crop = withTagline ? 'logo' : 'logo-mark';

    return Image.asset(
      'assets/images/$crop${onDark ? '-dark' : ''}.png',
      height: h,
      fit: BoxFit.contain,
      semanticLabel: 'Hywill Learning',
    );
  }
}

// ---------------------------------------------------------------------------
// UiStatTile
// ---------------------------------------------------------------------------

class UiStatTile extends StatelessWidget {
  const UiStatTile({super.key, this.icon, this.emoji, required this.value, required this.label, this.muted = false, this.onTap});
  final String? icon;
  final String? emoji;
  final String value;
  final String label;
  final bool muted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null || emoji != null)
          SizedBox(
            height: 28,
            child: Center(
              child: icon != null
                  ? UiIcon(icon!, size: 28, fallback: Emoji(emoji ?? '', size: 20))
                  : Emoji(emoji!, size: 20),
            ),
          ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.display(size: 18, color: muted ? AppColors.ink600 : AppColors.ink900, height: 1.2),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: AppText.body(size: 10.4, weight: FontWeight.w500, color: AppColors.ink500, height: 1.2),
        ),
      ],
    );

    if (onTap == null) return col;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: Padding(padding: const EdgeInsets.all(2), child: col));
  }
}

/// Snackbar helper for transient messages ("Link copied!").
void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
