// The help desk's shared pieces: picking screenshots, showing them, and the
// status chip. Backend design: docs/help-desk.md.

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../theme/tokens.dart';
import '../profile/profile_link_tile.dart';
import '../ui/ui.dart';

/// Mirrors `config('quiz.support')`. The server checks every one of these
/// again; they are here so a child hears "too many" before uploading.
abstract final class SupportLimits {
  static const maxAttachments = 4;
  static const maxAttachmentBytes = 5120 * 1024;
  static const messageMaxLength = 2000;
}

/// A screenshot chosen on the phone and not sent yet.
class PickedShot {
  PickedShot(this.bytes, this.name);

  final Uint8List bytes;
  final String name;

  UploadFile toUpload() => UploadFile(field: 'attachments[]', bytes: bytes, filename: name);
}

/// Opens the photo library (or camera) and returns what fits under the limits.
/// Shows a toast for anything left out, and never throws.
Future<List<PickedShot>> pickScreenshots(BuildContext context, {required int room, bool camera = false}) async {
  if (room <= 0) {
    toast(context, 'You can add up to ${SupportLimits.maxAttachments} pictures.');
    return const [];
  }

  final picker = ImagePicker();
  final List<XFile> files;

  try {
    // Resized on the phone: a full-size photo is several MB, and the help desk
    // only needs to read the screen.
    if (camera) {
      final one = await picker.pickImage(source: ImageSource.camera, maxWidth: 2000, imageQuality: 85);
      files = one == null ? const [] : [one];
    } else {
      files = await picker.pickMultiImage(maxWidth: 2000, imageQuality: 85, limit: room > 1 ? room : null);
    }
  } catch (_) {
    if (context.mounted) toast(context, 'We could not open your pictures.');
    return const [];
  }

  final out = <PickedShot>[];
  var tooBig = false;

  for (final f in files.take(room)) {
    final bytes = await f.readAsBytes();
    if (bytes.length > SupportLimits.maxAttachmentBytes) {
      tooBig = true;
      continue;
    }
    out.add(PickedShot(bytes, _safeName(f.name)));
  }

  if (context.mounted) {
    if (tooBig) {
      toast(context, 'A picture was too big to send.');
    } else if (files.length > room) {
      toast(context, 'You can add up to ${SupportLimits.maxAttachments} pictures.');
    }
  }

  return out;
}

String _safeName(String name) {
  final lower = name.toLowerCase();
  const ok = ['.jpg', '.jpeg', '.png', '.webp'];
  return ok.any(lower.endsWith) ? name : '$name.jpg';
}

/// The "add a picture" button: library, or camera on a phone.
class AddPictureButton extends StatelessWidget {
  const AddPictureButton({super.key, required this.room, required this.onPicked, this.compact = false});

  final int room;
  final ValueChanged<List<PickedShot>> onPicked;

  /// An icon-only round button, for the chat composer.
  final bool compact;

  Future<void> _choose(BuildContext context) async {
    final useCamera = await showUiSheet<bool>(
      context,
      title: 'Add a picture',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetOption(emoji: '🖼️', label: 'Choose a photo', onTap: () => Navigator.of(ctx).pop(false)),
          const SizedBox(height: 8),
          _SheetOption(emoji: '📷', label: 'Take a photo', onTap: () => Navigator.of(ctx).pop(true)),
        ],
      ),
    );
    if (useCamera == null || !context.mounted) return;

    final shots = await pickScreenshots(context, room: room, camera: useCamera);
    if (shots.isNotEmpty) onPicked(shots);
  }

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Semantics(
        button: true,
        label: 'Add a picture',
        child: Pressable(
          onTap: () => _choose(context),
          enabled: room > 0,
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: AppColors.brand100, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: const Emoji('📎', size: 20),
          ),
        ),
      );
    }

    return UiButton(
      label: 'Add a picture',
      variant: UiButtonVariant.secondary,
      size: UiButtonSize.sm,
      disabled: room <= 0,
      onPressed: () => _choose(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Emoji('📎', size: 16),
          const SizedBox(width: 6),
          Text('Add a picture', style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700)),
        ],
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({required this.emoji, required this.label, required this.onTap});

  final String emoji;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      onTap: onTap,
      child: Row(
        children: [
          Emoji(emoji, size: 24),
          const SizedBox(width: 12),
          Text(label, style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink900)),
        ],
      ),
    );
  }
}

/// Thumbnails of pictures chosen but not sent, each with a remove button.
class PendingShots extends StatelessWidget {
  const PendingShots({super.key, required this.shots, required this.onRemove});

  final List<PickedShot> shots;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    if (shots.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < shots.length; i++)
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(shots[i].bytes, width: 64, height: 64, fit: BoxFit.cover),
              ),
              Positioned(
                // The dot stays small; the place a finger can land is 44px.
                top: -17,
                right: -17,
                child: Semantics(
                  button: true,
                  label: 'Remove picture',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onRemove(i),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(color: AppColors.ink800, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: const Icon(Icons.close_rounded, size: 14, color: AppColors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// A sent screenshot. The link is signed and expires, so it is loaded fresh
/// each time the thread opens and never cached to disk.
class SupportAttachmentThumb extends StatelessWidget {
  const SupportAttachmentThumb({super.key, required this.attachment, this.size = 120});

  final SupportAttachment attachment;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open picture',
      child: GestureDetector(
        onTap: () => showSupportImage(context, attachment.url),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            attachment.url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: size,
              height: size,
              color: AppColors.ink100,
              alignment: Alignment.center,
              child: const Emoji('🖼️', size: 28),
            ),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : UiSkeleton(width: size, height: size, radius: 12),
          ),
        ),
      ),
    );
  }
}

/// Full-screen picture, pinch to zoom.
void showSupportImage(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierColor: AppColors.ink900.withValues(alpha: 0.92),
    builder: (ctx) => GestureDetector(
      onTap: () => Navigator.of(ctx).pop(),
      child: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.network(url, fit: BoxFit.contain)),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, color: AppColors.white, size: 28),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Where a conversation stands. Brand tones only: green and red are kept for
/// answer feedback.
class SupportStatusChip extends StatelessWidget {
  const SupportStatusChip(this.ticket, {super.key});

  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    final tone = switch (ticket.status) {
      'resolved' || 'closed' => UiTone.neutral,
      'in_progress' => UiTone.brand,
      _ => UiTone.accent,
    };
    final label = ticket.statusLabel.isNotEmpty ? ticket.statusLabel : _fallback(ticket.status);
    return UiChip(label, tone: tone);
  }

  static String _fallback(String status) => switch (status) {
        'in_progress' => 'Replied',
        'resolved' => 'Solved',
        'closed' => 'Closed',
        _ => 'Sent',
      };
}

/// "4 Dec" for older, "10:42 am" for today.
String supportWhen(String? iso) {
  final date = DateTime.tryParse(iso ?? '')?.toLocal();
  if (date == null) return '';
  final now = DateTime.now();
  final today = date.year == now.year && date.month == now.month && date.day == now.day;
  return today ? DateFormat('h:mm a').format(date).toLowerCase() : DateFormat('d MMM').format(date);
}

/// The profile's way into the help desk, with a badge when a reply is unread.
/// Reads `support/unread-count` itself so the profile screen need not know.
class HelpDeskTile extends StatefulWidget {
  const HelpDeskTile({super.key});

  @override
  State<HelpDeskTile> createState() => _HelpDeskTileState();
}

class _HelpDeskTileState extends State<HelpDeskTile> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _count();
  }

  Future<void> _count() async {
    try {
      final data = await context.read<ApiClient>().get('support/unread-count');
      final n = asInt(asMap(data)?['unread_count']);
      if (mounted) setState(() => _unread = n);
    } catch (_) {
      // The badge is a nicety; the tile works without it.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ProfileLinkTile.action(
          emoji: '💬',
          title: 'Help desk',
          description: 'Report a mistake, ask a doubt, or tell us a problem',
          badge: _unread > 0 ? (_unread == 1 ? 'New reply' : '$_unread new') : null,
          onTap: () async {
            await openPathAwait(context, '/app/help');
            if (mounted) _count();
          },
        );
  }
}
