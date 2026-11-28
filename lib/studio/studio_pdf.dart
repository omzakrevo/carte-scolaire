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
    {bool watermark = false, double maxPixels = 4200}) async {
  final size = Size(doc.widthMm * _u, doc.heightMm * _u);
  final longest = math.max(size.width, size.height);
  final ratio = math.min(3.0, maxPixels / longest);
  final png = await c.captureFromWidget(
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
  return pngToJpeg(png);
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

/// Grille d'exemplaires sur une feuille A4 portrait (marges 7 mm, sans espace entre les exemplaires).
(int cols, int rows) sheetGrid(double w, double h) => (((210 - 14) / w).floor(), ((297 - 14) / h).floor());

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
}) async {
  final controller = ScreenshotController();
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
    final (cols, rows) = sheetGrid(w, h);
    final left = (210 - cols * w) / 2;
    final top = (297 - rows * h) / 2;
    const mark = 5.0, line = 0.2;
    for (var i = 0; i < images.length; i++) {
      final img = pw.MemoryImage(images[i]);
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4.copyWith(marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0),
        build: (_) => pw.SizedBox(
          width: 210 * mm,
          height: 297 * mm,
          child: pw.Stack(children: [
            for (var r = 0; r < rows; r++)
              for (var c = 0; c < cols; c++)
                pw.Positioned(
                  left: (left + c * w) * mm,
                  top: (top + r * h) * mm,
                  child: pw.Image(img, width: w * mm, height: h * mm, fit: pw.BoxFit.fill),
                ),
            // Traits de coupe dans les marges.
            for (var c = 0; c <= cols; c++) ...[
              pw.Positioned(left: (left + c * w) * mm, top: (top - mark - 1) * mm, child: pw.Container(width: line * mm, height: mark * mm, color: PdfColors.grey700)),
              pw.Positioned(left: (left + c * w) * mm, top: (top + rows * h + 1) * mm, child: pw.Container(width: line * mm, height: mark * mm, color: PdfColors.grey700)),
            ],
            for (var r = 0; r <= rows; r++) ...[
              pw.Positioned(left: (left - mark - 1) * mm, top: (top + r * h) * mm, child: pw.Container(width: mark * mm, height: line * mm, color: PdfColors.grey700)),
              pw.Positioned(left: (left + cols * w + 1) * mm, top: (top + r * h) * mm, child: pw.Container(width: mark * mm, height: line * mm, color: PdfColors.grey700)),
            ],
          ]),
        ),
      ));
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
