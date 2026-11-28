import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// Maquettes produits (aperçu pour le client) : mug, sac, casquette.
// Le dessin du document est posé sur une silhouette du produit, avec ombres et reflets.

/// Format du document → produit de la maquette.
const mockupProducts = <String, String>{
  'mug': 'Mug',
  'tote': 'Sac',
  'casquette': 'Casquette',
};

bool hasProductMockup(String format) => mockupProducts.containsKey(format);

const _w = 1800.0, _h = 1000.0;

/// Dessine la maquette en PNG à partir du dessin (JPEG ou PNG) du document.
Future<Uint8List> renderProductMockup(String format, Uint8List design, {Color? background}) async {
  final codec = await ui.instantiateImageCodec(design);
  final img = (await codec.getNextFrame()).image;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, _w, _h));
  c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..color = const Color(0xFFF3F4F6));
  switch (format) {
    case 'mug':
      _mug(c, img, const Offset(470, 520), 0, handleRight: false);
      _mug(c, img, const Offset(1330, 520), 0.5, handleRight: true);
    case 'tote':
      _tote(c, img);
    default:
      _cap(c, img, background ?? Colors.white);
  }
  final pic = rec.endRecording();
  final out = await pic.toImage(_w.toInt(), _h.toInt());
  final bytes = await out.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  out.dispose();
  return bytes!.buffer.asUint8List();
}

/// PDF A4 paysage : la maquette, le nom du document et une mention.
Future<Uint8List> buildMockupPdf(String title, Uint8List mockupPng, {bool trial = false}) async {
  final pdf = pw.Document(title: title, creator: 'Carte Scolaire – Studio');
  pdf.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4.landscape.copyWith(marginTop: 28, marginBottom: 28, marginLeft: 28, marginRight: 28),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Text(title, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 10),
      pw.Expanded(child: pw.Image(pw.MemoryImage(mockupPng), fit: pw.BoxFit.contain)),
      pw.SizedBox(height: 8),
      pw.Text('Maquette : aperçu non contractuel, les couleurs peuvent légèrement varier à l\'impression.'
          '${trial ? '  ·  Version d\'essai' : ''}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
    ]),
  ));
  return pdf.save();
}

// ---------------------------------------------------------------------------
// Mug : on voit la moitié du tour (180°), le dessin suit la courbure.

void _mug(Canvas c, ui.Image img, Offset center, double from, {required bool handleRight}) {
  const bw = 560.0, bh = 620.0;
  final left = center.dx - bw / 2, top = center.dy - bh / 2;
  final body = Rect.fromLTWH(left, top, bw, bh);
  final ry = 40.0;
  final shape = Path()
    ..moveTo(left, top)
    ..lineTo(left + bw, top)
    ..lineTo(left + bw, top + bh - ry)
    ..arcToPoint(Offset(left, top + bh - ry), radius: Radius.elliptical(bw / 2, ry))
    ..close();

  // Ombre au sol.
  c.drawOval(Rect.fromCenter(center: Offset(center.dx, top + bh + 6), width: bw * 1.1, height: 60),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));

  // Anse.
  final hx = handleRight ? left + bw - 10 : left + 10;
  final dir = handleRight ? 1.0 : -1.0;
  final handle = Path()
    ..moveTo(hx, top + 120)
    ..cubicTo(hx + dir * 230, top + 90, hx + dir * 240, top + 440, hx, top + 450);
  c.drawPath(handle, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 58
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFFE6E6E6));
  c.drawPath(handle, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 14
    ..color = Colors.white.withValues(alpha: 0.7));

  c.save();
  c.clipPath(shape);
  c.drawRect(body, Paint()..color = Colors.white);
  // Zone imprimée : 85 % de la hauteur du mug, centrée.
  final printTop = top + bh * 0.09, printH = bh * 0.8;
  const strips = 90;
  final srcW = img.width.toDouble(), srcH = img.height.toDouble();
  final paint = Paint()..filterQuality = FilterQuality.medium;
  for (var i = 0; i < strips; i++) {
    final a0 = -math.pi / 2 + math.pi * i / strips, a1 = -math.pi / 2 + math.pi * (i + 1) / strips;
    final x0 = center.dx + bw / 2 * math.sin(a0), x1 = center.dx + bw / 2 * math.sin(a1);
    final u0 = from + 0.5 * i / strips, u1 = from + 0.5 * (i + 1) / strips;
    c.drawImageRect(
      img,
      Rect.fromLTRB(u0 * srcW, 0, u1 * srcW, srcH),
      Rect.fromLTRB(x0, printTop, x1 + 0.6, printTop + printH),
      paint,
    );
  }
  // Ombres et reflet (volume du cylindre).
  c.drawRect(
    body,
    Paint()
      ..shader = ui.Gradient.linear(Offset(left, 0), Offset(left + bw, 0), [
        Colors.black.withValues(alpha: 0.28),
        Colors.black.withValues(alpha: 0.0),
        Colors.white.withValues(alpha: 0.35),
        Colors.black.withValues(alpha: 0.0),
        Colors.black.withValues(alpha: 0.32),
      ], [0, 0.3, 0.42, 0.62, 1]),
  );
  c.restore();

  // Bord supérieur (ouverture).
  final rim = Rect.fromCenter(center: Offset(center.dx, top), width: bw, height: 2 * ry);
  c.drawOval(rim, Paint()..color = const Color(0xFFDADADA));
  c.drawOval(rim.deflate(12), Paint()..color = const Color(0xFF9E9E9E));
  c.drawOval(rim, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..color = Colors.white);
}

// ---------------------------------------------------------------------------
// Sac en toile.

void _tote(Canvas c, ui.Image img) {
  const cx = _w / 2;
  const bw = 640.0, bh = 700.0;
  const top = 250.0, left = cx - bw / 2;
  const canvas = Color(0xFFEDE3CC);
  // Anses.
  for (final dx in [-150.0, 150.0]) {
    final p = Path()
      ..moveTo(cx + dx - 70, top + 10)
      ..cubicTo(cx + dx - 70, top - 250, cx + dx + 70, top - 250, cx + dx + 70, top + 10);
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 34
      ..color = const Color(0xFFD9CDB2));
  }
  final bag = RRect.fromRectAndRadius(const Rect.fromLTWH(left, top, bw, bh), const Radius.circular(10));
  c.drawRRect(bag.shift(const Offset(10, 14)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.15)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20));
  c.drawRRect(bag, Paint()..color = canvas);
  // Dessin : zone de 28 × 32 cm sur un sac de 38 × 42 cm.
  final zw = bw * 280 / 380, zh = zw * img.height / img.width;
  final zone = Rect.fromLTWH(cx - zw / 2, top + (bh - zh) / 2 + 10, zw, zh);
  c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), zone,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..blendMode = BlendMode.multiply);
  // Plis légers.
  c.save();
  c.clipRRect(bag);
  c.drawRect(
    bag.outerRect,
    Paint()
      ..shader = ui.Gradient.linear(const Offset(left, 0), const Offset(left + bw, 0), [
        Colors.black.withValues(alpha: 0.10),
        Colors.white.withValues(alpha: 0.06),
        Colors.black.withValues(alpha: 0.04),
        Colors.white.withValues(alpha: 0.06),
        Colors.black.withValues(alpha: 0.12),
      ], [0, 0.25, 0.5, 0.75, 1]),
  );
  c.drawLine(const Offset(left, top + 36), const Offset(left + bw, top + 36), Paint()
    ..color = Colors.black.withValues(alpha: 0.12)
    ..strokeWidth = 2);
  c.restore();
}

// ---------------------------------------------------------------------------
// Casquette vue de face.

void _cap(Canvas c, ui.Image img, Color crown) {
  const cx = _w / 2;
  const domeW = 900.0, domeH = 560.0, base = 700.0;
  final dome = Path()
    ..moveTo(cx - domeW / 2, base)
    ..cubicTo(cx - domeW / 2, base - domeH * 1.25, cx + domeW / 2, base - domeH * 1.25, cx + domeW / 2, base)
    ..close();
  // Ombre.
  c.drawOval(Rect.fromCenter(center: const Offset(cx, base + 210), width: 1100, height: 90),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.15)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
  c.drawPath(dome, Paint()..color = crown);
  // Panneau avant imprimé (10 × 6 cm), légèrement bombé.
  c.save();
  c.clipPath(dome);
  final pw0 = domeW * 0.5, ph0 = pw0 * img.height / img.width;
  final panel = Rect.fromCenter(center: Offset(cx, base - domeH * 0.48), width: pw0, height: ph0);
  c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), panel,
      Paint()..filterQuality = FilterQuality.medium);
  // Coutures et volume.
  final seam = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = Colors.black.withValues(alpha: 0.18);
  for (final k in [-0.5, 0.5]) {
    c.drawPath(
        Path()
          ..moveTo(cx + k * domeW * 0.62, base)
          ..quadraticBezierTo(cx + k * domeW * 0.42, base - domeH * 0.7, cx, base - domeH * 0.94),
        seam);
  }
  c.drawRect(
    Rect.fromLTWH(cx - domeW / 2, base - domeH, domeW, domeH),
    Paint()
      ..shader = ui.Gradient.radial(Offset(cx - 120, base - domeH * 0.7), domeW * 0.7, [
        Colors.white.withValues(alpha: 0.22),
        Colors.black.withValues(alpha: 0.0),
        Colors.black.withValues(alpha: 0.28),
      ], [0, 0.5, 1]),
  );
  c.restore();
  // Bouton du dessus.
  c.drawCircle(Offset(cx, base - domeH * 0.94), 16, Paint()..color = Color.lerp(crown, Colors.black, 0.25)!);
  // Visière.
  final visor = Path()
    ..moveTo(cx - domeW / 2 - 30, base - 10)
    ..quadraticBezierTo(cx, base + 330, cx + domeW / 2 + 30, base - 10)
    ..quadraticBezierTo(cx, base + 90, cx - domeW / 2 - 30, base - 10)
    ..close();
  final vColor = Color.lerp(crown, Colors.black, 0.12)!;
  c.drawPath(visor, Paint()..color = vColor);
  c.drawPath(visor, Paint()
    ..shader = ui.Gradient.linear(const Offset(0, base), const Offset(0, base + 240), [
      Colors.black.withValues(alpha: 0.25),
      Colors.white.withValues(alpha: 0.08),
    ]));
  c.drawPath(
      Path()
        ..moveTo(cx - domeW / 2 + 10, base + 30)
        ..quadraticBezierTo(cx, base + 280, cx + domeW / 2 - 10, base + 30),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.black.withValues(alpha: 0.2));
}
