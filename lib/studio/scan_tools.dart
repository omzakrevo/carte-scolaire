import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

// Traitement des photos de documents : redressement (4 coins) et rendu « scanné ».

/// Rendus proposés.
const scanFilters = <String, String>{
  'couleur': 'Couleur nette',
  'gris': 'Niveaux de gris',
  'nb': 'Noir et blanc',
  'original': 'Original',
};

/// Coins du document dans la photo, en fractions (0 à 1) : haut-gauche, haut-droit, bas-droit, bas-gauche.
typedef ScanCorners = List<(double, double)>;

const defaultCorners = <(double, double)>[(0.03, 0.03), (0.97, 0.03), (0.97, 0.97), (0.03, 0.97)];

/// Photo d'origine décodée, redressée selon l'EXIF et réduite, en JPEG.
Future<Uint8List> loadScanPhoto(Uint8List bytes, {int maxSide = 3000}) => compute(_load, (bytes, maxSide));

Uint8List _load((Uint8List, int) a) {
  final d = img.decodeImage(a.$1);
  if (d == null) throw const FormatException('Image illisible');
  var im = img.bakeOrientation(d);
  im = _limit(im, a.$2);
  return Uint8List.fromList(img.encodeJpg(im, quality: 92));
}

img.Image _limit(img.Image im, int maxSide) {
  final long = math.max(im.width, im.height);
  if (long <= maxSide) return im;
  return im.width >= im.height
      ? img.copyResize(im, width: maxSide, interpolation: img.Interpolation.average)
      : img.copyResize(im, height: maxSide, interpolation: img.Interpolation.average);
}

/// Redresse et embellit une page. Renvoie un JPEG.
Future<Uint8List> processScan(Uint8List photo, ScanCorners corners, String filter, {int maxSide = 2400}) =>
    compute(_process, (photo, [for (final c in corners) ...[c.$1, c.$2]], filter, maxSide));

Uint8List _process((Uint8List, List<double>, String, int) a) {
  final src = img.decodeImage(a.$1);
  if (src == null) throw const FormatException('Image illisible');
  final out = processScanImage(src, [for (var i = 0; i < 4; i++) (a.$2[i * 2], a.$2[i * 2 + 1])], a.$3, maxSide: a.$4);
  return Uint8List.fromList(img.encodeJpg(out, quality: 88));
}

/// Version synchrone (utilisée par les tests).
img.Image processScanImage(img.Image src, ScanCorners c, String filter, {int maxSide = 2400}) {
  img.Point p(int i) => img.Point(c[i].$1 * (src.width - 1), c[i].$2 * (src.height - 1));
  double dist(int i, int j) {
    final a = p(i), b = p(j);
    return math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));
  }

  var w = ((dist(0, 1) + dist(3, 2)) / 2).round();
  var h = ((dist(0, 3) + dist(1, 2)) / 2).round();
  final k = math.min(1.0, maxSide / math.max(w, h));
  w = math.max(8, (w * k).round());
  h = math.max(8, (h * k).round());
  var im = img.copyRectify(
    src,
    topLeft: p(0),
    topRight: p(1),
    bottomRight: p(2),
    bottomLeft: p(3),
    interpolation: img.Interpolation.linear,
    toImage: img.Image(width: w, height: h, numChannels: 3),
  );
  if (filter == 'original') return im;
  im = _flatten(im, color: filter == 'couleur');
  if (filter == 'gris') return _stretch(im, gray: true);
  if (filter == 'nb') return _threshold(im);
  return _stretch(im, gray: false);
}

/// Estime l'éclairage du fond (ombres, papier jauni) et le retire : le papier devient blanc.
img.Image _flatten(img.Image im, {required bool color}) {
  final gray = img.grayscale(img.Image.from(im));
  // Fond = éclaircissement local sur une version très réduite (le texte, fin, disparaît).
  final sw = math.max(8, im.width ~/ 24), sh = math.max(8, im.height ~/ 24);
  final small = img.copyResize(gray, width: sw, height: sh, interpolation: img.Interpolation.average);
  final dil = img.Image(width: sw, height: sh, numChannels: 3);
  for (var y = 0; y < sh; y++) {
    for (var x = 0; x < sw; x++) {
      var m = 0.0;
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          final xx = (x + dx).clamp(0, sw - 1), yy = (y + dy).clamp(0, sh - 1);
          m = math.max(m, small.getPixel(xx, yy).r.toDouble());
        }
      }
      dil.setPixelRgb(x, y, m, m, m);
    }
  }
  final bg = img.copyResize(dil, width: im.width, height: im.height, interpolation: img.Interpolation.linear);
  final src = im.getBytes(order: img.ChannelOrder.rgb);
  final b = bg.getBytes(order: img.ChannelOrder.rgb);
  final out = Uint8List(im.width * im.height * 3);
  for (var j = 0; j < out.length; j += 3) {
    final f = 245 / math.max(40, b[j]);
    if (color) {
      out[j] = (src[j] * f).clamp(0, 255).toInt();
      out[j + 1] = (src[j + 1] * f).clamp(0, 255).toInt();
      out[j + 2] = (src[j + 2] * f).clamp(0, 255).toInt();
    } else {
      final g = (0.299 * src[j] + 0.587 * src[j + 1] + 0.114 * src[j + 2]) * f;
      out[j] = out[j + 1] = out[j + 2] = g.clamp(0, 255).toInt();
    }
  }
  return img.Image.fromBytes(width: im.width, height: im.height, bytes: out.buffer, numChannels: 3);
}

/// Étire les niveaux (1 % le plus sombre → noir, 2 % le plus clair → blanc) et renforce un peu les couleurs.
img.Image _stretch(img.Image im, {required bool gray}) {
  final px = im.getBytes(order: img.ChannelOrder.rgb);
  final hist = List<int>.filled(256, 0);
  for (var j = 0; j < px.length; j += 3) {
    hist[((px[j] * 299 + px[j + 1] * 587 + px[j + 2] * 114) ~/ 1000)]++;
  }
  final n = px.length ~/ 3;
  var lo = 0, hi = 255, acc = 0;
  for (var v = 0; v < 256; v++) {
    acc += hist[v];
    if (acc > n * 0.01) {
      lo = v;
      break;
    }
  }
  acc = 0;
  for (var v = 255; v >= 0; v--) {
    acc += hist[v];
    if (acc > n * 0.02) {
      hi = v;
      break;
    }
  }
  if (hi - lo < 30) return im;
  final scale = 255 / (hi - lo);
  final out = Uint8List(px.length);
  for (var j = 0; j < px.length; j += 3) {
    for (var c = 0; c < 3; c++) {
      out[j + c] = ((px[j + c] - lo) * scale).clamp(0, 255).toInt();
    }
    if (!gray) {
      // Saturation légèrement augmentée (tampons, signatures, logos).
      final l = (out[j] + out[j + 1] + out[j + 2]) / 3;
      for (var c = 0; c < 3; c++) {
        out[j + c] = (l + (out[j + c] - l) * 1.25).clamp(0, 255).toInt();
      }
    }
  }
  return img.Image.fromBytes(width: im.width, height: im.height, bytes: out.buffer, numChannels: 3);
}

/// Noir et blanc net, comme une photocopie.
img.Image _threshold(img.Image im) {
  final px = im.getBytes(order: img.ChannelOrder.rgb);
  final out = Uint8List(px.length);
  for (var j = 0; j < px.length; j += 3) {
    final v = px[j] < 175 ? (px[j] < 120 ? 0 : ((px[j] - 120) * 4.6).clamp(0, 255).toInt()) : 255;
    out[j] = out[j + 1] = out[j + 2] = v;
  }
  return img.Image.fromBytes(width: im.width, height: im.height, bytes: out.buffer, numChannels: 3);
}
