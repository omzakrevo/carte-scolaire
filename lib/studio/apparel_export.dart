import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:screenshot/screenshot.dart';

import '../services/photo_utils.dart';
import 'apparel_templates.dart';
import 'garments.dart';
import 'studio_models.dart';
import 'studio_pdf.dart';
import 'studio_render.dart';

// Impression des vêtements :
// - maquette : aperçu devant / dos pour le client (A4 paysage) ;
// - zones : seulement les logos et textes, en taille réelle, en miroir pour le papier transfert ;
// - pièces : devant, dos et manches entiers (design compris), à découper, pour la sublimation complète.

enum ApparelOutput { mockup, zones, pieces }

enum ApparelPaper { a4, a3, roll }

class ApparelExportOptions {
  ApparelOutput output;
  ApparelPaper paper;
  bool mirror;
  bool perPlayer;
  String size;
  bool watermark;

  ApparelExportOptions({
    this.output = ApparelOutput.mockup,
    this.paper = ApparelPaper.a4,
    this.mirror = true,
    this.perPlayer = true,
    this.size = 'M',
    this.watermark = false,
  });
}

const _u = 4.0; // pixels logiques par millimètre

/// Rend une zone de page (en mm de la page) à l'échelle [scale] (taille du vêtement).
Future<Uint8List> _renderRegion(
  ScreenshotController c,
  StudioDoc doc,
  StudioPage page,
  Rect region, {
  required double pxPerMm,
  double scale = 1,
  bool hideGarment = false,
  bool mirror = false,
  Path? cutLine,
  bool watermark = false,
}) async {
  final u = _u * scale;
  final size = Size(region.width * u, region.height * u);
  // Au plus 4200 pixels de côté : au-delà, la mémoire des téléphones ne suit pas.
  final px = math.min(pxPerMm, 4200 / (math.max(region.width, region.height) * scale));
  final ratio = px / _u;
  Widget view = SizedBox(
    width: size.width,
    height: size.height,
    child: ClipRect(
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned(
          left: -region.left * u,
          top: -region.top * u,
          child: StudioPageView(
            doc: doc,
            page: page,
            u: u,
            hideGarment: hideGarment,
            garmentShading: false,
            watermark: watermark,
          ),
        ),
        if (cutLine != null)
          Positioned.fill(child: CustomPaint(painter: _CutLinePainter(cutLine, region, u))),
      ]),
    ),
  );
  if (mirror) view = Transform.flip(flipX: true, child: view);
  final png = await c.captureFromWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Material(type: MaterialType.transparency, child: view),
      ),
    ),
    pixelRatio: ratio,
    targetSize: size,
    delay: const Duration(milliseconds: 80),
  );
  return pngToJpeg(png);
}

class _CutLinePainter extends CustomPainter {
  final Path path;
  final Rect region;
  final double u;
  _CutLinePainter(this.path, this.region, this.u);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(u);
    canvas.translate(-region.left, -region.top);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.4
        ..color = const Color(0xFF555555),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CutLinePainter old) => true;
}

/// Encadrement (rotation comprise) des calques posés sur le vêtement.
Rect? artworkBounds(StudioPage page, {double margin = 3}) {
  Rect? r;
  for (final l in page.layers) {
    if (l.type == LayerType.garment) continue;
    if (l.type == LayerType.image && l.image == null) continue;
    if (l.isText && autoText(l).trim().isEmpty) continue;
    final c = Offset(l.x + l.w / 2, l.y + l.h / 2);
    final a = l.rotation * math.pi / 180;
    final cw = (l.w / 2 * math.cos(a)).abs() + (l.h / 2 * math.sin(a)).abs();
    final ch = (l.w / 2 * math.sin(a)).abs() + (l.h / 2 * math.cos(a)).abs();
    final b = Rect.fromLTRB(c.dx - cw, c.dy - ch, c.dx + cw, c.dy + ch);
    r = r == null ? b : r.expandToInclude(b);
  }
  return r?.inflate(margin);
}

/// Morceau à placer sur le papier.
class _Piece {
  final Uint8List image;
  final double wMm, hMm;
  final String label;
  _Piece(this.image, this.wMm, this.hMm, this.label);
}

Size _paperSize(ApparelPaper p) => p == ApparelPaper.a3 ? const Size(297, 420) : const Size(210, 297);

/// Découpe une zone trop grande pour le papier en tuiles (avec 10 mm de recouvrement).
List<(Rect, String)> _tiles(Rect r, double scale, Size printable) {
  const overlap = 10.0;
  final w = r.width * scale, h = r.height * scale;
  // Orientation la plus économe : on essaie aussi la feuille tournée.
  var sw = printable.width, sh = printable.height;
  int count(double a, double b) => ((w - overlap) / (a - overlap)).ceil().clamp(1, 99) * ((h - overlap) / (b - overlap)).ceil().clamp(1, 99);
  if (count(sh, sw) < count(sw, sh)) {
    final t = sw;
    sw = sh;
    sh = t;
  }
  final cols = w <= sw ? 1 : ((w - overlap) / (sw - overlap)).ceil();
  final rows = h <= sh ? 1 : ((h - overlap) / (sh - overlap)).ceil();
  if (cols == 1 && rows == 1) return [(r, '')];
  final stepX = cols == 1 ? 0.0 : (w - sw) / (cols - 1);
  final stepY = rows == 1 ? 0.0 : (h - sh) / (rows - 1);
  final tw = math.min(w, sw) / scale, th = math.min(h, sh) / scale;
  return [
    for (var y = 0; y < rows; y++)
      for (var x = 0; x < cols; x++)
        (
          Rect.fromLTWH(r.left + x * stepX / scale, r.top + y * stepY / scale, tw, th),
          ' – morceau ${y * cols + x + 1}/${cols * rows} (ligne ${y + 1}, colonne ${x + 1})',
        ),
  ];
}

Future<Uint8List> buildApparelPdf(
  StudioDoc doc,
  ApparelExportOptions o, {
  void Function(String step)? onProgress,
}) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);
  final pdf = pw.Document(title: doc.name, creator: 'Carte Scolaire – Studio', theme: theme);
  final controller = ScreenshotController();
  final players = parsePlayers(doc.meta['players'] as String? ?? '');
  final usePlayers = o.perPlayer && players.isNotEmpty;
  const mm = PdfPageFormat.mm;

  if (o.output == ApparelOutput.mockup) {
    onProgress?.call('Maquette…');
    final front = doc.pages.isNotEmpty ? doc.pages[0] : null;
    final back = doc.pages.length > 1 ? doc.pages[1] : null;
    final shots = <Uint8List>[];
    for (final p in [front, back]) {
      if (p == null) continue;
      shots.add(await renderStudioPage(controller, doc, p, watermark: o.watermark, maxPixels: 2600));
    }
    final garment = doc.pages.first.layers.where((l) => l.type == LayerType.garment).firstOrNull;
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4.landscape.copyWith(marginLeft: 12 * mm, marginRight: 12 * mm, marginTop: 10 * mm, marginBottom: 10 * mm),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(doc.name, style: pw.TextStyle(font: bold, fontSize: 18)),
        if (garment != null)
          pw.Text('${garmentKinds[garment.props['kind']] ?? ''} · ${garmentDesigns[garment.props['design']] ?? ''}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        pw.SizedBox(height: 6),
        pw.Expanded(
          child: pw.Row(children: [
            for (var i = 0; i < shots.length; i++)
              pw.Expanded(
                child: pw.Column(children: [
                  pw.Expanded(child: pw.Image(pw.MemoryImage(shots[i]), fit: pw.BoxFit.contain)),
                  pw.Text(i == 0 ? 'DEVANT' : 'DOS', style: pw.TextStyle(font: bold, fontSize: 11)),
                ]),
              ),
          ]),
        ),
        if (players.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Text('Joueurs (${players.length}) : ${players.map((p) => '${p.name} ${p.number} (${p.size})').join(' · ')}',
              style: const pw.TextStyle(fontSize: 8)),
        ],
      ]),
    ));
    return pdf.save();
  }

  // Zones d'impression ou pièces complètes.
  final pieces = <_Piece>[];
  final variants = <(Player?, StudioPage, int)>[];
  for (var i = 0; i < doc.pages.length; i++) {
    final p = doc.pages[i];
    final hasPlayerText = p.layers.any((l) => l.props['role'] != null);
    if (usePlayers && hasPlayerText) {
      for (final pl in players) {
        variants.add((pl, pageForPlayer(p, pl), i));
      }
    } else if (usePlayers && o.output == ApparelOutput.pieces) {
      // Pièce sans nom ni numéro : une par taille demandée.
      final sizes = players.map((e) => e.size).toSet();
      for (final s in sizes) {
        variants.add((Player('', '', s), p, i));
      }
    } else {
      variants.add((null, p, i));
    }
  }

  final paper = _paperSize(o.paper);
  const margin = 8.0, labelH = 5.0;
  final printable = Size(paper.width - 2 * margin, paper.height - 2 * margin - labelH);
  // Zones : 300 dpi ; pièces entières : 150 dpi (suffisant pour le textile, et plus léger).
  final pxPerMm = o.output == ApparelOutput.zones ? 11.8 : 5.9;

  var n = 0;
  for (final (player, page, index) in variants) {
    n++;
    onProgress?.call('Préparation ${page.name}${player == null || player.name.isEmpty ? '' : ' – ${player.name}'} ($n/${variants.length})…');
    final sizeName = player?.size ?? o.size;
    final scale = o.output == ApparelOutput.pieces ? garmentScale(sizeName) : 1.0;
    final who = player == null
        ? ''
        : [if (player.name.isNotEmpty) player.name, if (player.number.isNotEmpty) 'n° ${player.number}'].join(' ');
    final sizeLabel = o.output == ApparelOutput.pieces ? ' – taille $sizeName' : '';
    if (o.output == ApparelOutput.zones) {
      final r = artworkBounds(page);
      if (r == null) continue;
      for (final (tile, part) in o.paper == ApparelPaper.roll ? [(r, '')] : _tiles(r, 1, printable)) {
        final img = await _renderRegion(controller, doc, page, tile,
            pxPerMm: pxPerMm, hideGarment: true, mirror: o.mirror, watermark: o.watermark);
        pieces.add(_Piece(img, tile.width, tile.height,
            '${page.name}${who.isEmpty ? '' : ' – $who'}$part${o.mirror ? ' (miroir)' : ''}'));
      }
    } else {
      final garment = page.layers.where((l) => l.type == LayerType.garment).firstOrNull;
      if (garment == null) continue;
      final shape = shapeOfLayer(garment);
      for (final (name, path) in shape.pieces) {
        // Les manches sont identiques devant et dos : seulement depuis la page du devant.
        if (index > 0 && name.startsWith('Manche')) continue;
        final r = pieceRect(path);
        for (final (tile, part) in o.paper == ApparelPaper.roll ? [(r, '')] : _tiles(r, scale, printable)) {
          final img = await _renderRegion(controller, doc, page, tile,
              pxPerMm: pxPerMm,
              scale: scale,
              mirror: o.mirror,
              cutLine: path,
              watermark: o.watermark);
          pieces.add(_Piece(img, tile.width * scale, tile.height * scale,
              '$name${who.isEmpty ? '' : ' – $who'}$sizeLabel$part${o.mirror ? ' (miroir)' : ''}'));
        }
      }
    }
  }

  if (pieces.isEmpty) {
    throw ArgumentError('Rien à imprimer : ajoutez un logo ou un texte sur le vêtement.');
  }

  pw.Widget labeled(_Piece p) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Image(pw.MemoryImage(p.image), width: p.wMm * mm, height: p.hMm * mm, fit: pw.BoxFit.fill),
        pw.SizedBox(
          height: labelH * mm,
          width: math.max(p.wMm, 60) * mm,
          child: pw.Text(p.label, style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700)),
        ),
      ]);

  if (o.paper == ApparelPaper.roll) {
    // Une page par morceau, à sa taille exacte (impression sur rouleau).
    for (final p in pieces) {
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat((p.wMm + 2 * margin) * mm, (p.hMm + 2 * margin + labelH) * mm, marginAll: margin * mm),
        build: (_) => labeled(p),
      ));
    }
    return pdf.save();
  }

  // Rangement des morceaux sur les feuilles, ligne par ligne.
  const gap = 5.0;
  final sheets = <List<(double, double, _Piece)>>[];
  var sheet = <(double, double, _Piece)>[];
  var x = 0.0, y = 0.0, rowH = 0.0;
  final usableH = paper.height - 2 * margin;
  final usableW = paper.width - 2 * margin;
  for (final p in pieces) {
    final w = math.max(p.wMm, 60.0), h = p.hMm + labelH;
    if (x > 0 && x + w > usableW) {
      x = 0;
      y += rowH + gap;
      rowH = 0;
    }
    if (y > 0 && y + h > usableH) {
      sheets.add(sheet);
      sheet = [];
      x = 0;
      y = 0;
      rowH = 0;
    }
    sheet.add((x, y, p));
    x += w + gap;
    rowH = math.max(rowH, h);
  }
  if (sheet.isNotEmpty) sheets.add(sheet);
  final format = PdfPageFormat(paper.width * mm, paper.height * mm, marginAll: 0);
  for (final s in sheets) {
    pdf.addPage(pw.Page(
      pageFormat: format,
      build: (_) => pw.SizedBox(
        width: paper.width * mm,
        height: paper.height * mm,
        child: pw.Stack(children: [
          for (final (px, py, p) in s)
            pw.Positioned(left: (margin + px) * mm, top: (margin + py) * mm, child: labeled(p)),
        ]),
      ),
    ));
  }
  return pdf.save();
}
