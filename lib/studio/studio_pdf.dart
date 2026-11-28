import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:screenshot/screenshot.dart';

import '../services/photo_utils.dart';
import 'studio_models.dart';
import 'studio_render.dart';

/// Pixels logiques par millimètre pour le rendu d'export.
const _u = 4.0;

/// Rend une page en JPEG haute définition (environ 300 dpi, plafonné pour les grands formats).
Future<Uint8List> renderStudioPage(ScreenshotController c, StudioDoc doc, StudioPage page,
    {bool watermark = false, double maxPixels = 4200, bool png = false}) async {
  final size = Size(doc.widthMm * _u, doc.heightMm * _u);
  final longest = math.max(size.width, size.height);
  final ratio = math.min(3.0, maxPixels / longest);
  final shot = await c.captureFromWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Material(
          type: MaterialType.transparency,
          child: StudioPageView(doc: doc, page: page, u: _u, watermark: watermark),
        ),
      ),
    ),
    pixelRatio: ratio,
    targetSize: size,
    delay: const Duration(milliseconds: 120),
  );
  return png ? shot : pngToJpeg(shot);
}

/// Mise en page de l'export.
enum StudioImposition {
  /// Une page PDF par page du document, à la taille réelle.
  pages,

  /// Deux pages par feuille A4 (chevalet 21 × 14,8 cm), avec traits de coupe.
  twoPerA4,

  /// Petits formats (cartes, badges, étiquettes…) : chaque face remplit une feuille A4.
  sheetA4,
}

/// Marge de la feuille A4 : 7 mm, réduite à 5 mm quand l'objet ne tient pas autrement (tickets, étiquettes de 20 cm).
double _sheetMargin(double w, double h) => (210 - 14) / w >= 1 && (297 - 14) / h >= 1 ? 7 : 5;

/// Grille d'exemplaires sur une feuille A4 portrait (sans espace entre les exemplaires).
(int cols, int rows) sheetGrid(double w, double h) {
  final m = _sheetMargin(w, h);
  return (((210 - 2 * m) / w).floor(), ((297 - 2 * m) / h).floor());
}

// ---------------------------------------------------------------------------
// Numérotation (tickets, bons, reçus…).

final _numRe = RegExp(r'N[°o]\s*\d+', caseSensitive: false);

/// Calque à numéroter : étiquette « numero », ou texte du genre « N° 0001 ».
bool isNumberLayer(StudioLayer l) => l.type == 'text' && (l.tag == 'numero' || _numRe.hasMatch(l.text));

/// Pages du document qui portent un numéro.
bool hasNumbering(StudioDoc doc) => doc.pages.any((p) => p.layers.any(isNumberLayer));

/// Remplace le premier nombre du texte par [n], avec autant de chiffres qu'à l'origine (0001 → 0042).
String numberedText(String text, int n) {
  final m = RegExp(r'\d+').firstMatch(text);
  if (m == null) return '$text $n'.trim();
  final digits = m.group(0)!.length;
  return text.replaceRange(m.start, m.end, n.toString().padLeft(digits, '0'));
}

/// Numérotation demandée à l'export : de [start] à start + count - 1.
class StudioNumbering {
  final int start;
  final int count;
  const StudioNumbering(this.start, this.count);
}

int copiesPerA4(double w, double h) {
  final (c, r) = sheetGrid(w, h);
  return c * r;
}

Future<Uint8List> buildStudioPdf(
  StudioDoc doc, {
  bool watermark = false,
  StudioImposition imposition = StudioImposition.pages,
  List<int>? onlyPages,
  void Function(int done, int total)? onProgress,
  StudioNumbering? numbering,
}) async {
  final controller = ScreenshotController();
  if (numbering != null && imposition == StudioImposition.sheetA4 && copiesPerA4(doc.widthMm, doc.heightMm) >= 1) {
    return _numberedSheets(controller, doc, numbering, watermark: watermark, onlyPages: onlyPages, onProgress: onProgress);
  }
  final indexes = onlyPages ?? [for (var i = 0; i < doc.pages.length; i++) i];
  final images = <Uint8List>[];
  for (var k = 0; k < indexes.length; k++) {
    images.add(await renderStudioPage(controller, doc, doc.pages[indexes[k]], watermark: watermark));
    onProgress?.call(k + 1, indexes.length);
  }
  final pdf = pw.Document(title: doc.name, creator: 'Carte Scolaire – Studio');
  const mm = PdfPageFormat.mm;
  final w = doc.widthMm, h = doc.heightMm;

  if (imposition == StudioImposition.twoPerA4 && w <= 210 && h * 2 <= 297) {
    final top = (297 - 2 * h) / 2;
    final left = (210 - w) / 2;
    for (var i = 0; i < images.length; i += 2) {
      final pair = images.skip(i).take(2).toList();
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4.copyWith(marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0),
        build: (_) => pw.SizedBox(
          width: 210 * mm,
          height: 297 * mm,
          child: pw.Stack(children: [
            for (var k = 0; k < pair.length; k++)
              pw.Positioned(
                left: left * mm,
                top: (top + k * h) * mm,
                child: pw.Image(pw.MemoryImage(pair[k]), width: w * mm, height: h * mm, fit: pw.BoxFit.fill),
              ),
            // Trait de coupe entre les deux pages.
            pw.Positioned(
              left: 0,
              top: (top + h) * mm,
              child: pw.Container(width: 6 * mm, height: 0.25 * mm, color: PdfColors.grey600),
            ),
            pw.Positioned(
              left: 204 * mm,
              top: (top + h) * mm,
              child: pw.Container(width: 6 * mm, height: 0.25 * mm, color: PdfColors.grey600),
            ),
          ]),
        ),
      ));
    }
    return pdf.save();
  }

  if (imposition == StudioImposition.sheetA4 && copiesPerA4(w, h) >= 1) {
    final per = copiesPerA4(w, h);
    for (final im in images) {
      final img = pw.MemoryImage(im);
      pdf.addPage(_sheet(w, h, [for (var k = 0; k < per; k++) [img]]));
    }
    return pdf.save();
  }

  final format = PdfPageFormat(w * mm, h * mm, marginAll: 0);
  for (final im in images) {
    pdf.addPage(pw.Page(
      pageFormat: format,
      build: (_) => pw.Image(pw.MemoryImage(im), width: w * mm, height: h * mm, fit: pw.BoxFit.fill),
    ));
  }
  return pdf.save();
}

/// Une feuille A4 remplie d'exemplaires (chaque case : images superposées), avec traits de coupe.
pw.Page _sheet(double w, double h, List<List<pw.ImageProvider>> cells) {
  const mm = PdfPageFormat.mm;
  final (cols, rows) = sheetGrid(w, h);
  final left = (210 - cols * w) / 2;
  final top = (297 - rows * h) / 2;
  final mark = math.max(1.5, math.min(5.0, math.min(left, top) - 1.5)), line = 0.2;
  return pw.Page(
    pageFormat: PdfPageFormat.a4.copyWith(marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0),
    build: (_) => pw.SizedBox(
      width: 210 * mm,
      height: 297 * mm,
      child: pw.Stack(children: [
        for (var k = 0; k < cells.length && k < cols * rows; k++)
          for (final im in cells[k])
            pw.Positioned(
              left: (left + (k % cols) * w) * mm,
              top: (top + (k ~/ cols) * h) * mm,
              child: pw.Image(im, width: w * mm, height: h * mm, fit: pw.BoxFit.fill),
            ),
        // Traits de coupe dans les marges.
        for (var c = 0; c <= cols; c++) ...[
          pw.Positioned(left: (left + c * w) * mm, top: (top - mark - 0.5) * mm, child: pw.Container(width: line * mm, height: mark * mm, color: PdfColors.grey700)),
          pw.Positioned(left: (left + c * w) * mm, top: (top + rows * h + 0.5) * mm, child: pw.Container(width: line * mm, height: mark * mm, color: PdfColors.grey700)),
        ],
        for (var r = 0; r <= rows; r++) ...[
          pw.Positioned(left: (left - mark - 0.5) * mm, top: (top + r * h) * mm, child: pw.Container(width: mark * mm, height: line * mm, color: PdfColors.grey700)),
          pw.Positioned(left: (left + cols * w + 0.5) * mm, top: (top + r * h) * mm, child: pw.Container(width: mark * mm, height: line * mm, color: PdfColors.grey700)),
        ],
      ]),
    ),
  );
}

/// Feuilles A4 d'exemplaires numérotés. Le fond (sans numéro) est rendu une fois par face ;
/// seul le calque du numéro est rendu pour chaque exemplaire (rapide, même pour des centaines de tickets).
Future<Uint8List> _numberedSheets(
  ScreenshotController controller,
  StudioDoc doc,
  StudioNumbering n, {
  required bool watermark,
  List<int>? onlyPages,
  void Function(int done, int total)? onProgress,
}) async {
  final w = doc.widthMm, h = doc.heightMm;
  final per = copiesPerA4(w, h);
  final indexes = onlyPages ?? [for (var i = 0; i < doc.pages.length; i++) i];
  final count = n.count.clamp(1, 5000);
  final numberedFaces = [for (final i in indexes) doc.pages[i].layers.where(isNumberLayer).length];
  final total = indexes.length + count * numberedFaces.where((c) => c > 0).length;
  var done = 0;
  final pdf = pw.Document(title: doc.name, creator: 'Carte Scolaire – Studio');
  for (final i in indexes) {
    final page = doc.pages[i];
    final numbers = page.layers.where(isNumberLayer).toList();
    final base = page.clone()..layers.removeWhere(isNumberLayer);
    final bg = pw.MemoryImage(await renderStudioPage(controller, doc, base, watermark: watermark));
    onProgress?.call(++done, total);
    final cells = <List<pw.ImageProvider>>[];
    for (var k = 0; k < count; k++) {
      final cell = <pw.ImageProvider>[bg];
      if (numbers.isNotEmpty) {
        final overlay = StudioPage(background: '#00000000', layers: [
          for (final l in numbers) l.clone()..text = numberedText(l.text, n.start + k),
        ]);
        cell.add(pw.MemoryImage(await renderStudioPage(controller, doc, overlay, png: true, maxPixels: 2000)));
        onProgress?.call(++done, total);
      }
      cells.add(cell);
    }
    for (var s = 0; s < cells.length; s += per) {
      pdf.addPage(_sheet(w, h, cells.sublist(s, math.min(cells.length, s + per))));
    }
  }
  return pdf.save();
}
