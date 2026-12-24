import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart' hide Banner;
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'banner_celebration.dart';
import 'common.dart';

/// The banner slot on the home screen (`DashboardBanners.vue`).
///
/// One banner is a plain card. Several share the slot as a swipeable strip
/// with dots - and no timer: a card that moves on its own is a card a child
/// taps just as it changes.
class DashboardBanners extends StatefulWidget {
  const DashboardBanners({super.key, required this.banners});
  final List<Banner> banners;

  @override
  State<DashboardBanners> createState() => _DashboardBannersState();
}

class _DashboardBannersState extends State<DashboardBanners> {
  final _controller = PageController();
  int _current = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int index) {
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(index, duration: Motion.pop, curve: Motion.out);
    }
  }

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    if (banners.isEmpty) return const SizedBox.shrink();

    if (banners.length == 1) {
      return Semantics(container: true, label: 'Announcements', child: DashboardBannerCard(banner: banners.first));
    }

    final pad = pageSidePad(context);

    return Semantics(
      container: true,
      label: 'Announcements',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-bleed, so the next card peeks in from the screen edge rather
          // than from the column's. The hidden copies give the strip the height
          // of its tallest card.
          FullBleed(
            child: Stack(
              children: [
                for (final b in banners)
                  Visibility(
                    visible: false,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad),
                      child: DashboardBannerCard(banner: b),
                    ),
                  ),
                Positioned.fill(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: banners.length,
                    onPageChanged: (i) => setState(() => _current = i),
                    itemBuilder: (context, i) => Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad),
                      child: Align(alignment: Alignment.topCenter, child: DashboardBannerCard(banner: banners[i])),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < banners.length; i++)
                Semantics(
                  button: true,
                  selected: i == _current,
                  label: 'Show banner ${i + 1}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _go(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      child: AnimatedContainer(
                        duration: Motion.of(context, Motion.base),
                        height: 8,
                        width: i == _current ? 24 : 8,
                        decoration: BoxDecoration(
                          color: i == _current ? AppColors.brand600 : AppColors.ink300,
                          borderRadius: AppRadii.pillBorder,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One promotional card, in one of the two layouts the admin panel chooses
/// between (`DashboardBannerCard.vue`).
///
/// `card` draws the house purple card from the words an administrator typed;
/// `image` hands the whole card to one uploaded picture. Nothing about either is
/// styled by the payload.
class DashboardBannerCard extends StatelessWidget {
  const DashboardBannerCard({super.key, required this.banner});
  final Banner banner;

  bool get _isFullImage => banner.layout == 'image' && (banner.imageUrl ?? '').isNotEmpty;
  bool get _hasLink => (banner.linkUrl ?? '').isNotEmpty;
  bool get _isTappable => _hasLink || (banner.tapAnimation ?? '').isNotEmpty;

  /// An in-app path routes; anything else opens outside the app.
  void _open(BuildContext context) {
    playBannerCelebration(context, banner.tapAnimation);

    final url = banner.linkUrl;
    if (url == null || url.isEmpty) return;
    if (url.startsWith('/')) {
      openPath(context, url);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final card = _isFullImage ? _fullImage() : _houseCard();
    if (!_isTappable) return card;

    return Semantics(
      link: _hasLink,
      button: !_hasLink,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context),
        child: card,
      ),
    );
  }

  Widget _fullImage() {
    return Container(
      decoration: BoxDecoration(borderRadius: AppRadii.cardBorder, boxShadow: AppShadows.lift),
      child: ClipRRect(
        borderRadius: AppRadii.cardBorder,
        child: Semantics(
          image: true,
          label: banner.title,
          child: CachedNetworkImage(
            imageUrl: banner.imageUrl!,
            width: double.infinity,
            fit: BoxFit.fitWidth,
          ),
        ),
      ),
    );
  }

  Widget _houseCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.brand600,
        borderRadius: AppRadii.cardBorder,
        boxShadow: AppShadows.lift,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(top: -40, right: -24, child: _bloom(144, 0.1)),
          Positioned(bottom: -48, left: 40, child: _bloom(112, 0.05)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((banner.tag ?? '').isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(color: AppColors.accent300, borderRadius: AppRadii.pillBorder),
                          child: Text(
                            banner.tag!.toUpperCase(),
                            style: AppText.body(size: 11.2, weight: FontWeight.w800, color: AppColors.ink900, height: 1.4)
                                .copyWith(letterSpacing: 0.3),
                          ),
                        ),
                      Text(
                        banner.title,
                        style: AppText.display(size: AppText.lg, color: AppColors.white, height: 1.25),
                      ),
                      if ((banner.subtitle ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            banner.subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(size: AppText.xs, color: AppColors.white.withValues(alpha: 0.85)),
                          ),
                        ),
                      // A button only when there is somewhere to go.
                      if ((banner.ctaLabel ?? '').isNotEmpty && _hasLink)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          decoration: BoxDecoration(color: AppColors.pink500, borderRadius: AppRadii.pillBorder),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  banner.ctaLabel!,
                                  style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.white),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const StrokeIcon(StrokeIcon.chevron, size: 16, color: AppColors.white),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if ((banner.imageUrl ?? '').isNotEmpty) ...[
                  const SizedBox(width: 16),
                  ExcludeSemantics(
                    child: CachedNetworkImage(
                      imageUrl: banner.imageUrl!,
                      width: 80,
                      height: 80,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => const SizedBox(width: 80, height: 80),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bloom(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: AppColors.white.withValues(alpha: alpha), shape: BoxShape.circle),
      );
}
