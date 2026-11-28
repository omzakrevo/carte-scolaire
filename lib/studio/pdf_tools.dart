import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../services/photo_utils.dart';
import '../services/sheet_reader.dart';
import 'scan_tools.dart';

/// Un élément à assembler : un PDF existant ou une image.
class MergeItem {
  final String name;
  final Uint8List bytes;
  final bool isPdf;
  MergeItem(this.name, this.bytes) : isPdf = name.toLowerCase().endsWith('.pdf');
}

/// Une page scannée : image traitée et mots reconnus (positions en pixels de l'image).
class ScanPage {
  final Uint8List jpeg;
  final int width;
  final int height;
  final List<OcrWord> words;
  ScanPage(this.jpeg, this.width, this.height, [this.words = const []]);
}

const _a4 = PdfPageFormat.a4;

pw.Page _imagePage(Uint8List bytes, int w, int h, {List<OcrWord> words = const [], pw.Font? font, bool trial = false}) {
  final landscape = w > h;
  final format = (landscape ? _a4.landscape : _a4).copyWith(marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0);
  // Image entière, centrée, avec une petite marge blanche.
  const margin = 12.0;
  final scale = [(format.width - 2 * margin) / w, (format.height - 2 * margin) / h].reduce((a, b) => a < b ? a : b);
  final iw = w * scale, ih = h * scale;
  final left = (format.width - iw) / 2, top = (format.height - ih) / 2;
  return pw.Page(
    pageFormat: format,
    build: (_) => pw.Stack(children: [
      pw.Positioned(left: left, top: top, child: pw.Image(pw.MemoryImage(bytes), width: iw, height: ih)),
      // Texte reconnu, invisible mais sélectionnable et cherchable.
      for (final word in words)
        if (word.text.trim().isNotEmpty)
          pw.Positioned(
            left: left + word.left * scale,
            top: top + word.top * scale,
            child: pw.SizedBox(
              width: word.width * scale,
              height: word.height * scale,
              child: pw.FittedBox(
                fit: pw.BoxFit.fill,
                child: pw.Text(word.text,
                    style: pw.TextStyle(font: font, fontSize: 10, renderingMode: PdfTextRenderingMode.invisible)),
              ),
            ),
          ),
      if (trial)
        pw.Positioned(
          left: 0,
          right: 0,
          bottom: 4,
          child: pw.Center(child: pw.Text('Version d\'essai', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
        ),
    ]),
  );
}

Future<pw.Font?> _font() async {
  try {
    return pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  } catch (_) {
    return null;
  }
}

(int, int) imageSize(Uint8List bytes) {
  final d = img.decodeImage(bytes);
  if (d == null) throw const FormatException('Image illisible');
  return (d.width, d.height);
}

/// Assemble des PDF et des images dans l'ordre donné, en un seul PDF.
/// Les pages des PDF sont reprises en image (150 points par pouce).
Future<Uint8List> mergeToPdf(List<MergeItem> items, {bool trial = false, void Function(String step)? onStep}) async {
  final doc = pw.Document(title: 'Documents assemblés', creator: 'Carte Scolaire – Outils PDF');
  const dpi = 150.0;
  for (final it in items) {
    onStep?.call(it.name);
    if (it.isPdf) {
      await for (final r in Printing.raster(it.bytes, dpi: dpi)) {
        final jpg = await pngToJpeg(await r.toPng());
        final format = PdfPageFormat(r.width / dpi * 72, r.height / dpi * 72, marginAll: 0);
        doc.addPage(pw.Page(
          pageFormat: format,
          build: (_) => pw.Stack(children: [
            pw.Image(pw.MemoryImage(jpg), width: format.width, height: format.height, fit: pw.BoxFit.fill),
            if (trial)
              pw.Positioned(
                left: 0,
                right: 0,
                bottom: 4,
                child: pw.Center(child: pw.Text('Version d\'essai', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
              ),
          ]),
        ));
      }
    } else {
      final jpg = await loadScanPhoto(it.bytes, maxSide: 2400);
      final (w, h) = imageSize(jpg);
      doc.addPage(_imagePage(jpg, w, h, trial: trial));
    }
  }
  return doc.save();
}

/// PDF à partir de pages scannées (avec le texte reconnu, invisible, quand il existe).
Future<Uint8List> scansToPdf(List<ScanPage> pages, {bool trial = false}) async {
  final font = pages.any((p) => p.words.isNotEmpty) ? await _font() : null;
  final doc = pw.Document(title: 'Document scanné', creator: 'Carte Scolaire – Outils PDF');
  for (final p in pages) {
    doc.addPage(_imagePage(p.jpeg, p.width, p.height, words: p.words, font: font, trial: trial));
  }
  return doc.save();
}

/// Texte reconnu, ligne par ligne (mots regroupés par hauteur).
String wordsToText(List<OcrWord> words) {
  if (words.isEmpty) return '';
  final sorted = [...words]..sort((a, b) => a.cy.compareTo(b.cy));
  final lines = <List<OcrWord>>[];
  for (final w in sorted) {
    if (lines.isNotEmpty) {
      final last = lines.last;
      final ref = last.first;
      if ((w.cy - ref.cy).abs() < ref.height * 0.6) {
        last.add(w);
        continue;
      }
    }
    lines.add([w]);
  }
  return [
    for (final l in lines) (l..sort((a, b) => a.left.compareTo(b.left))).map((e) => e.text).join(' '),
  ].join('\n');
}
