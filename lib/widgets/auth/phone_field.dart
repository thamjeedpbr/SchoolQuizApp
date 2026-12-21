// The WhatsApp number pieces shared by sign-up and "Complete your profile":
// the Indian-mobile rule, the paste clean-up and the fixed "+91" in front.

import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/ui.dart';

/// Indian mobiles are ten digits and always start 6, 7, 8 or 9.
final indianMobile = RegExp(r'^[6-9]\d{9}$');

/// Strips +91, 0091 or a leading 0 - the same normalisation the server does.
String bareMobile(String value) {
  final digits = value.replaceAll(RegExp(r'\D+'), '');
  for (final prefix in ['0091', '91', '0']) {
    if (digits.length == prefix.length + 10 && digits.startsWith(prefix)) return digits.substring(prefix.length);
  }
  return digits;
}

/// Cleans the field in place, so paste and autofill ("+91 98470 12345") end up
/// as ten digits. The field has no length limit on purpose: cutting a paste to
/// ten characters first would leave "+91 98470 " before the prefix was stripped.
void cleanMobileField(TextEditingController controller) {
  final value = controller.text;
  final cleaned = bareMobile(value);
  final trimmed = cleaned.length > 10 ? cleaned.substring(0, 10) : cleaned;
  if (trimmed != value) {
    controller.value = TextEditingValue(
      text: trimmed,
      selection: TextSelection.collapsed(offset: trimmed.length),
    );
  }
}

/// The client-side message for a number being typed ([submitted]: also the
/// "required" and "too short" ones).
String? mobileError(String phone, {required bool submitted}) {
  if (phone.isNotEmpty && RegExp(r'^[0-5]').hasMatch(phone)) return 'Indian mobile numbers start with 6, 7, 8 or 9.';
  if (phone.length == 10 && !indianMobile.hasMatch(phone)) {
    return 'Enter a 10-digit Indian mobile number, starting 6, 7, 8 or 9.';
  }
  if (!submitted) return null;
  if (phone.isEmpty) return 'Please enter your WhatsApp number.';
  if (!indianMobile.hasMatch(phone)) return 'Enter all 10 digits of the WhatsApp number.';
  return null;
}

/// The fixed "+91" in front of the WhatsApp number: only Indian numbers are taken.
class CountryCodePrefix extends StatelessWidget {
  const CountryCodePrefix({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        margin: const EdgeInsets.only(left: 4, right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: AppColors.ink200)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Emoji('🇮🇳', size: 16),
            const SizedBox(width: 6),
            Text(
              '+91',
              style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink700),
            ),
          ],
        ),
      ),
    );
  }
}

/// A green tick at the end of a number that looks right.
Widget? mobileTick(String phone, {String? serverError}) => indianMobile.hasMatch(phone) && serverError == null
    ? const Icon(Icons.check_rounded, color: AppColors.correct600, size: 20)
    : null;
