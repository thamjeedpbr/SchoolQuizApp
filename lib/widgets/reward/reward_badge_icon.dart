import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// A badge's picture - the port of RewardBadgeIcon.vue: the one uploaded in the
/// admin panel, else [emoji], which also stands in when the upload will not load.
///
/// Only the picture itself: the caller owns the box, the greying-out and the
/// animation, and writes the badge's name beside it.
class RewardBadgeIcon extends StatelessWidget {
  const RewardBadgeIcon({super.key, required this.url, required this.size, required this.emoji});
  final String? url;
  final double size;
  final Widget emoji;

  @override
  Widget build(BuildContext context) {
    final src = url ?? '';
    if (src.isEmpty) return emoji;

    return ExcludeSemantics(
      child: CachedNetworkImage(
        imageUrl: src,
        // Sized here rather than on the whole: that would squeeze the emoji into
        // the picture's box when the picture will not load.
        imageBuilder: (_, image) => Image(image: image, width: size, height: size, fit: BoxFit.contain),
        placeholder: (_, _) => SizedBox.square(dimension: size),
        errorWidget: (_, _, _) => emoji,
        // It arrives with the screen's own animation, not a fade on top.
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
      ),
    );
  }
}
