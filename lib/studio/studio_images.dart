import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Prépare une image pour le Studio : orientation corrigée, 2400 px au plus
/// (assez pour imprimer en A4 à 300 dpi), PNG si elle a de la transparence (logo), sinon JPEG.
Future<Uint8List> prepareStudioImage(Uint8List bytes) => compute(_prepare, bytes);

Uint8List _prepare(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Image illisible');
  var im = img.bakeOrientation(decoded);
  const max = 2400;
  if (im.width > max || im.height > max) {
    im = im.width >= im.height ? img.copyResize(im, width: max) : img.copyResize(im, height: max);
  }
  final alpha = im.hasAlpha && _usesAlpha(im);
  return Uint8List.fromList(alpha ? img.encodePng(im) : img.encodeJpg(im, quality: 90));
}

/// Vrai si au moins un pixel (échantillonné) est transparent.
bool _usesAlpha(img.Image im) {
  final step = (im.width * im.height ~/ 20000).clamp(1, 1 << 20);
  var i = 0;
  for (final p in im) {
    if (i++ % step != 0) continue;
    if (p.a < p.maxChannelValue) return true;
  }
  return false;
}
