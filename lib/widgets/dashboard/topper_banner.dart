// "Congratulations, Anu! You're today's topper at GUPS Kottooli." - or, for
// second place down to tenth, "You're 4th in Kozhikode district this week."
// `DashboardTopperBanner.vue`.
//
// Shown under the greeting only while the child is in the top ten of a live
// board. The best title (widest board, longest period) is the one named; the
// rest are a tap away on the certificate, so the home screen carries one
// sentence, not a list.
//
// Yellow because yellow is achievement in this app - as a fill, never as text.

import 'package:material_ui/material_ui.dart';

import '../../models/topper.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

class TopperBanner extends StatelessWidget {
  const TopperBanner({super.key, required this.name, required this.titles, required this.onOpen});

  final String name;

  /// Never empty: the home screen leaves the banner out when there is nothing.
  final List<TopperTitle> titles;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final best = titles.first;
    final more = titles.length - 1;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accent300.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.accent400),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.accent400,
                  shape: BoxShape.circle,
                  boxShadow: AppShadows.card,
                ),
                child: const ExcludeSemantics(child: Emoji('🏆', size: 24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Congratulations, $name!\n',
                        style: AppText.display(size: AppText.base, color: AppColors.brand700),
                      ),
                      TextSpan(text: "You're ${best.inSentence}."),
                      if (more > 0)
                        TextSpan(
                          text: ' And $more more ${more == 1 ? 'certificate' : 'certificates'}.',
                          style: const TextStyle(color: AppColors.ink500),
                        ),
                    ],
                  ),
                  style: AppText.body(size: AppText.sm, color: AppColors.ink800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          UiButton(label: 'Get your certificate', size: UiButtonSize.sm, onPressed: onOpen),
        ],
      ),
    );
  }
}
