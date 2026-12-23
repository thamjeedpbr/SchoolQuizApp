// The certificate for a place on a board - `useCertificate.ts` and
// `DashboardTopperCertificate.vue`. The home screen offers the best top-ten
// one; the leaderboard offers the child's own place at any rank.
//
// Drawn by one painter, used twice: on screen as the preview, and onto a
// 1080x1350 picture that is shared. What the child sees is exactly what they
// send, with no screenshot of a widget and nothing that could lay out
// differently between the two.
//
// Colours are the house tokens; nothing about how it looks comes from the API -
// only the name, the board and the date. 4:5 is the shape WhatsApp shows whole
// in a chat and as a Status, without cropping the name.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../config.dart';
import '../../models/topper.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

/// A special day finished - what the certificate is for when it is not a place.
class DayCompletion {
  const DayCompletion({required this.name, required this.correct, required this.total, this.completedAt});

  final String name;
  final int correct;
  final int total;

  /// The day the last question was answered; the certificate carries this date.
  final DateTime? completedAt;
}

class CertificateData {
  const CertificateData({
    required this.name,
    required this.title,
    this.completion,
    this.school,
    this.gender,
    this.exam,
    required this.issuedOn,
  });

  final String name;

  /// The place on a board - or null, for finishing a special day.
  final TopperTitle? title;
  final DayCompletion? completion;

  /// The certificate's main line.
  String get heading => title?.text ?? 'Completed ${completion?.name ?? 'the special day quiz'}';

  String get standing =>
      title?.standing ?? 'Answered all ${completion?.total ?? 0} questions, ${completion?.correct ?? 0} right';

  /// The child's own school, when the title itself is not the school board.
  final String? school;
  final String? gender;

  /// "LSS", "USS" - for the invitation line.
  final String? exam;
  final DateTime issuedOn;

  /// "hywill-certificate-anu.png"
  String get fileName {
    final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
    return 'hywill-certificate-${slug.isEmpty ? 'topper' : slug}.png';
  }

  /// "hywill-certificate-anu.pdf"
  String get pdfFileName => fileName.replaceFirst(RegExp(r'\.png$'), '.pdf');

  /// What goes with the picture when it is shared.
  String get caption {
    final examText = exam != null ? 'the $exam exam' : 'the LSS and USS exams';
    final title = this.title;
    if (title == null) {
      return 'I finished ${completion?.name ?? 'a special day quiz'} on Hywill! 🏆 '
          'Practise for $examText with me: ${AppConfig.siteUrl}';
    }
    // The overall board already reads "on Hywill"; every other one needs it added.
    final where = title.scope == 'overall' ? '' : ' on Hywill';
    return "I'm ${title.inSentence}$where! 🏆 Practise for $examText with me: ${AppConfig.siteUrl}";
  }
}

/// The logo and mascot, decoded once for the painter. A missing picture
/// leaves a gap, never a broken certificate.
class CertificateImages {
  const CertificateImages({this.logo, this.mascot});
  final ui.Image? logo;
  final ui.Image? mascot;

  static Future<CertificateImages> load(String? gender) async {
    Future<ui.Image?> image(String asset) async {
      try {
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        return (await codec.getNextFrame()).image;
      } catch (_) {
        return null;
      }
    }

    final images = await Future.wait([
      image('assets/images/logo.png'),
      image(gender == 'female' ? 'assets/images/mascot-girl.png' : 'assets/images/mascot-boy.png'),
    ]);
    return CertificateImages(logo: images[0], mascot: images[1]);
  }
}

class CertificatePainter extends CustomPainter {
  CertificatePainter(this.data, this.images);

  final CertificateData data;
  final CertificateImages images;

  static const width = 1080.0;
  static const height = 1350.0;

  /// The certificate as a PNG, from the same painter as the preview.
  static Future<Uint8List> png(CertificateData data, CertificateImages images) async {
    final recorder = ui.PictureRecorder();
    CertificatePainter(data, images).paint(Canvas(recorder), const Size(width, height));
    final image = await recorder.endRecording().toImage(width.toInt(), height.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// The same picture as a one-page PDF, the page the shape of the picture.
  static Future<Uint8List> pdf(Uint8List png) async {
    final doc = pw.Document();
    const format = PdfPageFormat(540, 675, marginAll: 0);
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.fill),
      ),
    );
    return doc.save();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn at 1080x1350 and scaled to whatever the preview is given.
    canvas.save();
    canvas.scale(size.width / width, size.height / height);

    const w = width;
    // The field: flat brand purple, as every branded surface in the app.
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, height), Paint()..color = AppColors.brand600);
    _confetti(canvas);

    // The paper.
    final card = RRect.fromRectAndRadius(const Rect.fromLTWH(64, 160, w - 128, 990), const Radius.circular(56));
    canvas.drawRRect(card, Paint()..color = AppColors.white);

    // Stitched edge - a sewn-on badge rather than a frame from a template.
    _dotted(canvas, card.deflate(22), AppColors.brand200, 5, 17);

    // The mascot stands on the card's bottom edge; the logo signs the corner.
    canvas.save();
    canvas.clipRRect(card);
    final mascot = images.mascot;
    if (mascot != null) {
      const mh = 300.0;
      final mw = mascot.width / mascot.height * mh;
      _image(canvas, mascot, Rect.fromLTWH(card.right - mw - 30, card.bottom - mh, mw, mh));
    }
    canvas.restore();
    final logo = images.logo;
    if (logo != null) {
      const lh = 92.0;
      final lw = logo.width / logo.height * lh;
      _image(canvas, logo, Rect.fromLTWH(card.left + 70, card.bottom - lh - 64, lw, lh));
    }

    _rosette(canvas, w / 2, card.top + 60, data.title?.rank);

    // The words.
    _text(canvas, 'Well done,', _body(34, FontWeight.w600, AppColors.ink500), w / 2, 500);

    final nameSize = _fit(data.name, 800, 104, 56);
    final nameBaseline = 500 + 18 + nameSize * 0.9;
    final nameWidth = math.min(
      _text(canvas, data.name, _display(nameSize, AppColors.brand700), w / 2, nameBaseline),
      820.0,
    );

    // A yellow brush-stroke under the name - the one bit of gold on the paper
    // besides the medal, and it underlines the thing that matters.
    canvas.drawPath(
      Path()
        ..moveTo(w / 2 - nameWidth / 2 + 10, nameBaseline + 26)
        ..quadraticBezierTo(w / 2, nameBaseline + 6, w / 2 + nameWidth / 2 - 10, nameBaseline + 22),
      Paint()
        ..color = AppColors.accent400
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );

    var y = nameBaseline + 120;
    for (final line in _wrap(data.heading, _display(54, AppColors.brand600, FontWeight.w700), 820).take(2)) {
      _text(canvas, line, _display(54, AppColors.brand600, FontWeight.w700), w / 2, y);
      y += 62;
    }

    _text(canvas, data.standing, _body(30, FontWeight.w600, AppColors.ink500), w / 2, y + 6, maxWidth: 820);
    y += 50;

    // The school, when the title has not already named it.
    final school = data.school;
    if (school != null && school.isNotEmpty && data.title?.scope != 'school') {
      _text(canvas, school, _body(30, FontWeight.w600, AppColors.ink500), w / 2, y + 6, maxWidth: 820);
      y += 46;
    }

    // The date, in a lavender pill.
    final date = topperDate(data.issuedOn);
    final dateStyle = _body(28, FontWeight.w700, AppColors.brand800);
    final dw = _measure(date, dateStyle) + 64;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w / 2 - dw / 2, y + 12, dw, 56), const Radius.circular(28)),
      Paint()..color = AppColors.brand50,
    );
    _text(canvas, date, dateStyle, w / 2, y + 50);

    // Under the card, on the purple: the invitation.
    // The leaderboard offers a certificate at any place, so only claim what is true.
    final title = data.title;
    final boast = title == null
        ? 'I finished the whole quiz on Hywill!'
        : title.isTopper
        ? "I'm a topper on Hywill!"
        : title.rank <= 10
            ? "I'm in the top 10 on Hywill!"
            : "I'm on the Hywill leaderboard!";
    _text(
      canvas,
      boast,
      _display(44, AppColors.white),
      w / 2,
      1228,
      maxWidth: w - 120,
    );
    final site = AppConfig.siteUrl.replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'/$'), '');
    _text(
      canvas,
      'Practise for ${data.exam ?? 'LSS & USS'} with me at $site',
      _body(30, FontWeight.w600, AppColors.brand100),
      w / 2,
      1282,
      maxWidth: w - 120,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(CertificatePainter old) =>
      old.data.title != data.title || old.data.completion != data.completion || old.data.name != data.name || old.images != images;

  // --- text -----------------------------------------------------------------

  static TextStyle _display(double size, Color color, [FontWeight weight = FontWeight.w800]) =>
      AppText.display(size: size, weight: weight, color: color, height: 1).copyWith(letterSpacing: 0);

  static TextStyle _body(double size, FontWeight weight, Color color) =>
      AppText.body(size: size, weight: weight, color: color, height: 1);

  static TextPainter _layout(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  static double _measure(String text, TextStyle style) => _layout(text, style).width;

  /// Centred on [cx] with its baseline on [baseline], squeezed to [maxWidth]
  /// if longer - as canvas `fillText` does. Returns the drawn width.
  static double _text(Canvas canvas, String text, TextStyle style, double cx, double baseline, {double? maxWidth}) {
    final tp = _layout(text, style);
    final top = baseline - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final squeeze = maxWidth != null && tp.width > maxWidth ? maxWidth / tp.width : 1.0;
    canvas.save();
    canvas.translate(cx, top);
    canvas.scale(squeeze, 1);
    tp.paint(canvas, Offset(-tp.width / 2, 0));
    canvas.restore();
    return tp.width * squeeze;
  }

  /// The largest size from [max] down to [min] at which the name fits [width].
  static double _fit(String text, double width, double max, double min) {
    for (var size = max; size > min; size -= 4) {
      if (_measure(text, _display(size, AppColors.brand700)) <= width) return size;
    }
    return min;
  }

  static List<String> _wrap(String text, TextStyle style, double width) {
    final lines = <String>[];
    var line = '';
    for (final word in text.split(' ')) {
      final next = line.isEmpty ? word : '$line $word';
      if (_measure(next, style) > width && line.isNotEmpty) {
        lines.add(line);
        line = word;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) lines.add(line);
    return lines;
  }

  // --- shapes ---------------------------------------------------------------

  static void _image(Canvas canvas, ui.Image image, Rect dst) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    dst,
    Paint()..filterQuality = FilterQuality.high,
  );

  /// Round dots along a rounded rectangle, [gap] apart.
  static void _dotted(Canvas canvas, RRect rrect, Color color, double size, double gap) {
    final paint = Paint()..color = color;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += gap) {
        final at = metric.getTangentForOffset(d)?.position;
        if (at != null) canvas.drawCircle(at, size / 2, paint);
      }
    }
  }

  /// The medal: a scalloped gold rosette with two ribbon tails, the place
  /// ("1st", "4th", "10th") in the middle. The one loud thing on the paper.
  static void _rosette(Canvas canvas, double cx, double cy, int? rank) {
    void tail(double dx, Color colour) {
      canvas.drawPath(
        Path()
          ..moveTo(cx + dx - 44, cy + 40)
          ..lineTo(cx + dx + 44, cy + 40)
          ..lineTo(cx + dx * 1.9 + 40, cy + 200)
          ..lineTo(cx + dx * 1.9, cy + 172)
          ..lineTo(cx + dx * 1.9 - 40, cy + 200)
          ..close(),
        Paint()..color = colour,
      );
    }

    tail(-46, AppColors.pink500);
    tail(46, AppColors.brand500);

    const bumps = 22;
    final edge = Path();
    for (var i = 0; i <= bumps * 2; i++) {
      final a = math.pi * i / bumps - math.pi / 2;
      final r = i.isEven ? 128.0 : 112.0;
      final p = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
      i == 0 ? edge.moveTo(p.dx, p.dy) : edge.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(edge..close(), Paint()..color = AppColors.accent500);
    canvas.drawCircle(Offset(cx, cy), 98, Paint()..color = AppColors.accent400);

    final ring = Paint()..color = AppColors.accent300;
    for (var a = 0.0; a < math.pi * 2; a += 12 / 84) {
      canvas.drawCircle(Offset(cx + math.cos(a) * 84, cy + math.sin(a) * 84), 2, ring);
    }

    // No place to print - the day was finished, not won: a star instead.
    if (rank == null) {
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final a = math.pi * i / 5 - math.pi / 2;
        final r = i.isEven ? 62.0 : 27.0;
        final p = Offset(cx + math.cos(a) * r, cy + 4 + math.sin(a) * r);
        i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(star..close(), Paint()..color = AppColors.brand800);
      return;
    }

    // The place: a big number and a small raised suffix, centred together.
    // Two digits ("10") step the number down so it stays inside the gold; three
    // ("123rd", a leaderboard place) step it down again.
    final number = '$rank';
    final suffix = ordinal(rank).substring(number.length);
    final size = number.length > 2
        ? 76.0
        : number.length > 1
            ? 104.0
            : 136.0;
    final numberTp = _layout(number, _display(size, AppColors.brand800));
    final suffixTp = _layout(suffix, _display(40, AppColors.brand800));
    final x = cx - (numberTp.width + suffixTp.width + 4) / 2;
    final numberBaseline = cy + size * 0.35;
    numberTp.paint(
      canvas,
      Offset(x, numberBaseline - numberTp.computeDistanceToActualBaseline(TextBaseline.alphabetic)),
    );
    final suffixBaseline = cy - size * 0.05;
    suffixTp.paint(
      canvas,
      Offset(
        x + numberTp.width + 4,
        suffixBaseline - suffixTp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
  }

  /// Stars, dots and diamonds on the purple - the header's confetti, at a party.
  static void _confetti(Canvas canvas) {
    void star(double x, double y, double r, Color colour) {
      final path = Path();
      for (var i = 0; i < 10; i++) {
        final a = math.pi * i / 5 - math.pi / 2;
        final rr = i.isEven ? r : r * 0.45;
        final p = Offset(x + math.cos(a) * rr, y + math.sin(a) * rr);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path..close(), Paint()..color = colour);
    }

    void dot(double x, double y, double r, Color colour) => canvas.drawCircle(Offset(x, y), r, Paint()..color = colour);

    void diamond(double x, double y, double s, Color colour) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.pi / 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s, height: s), Radius.circular(s / 4)),
        Paint()..color = colour,
      );
      canvas.restore();
    }

    star(140, 80, 26, AppColors.accent400);
    star(930, 96, 20, AppColors.accent300);
    star(1010, 1200, 18, AppColors.accent400);
    star(70, 1290, 14, AppColors.accent300);
    dot(300, 60, 8, AppColors.pink300);
    dot(780, 52, 6, AppColors.brand300);
    dot(40, 640, 7, AppColors.pink300);
    dot(1045, 520, 9, AppColors.brand300);
    dot(200, 1320, 6, AppColors.pink300);
    dot(880, 1318, 7, AppColors.brand300);
    diamond(60, 220, 16, AppColors.brand400);
    diamond(1020, 300, 14, AppColors.pink400);
    diamond(980, 1290, 12, AppColors.brand400);
  }
}

/// Opens the certificate sheet: the picture, every title they hold, and
/// "Share on WhatsApp" - the system share sheet with the picture attached and
/// the caption, which is how a Kerala parent posts a Status.
Future<void> showTopperCertificate(
  BuildContext context, {
  required String name,
  required List<TopperTitle> titles,
  DayCompletion? completion,
  String? school,
  String? gender,
  String? exam,
}) {
  return showUiSheet<void>(
    context,
    title: 'Your certificate',
    builder: (_) => TopperCertificateSheet(
      name: name,
      titles: titles,
      completion: completion,
      school: school,
      gender: gender,
      exam: exam,
    ),
  );
}

class TopperCertificateSheet extends StatefulWidget {
  const TopperCertificateSheet({
    super.key,
    required this.name,
    required this.titles,
    this.completion,
    this.school,
    this.gender,
    this.exam,
    this.share,
    this.save,
    this.images,
  });

  final String name;
  /// Empty when this is for finishing a special day.
  final List<TopperTitle> titles;
  final DayCompletion? completion;
  final String? school;
  final String? gender;
  final String? exam;

  /// Replaced in tests; the system share sheet otherwise.
  final Future<void> Function(Uint8List png, CertificateData data)? share;

  /// Replaced in tests; the system sheet otherwise, where "Save to Files" or
  /// "Save image" keeps the file on the phone.
  final Future<void> Function(Uint8List bytes, String fileName, String mimeType)? save;

  /// Already-decoded logo and mascot, for tests; loaded from the assets otherwise.
  final CertificateImages? images;

  @override
  State<TopperCertificateSheet> createState() => _TopperCertificateSheetState();
}

class _TopperCertificateSheetState extends State<TopperCertificateSheet> {
  int _selected = 0;
  CertificateImages? _images;

  /// What is being made right now: 'share', 'png' or 'pdf'. One at a time, and
  /// only that button shows the spinner.
  String? _busy;
  String? _note;
  late final _issuedOn = widget.completion?.completedAt ?? DateTime.now();

  CertificateData get _data => CertificateData(
    name: widget.name,
    title: widget.titles.isEmpty ? null : widget.titles[_selected.clamp(0, widget.titles.length - 1)],
    completion: widget.completion,
    school: widget.school,
    gender: widget.gender,
    exam: widget.exam,
    issuedOn: _issuedOn,
  );

  @override
  void initState() {
    super.initState();
    _images = widget.images;
    if (_images == null) {
      CertificateImages.load(widget.gender).then((images) {
        if (mounted) setState(() => _images = images);
      });
    }
  }

  Future<void> _share() async {
    final images = _images;
    if (images == null || _busy != null) return;
    setState(() {
      _busy = 'share';
      _note = null;
    });
    try {
      final data = _data;
      final png = await CertificatePainter.png(data, images);
      final share = widget.share;
      if (share != null) {
        await share(png, data);
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(png, mimeType: 'image/png', name: data.fileName)],
            fileNameOverrides: [data.fileName],
            text: data.caption,
            subject: 'Hywill topper',
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _note = 'The certificate could not be shared just now. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// "Download": the PNG, or the same picture as a PDF, handed to the system
  /// sheet so it can be saved - the app's version of the web's two buttons.
  Future<void> _download({required bool pdf}) async {
    final images = _images;
    if (images == null || _busy != null) return;
    setState(() {
      _busy = pdf ? 'pdf' : 'png';
      _note = null;
    });
    try {
      final data = _data;
      final png = await CertificatePainter.png(data, images);
      final bytes = pdf ? await CertificatePainter.pdf(png) : png;
      final name = pdf ? data.pdfFileName : data.fileName;
      final mime = pdf ? 'application/pdf' : 'image/png';
      final save = widget.save;
      if (save != null) {
        await save(bytes, name, mime);
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: mime, name: name)],
            fileNameOverrides: [name],
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _note = 'The certificate could not be saved just now. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final images = _images;
    final data = _data;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: AspectRatio(
            aspectRatio: CertificatePainter.width / CertificatePainter.height,
            child: images == null
                ? const ColoredBox(
                    color: AppColors.brand600,
                    child: Center(child: UiSpinner()),
                  )
                : Semantics(
                    image: true,
                    label: 'Certificate: ${widget.name}, ${data.heading}',
                    child: CustomPaint(painter: CertificatePainter(data, images)),
                  ),
          ),
        ),
        // Every title they hold; the picture follows the one picked.
        if (widget.titles.length > 1) ...[
          const SizedBox(height: 16),
          Text(
            'You have ${widget.titles.length} certificates',
            style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink700),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, title) in widget.titles.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    selected: i == _selected,
                    child: GestureDetector(
                      onTap: () => setState(() => _selected = i),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: i == _selected ? AppColors.brand600 : AppColors.brand50,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Text(
                          title.text,
                          style: AppText.body(
                            size: AppText.sm,
                            weight: FontWeight.w600,
                            color: i == _selected ? AppColors.white : AppColors.brand700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (_note != null) ...[const SizedBox(height: 16), UiAlert(_note, tone: UiAlertTone.info)],
        const SizedBox(height: 16),
        UiButton(
          label: 'Share on WhatsApp',
          block: true,
          loading: _busy == 'share',
          onPressed: images == null ? null : _share,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: UiButton(
                label: 'Download PNG',
                variant: UiButtonVariant.secondary,
                block: true,
                loading: _busy == 'png',
                onPressed: images == null ? null : () => _download(pdf: false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: UiButton(
                label: 'Download PDF',
                variant: UiButtonVariant.secondary,
                block: true,
                loading: _busy == 'pdf',
                onPressed: images == null ? null : () => _download(pdf: true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
