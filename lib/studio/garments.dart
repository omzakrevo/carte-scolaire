import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'studio_models.dart';
import 'studio_render.dart';

// Vêtements dessinés à plat, en millimètres, sur une page de 900 × 840 mm (taille M).
// Le même dessin sert à la maquette (aperçu) et aux pièces à imprimer pour la sublimation.

const garmentPageW = 900.0;
const garmentPageH = 840.0;
const _cx = garmentPageW / 2;

/// Sortes de vêtements.
const garmentKinds = <String, String>{
  'tshirt': 'T-shirt col rond',
  'tshirt_v': 'T-shirt col V',
  'polo': 'Polo',
  'maillot': 'Maillot de football',
  'maillot_col': 'Maillot à col polo',
  'basket': 'Maillot sans manches',
  'manches_longues': 'T-shirt manches longues',
};

/// Designs d'impression du corps du vêtement.
const garmentDesigns = <String, String>{
  'uni': 'Uni',
  'rayures_v': 'Rayures verticales',
  'rayures_h': 'Rayures horizontales',
  'echarpe': 'Écharpe (diagonale)',
  'moitie': 'Deux moitiés',
  'bande': 'Bande poitrine',
  'degrade': 'Dégradé',
  'flancs': 'Côtés colorés',
  'chevron': 'Chevron',
  'epaules': 'Épaules colorées',
  'eclair': 'Éclair',
  'points': 'Points (trame)',
  'kente': 'Bandes kente',
  'wax': 'Wax en bas',
  'bogolan': 'Bogolan',
  'vagues': 'Vagues',
};

/// Tailles : facteur d'échelle par rapport à la taille M (largeur de poitrine ≈ 52 cm).
const garmentSizes = <String, double>{
  '4 ans': 0.62,
  '8 ans': 0.72,
  '12 ans': 0.82,
  'XS': 0.88,
  'S': 0.94,
  'M': 1.0,
  'L': 1.06,
  'XL': 1.12,
  '2XL': 1.18,
  '3XL': 1.24,
  '4XL': 1.30,
};

/// Paramètres de coupe d'un vêtement (millimètres, demi-largeurs depuis le milieu).
class _Spec {
  final double neckHalf, neckY, neckFront, neckBack;
  final double shoulderX, shoulderY, underX, underY, hemX, hemY;
  final bool sleeves, raglan, longSleeves;
  final String collar; // round, v, polo, none
  const _Spec({
    this.neckHalf = 85,
    this.neckY = 70,
    this.neckFront = 85,
    this.neckBack = 22,
    this.shoulderX = 230,
    this.shoulderY = 105,
    this.underX = 262,
    this.underY = 330,
    this.hemX = 265,
    this.hemY = 800,
    this.sleeves = true,
    this.raglan = false,
    this.longSleeves = false,
    this.collar = 'round',
  });
}

const _specs = <String, _Spec>{
  'tshirt': _Spec(),
  'tshirt_v': _Spec(neckFront: 140, collar: 'v'),
  'polo': _Spec(neckHalf: 80, neckFront: 40, neckBack: 18, collar: 'polo'),
  'maillot': _Spec(neckFront: 130, collar: 'v', raglan: true),
  'maillot_col': _Spec(neckHalf: 80, neckFront: 40, neckBack: 18, collar: 'polo', raglan: true),
  'basket': _Spec(neckHalf: 105, neckFront: 130, neckBack: 55, shoulderX: 175, shoulderY: 82, underX: 255, sleeves: false),
  'manches_longues': _Spec(longSleeves: true),
};

/// Formes d'un vêtement : silhouette, corps, manches, encolure.
class GarmentShape {
  final String kind;
  final bool back;
  final _Spec spec;
  late final Path body;
  late final Path? sleeveLeft;
  late final Path? sleeveRight;
  late final Path outline;
  late final Path neckline; // ligne de l'encolure (côté visible)
  late final Path neckHole; // creux de l'encolure (on voit l'intérieur du dos)
  late final List<(Offset, Offset)> cuffs; // bords des manches

  GarmentShape(this.kind, {this.back = false}) : spec = _specs[kind] ?? _specs['tshirt']! {
    final s = spec;
    final depth = back ? s.neckBack : s.neckFront;
    final lNeck = Offset(_cx - s.neckHalf, s.neckY), rNeck = Offset(_cx + s.neckHalf, s.neckY);

    void neck(Path p, {bool reverse = false}) {
      // Encolure de gauche à droite (ou l'inverse).
      final a = reverse ? rNeck : lNeck, b = reverse ? lNeck : rNeck;
      final sign = reverse ? -1 : 1;
      if (!back && s.collar == 'v') {
        p.lineTo(_cx, s.neckY + depth);
        p.lineTo(b.dx, b.dy);
      } else {
        p.cubicTo(a.dx, a.dy + depth * 0.9, _cx - sign * s.neckHalf * 0.5, s.neckY + depth, _cx, s.neckY + depth);
        p.cubicTo(_cx + sign * s.neckHalf * 0.5, s.neckY + depth, b.dx, b.dy + depth * 0.9, b.dx, b.dy);
      }
    }

    final sh = s.shoulderX, shY = s.shoulderY;
    Offset sleeveTop(int side) =>
        s.longSleeves ? Offset(_cx + side * 445, 690) : Offset(_cx + side * 430, 300);
    Offset sleeveBottom(int side) =>
        s.longSleeves ? Offset(_cx + side * 375, 720) : Offset(_cx + side * 355, 400);
    // Point de contrôle de l'emmanchure (courbe sous le bras).
    Offset armCtl(int side) => s.raglan
        ? Offset(_cx + side * (s.neckHalf + 75), s.underY - 125)
        : Offset(_cx + side * (sh - 20), s.underY - 40);

    // Corps.
    final b = Path()..moveTo(lNeck.dx, lNeck.dy);
    neck(b);
    if (s.raglan) {
      b.quadraticBezierTo(armCtl(1).dx, armCtl(1).dy, _cx + s.underX, s.underY);
    } else {
      b.lineTo(_cx + sh, shY);
      b.quadraticBezierTo(armCtl(1).dx, armCtl(1).dy, _cx + s.underX, s.underY);
    }
    b.lineTo(_cx + s.hemX, s.hemY);
    b.quadraticBezierTo(_cx, s.hemY + 14, _cx - s.hemX, s.hemY);
    b.lineTo(_cx - s.underX, s.underY);
    if (s.raglan) {
      b.quadraticBezierTo(armCtl(-1).dx, armCtl(-1).dy, lNeck.dx, lNeck.dy);
    } else {
      b.quadraticBezierTo(armCtl(-1).dx, armCtl(-1).dy, _cx - sh, shY);
    }
    b.close();
    body = b;

    Path? sleeve(int side) {
      if (!s.sleeves) return null;
      final p = Path();
      final start = s.raglan ? Offset(_cx + side * s.neckHalf, s.neckY) : Offset(_cx + side * sh, shY);
      p.moveTo(start.dx, start.dy);
      if (s.raglan) p.lineTo(_cx + side * sh, shY);
      final t = sleeveTop(side), bo = sleeveBottom(side);
      p.lineTo(t.dx, t.dy);
      p.lineTo(bo.dx, bo.dy);
      p.lineTo(_cx + side * s.underX, s.underY);
      p.quadraticBezierTo(armCtl(side).dx, armCtl(side).dy, start.dx, start.dy);
      p.close();
      return p;
    }

    sleeveLeft = sleeve(-1);
    sleeveRight = sleeve(1);
    var o = body;
    for (final sl in [sleeveLeft, sleeveRight]) {
      if (sl != null) o = Path.combine(ui.PathOperation.union, o, sl);
    }
    outline = o;
    cuffs = s.sleeves ? [for (final side in [-1, 1]) (sleeveTop(side), sleeveBottom(side))] : const [];

    neckline = Path()..moveTo(lNeck.dx, lNeck.dy);
    neck(neckline);
    // Creux : encolure du dos (peu profonde) au-dessus de celle du devant.
    final hole = Path()..moveTo(lNeck.dx, lNeck.dy);
    neck(hole);
    final backDepth = s.neckBack;
    hole.cubicTo(rNeck.dx, rNeck.dy + backDepth * 0.9, _cx + s.neckHalf * 0.5, s.neckY + backDepth, _cx, s.neckY + backDepth);
    hole.cubicTo(_cx - s.neckHalf * 0.5, s.neckY + backDepth, lNeck.dx, lNeck.dy + backDepth * 0.9, lNeck.dx, lNeck.dy);
    hole.close();
    neckHole = hole;
  }

  bool get hasSleeves => spec.sleeves;
  String get collar => spec.collar;
  double get neckY => spec.neckY;
  double get neckHalf => spec.neckHalf;
  double get neckDepth => back ? spec.neckBack : spec.neckFront;
  Rect get bodyBounds => body.getBounds();

  /// Pièces à découper pour la sublimation : nom et contour.
  List<(String, Path)> get pieces => [
        (back ? 'Dos' : 'Devant', body),
        if (sleeveLeft != null) (back ? 'Manche droite (dos)' : 'Manche gauche', sleeveLeft!),
        if (sleeveRight != null) (back ? 'Manche gauche (dos)' : 'Manche droite', sleeveRight!),
      ];
}

final _shapeCache = <String, GarmentShape>{};

GarmentShape garmentShape(String kind, bool back) =>
    _shapeCache.putIfAbsent('$kind/$back', () => GarmentShape(kind, back: back));

GarmentShape shapeOfLayer(StudioLayer l) =>
    garmentShape(l.props['kind'] as String? ?? 'tshirt', l.props['side'] == 'back');

Color _shade(Color c, double k) => k < 0 ? Color.lerp(c, Colors.black, -k)! : Color.lerp(c, Colors.white, k)!;

/// Dessin d'un vêtement (calque « garment »).
class GarmentPainter extends CustomPainter {
  final StudioLayer layer;
  final StudioPalette palette;

  /// Afficher les plis et ombres (maquette). Faux pour les pièces à imprimer.
  final bool shading;

  GarmentPainter({required this.layer, required this.palette, this.shading = true});

  Color _c(String key, String def) => resolveColor(layer.props[key] as String? ?? def, palette) ?? Colors.white;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = shapeOfLayer(layer);
    final k = size.width / garmentPageW;
    canvas.save();
    canvas.scale(k, size.height / garmentPageH);

    final bodyColor = _c('body', 'w');
    final sleeveColor = _c('sleeves', layer.props['body'] as String? ?? 'w');
    final collarColor = _c('collar', 's');
    final trimColor = _c('trim', layer.props['collar'] as String? ?? 's');
    final d1 = _c('d1', 'p');
    final d2 = _c('d2', 'a');

    // Ombre portée légère.
    if (shading) {
      canvas.drawPath(
        shape.outline.shift(const Offset(0, 6)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    // Corps et manches.
    canvas.drawPath(shape.body, Paint()..color = bodyColor);
    for (final s in [shape.sleeveLeft, shape.sleeveRight]) {
      if (s != null) canvas.drawPath(s, Paint()..color = sleeveColor);
    }

    // Design du corps.
    canvas.save();
    canvas.clipPath(shape.body);
    _design(canvas, shape, layer.props['design'] as String? ?? 'uni', d1, d2, bodyColor);
    canvas.restore();
    // Certains designs continuent sur les manches.
    final onSleeves = layer.props['designSleeves'] as bool? ?? false;
    if (onSleeves) {
      for (final s in [shape.sleeveLeft, shape.sleeveRight]) {
        if (s == null) continue;
        canvas.save();
        canvas.clipPath(s);
        _design(canvas, shape, layer.props['design'] as String? ?? 'uni', d1, d2, sleeveColor);
        canvas.restore();
      }
    }

    // Bords de manches.
    for (final (a, b) in shape.cuffs) {
      final dir = (b - a);
      final n = Offset(-dir.dy, dir.dx) / dir.distance;
      final inward = (Offset(_cx, a.dy) - a).dx.sign;
      final off = n * 18 * (n.dx.sign == inward ? 1 : -1);
      final band = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(b.dx + off.dx, b.dy + off.dy)
        ..lineTo(a.dx + off.dx, a.dy + off.dy)
        ..close();
      final sleeve = a.dx > _cx ? shape.sleeveRight : shape.sleeveLeft;
      if (sleeve == null) continue;
      canvas.save();
      canvas.clipPath(sleeve);
      canvas.drawPath(band, Paint()..color = trimColor);
      canvas.restore();
    }

    // Encolure.
    _collar(canvas, shape, bodyColor, collarColor);

    if (shading) _shadeGarment(canvas, shape);

    // Contour.
    canvas.drawPath(
      shape.outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.restore();
  }

  void _collar(Canvas canvas, GarmentShape shape, Color body, Color collar) {
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = collar;
    if (!shape.back) {
      // Intérieur du dos visible dans l'encolure.
      canvas.drawPath(shape.neckHole, Paint()..color = _shade(body, -0.28));
    }
    if (shape.collar == 'polo') {
      final y = shape.neckY;
      final nh = shape.neckHalf;
      if (shape.back) {
        // Col rabattu vu de dos : bande au-dessus de l'encolure.
        final band = Path()
          ..moveTo(_cx - nh - 12, y - 6)
          ..quadraticBezierTo(_cx, y + 30, _cx + nh + 12, y - 6)
          ..lineTo(_cx + nh + 8, y + 32)
          ..quadraticBezierTo(_cx, y + 62, _cx - nh - 8, y + 32)
          ..close();
        canvas.drawPath(band, Paint()..color = collar);
        canvas.drawPath(band, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _shade(collar, -0.35));
        return;
      }
      // Patte de boutonnage.
      final placket = Rect.fromLTWH(_cx - 17, y + 30, 34, 150);
      canvas.drawRect(placket, Paint()..color = _shade(body, -0.06));
      canvas.drawRect(placket, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _shade(body, -0.3));
      for (var i = 0; i < 3; i++) {
        final c = Offset(_cx, y + 62 + i * 42);
        canvas.drawCircle(c, 6, Paint()..color = _shade(collar, -0.15));
        canvas.drawCircle(c, 6, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black38);
      }
      // Pied de col derrière la nuque.
      final stand = Path()
        ..moveTo(_cx - nh - 6, y - 4)
        ..quadraticBezierTo(_cx, y + 22, _cx + nh + 6, y - 4)
        ..lineTo(_cx + nh, y + 10)
        ..quadraticBezierTo(_cx, y + 36, _cx - nh, y + 10)
        ..close();
      canvas.drawPath(stand, Paint()..color = _shade(collar, -0.2));
      // Deux pointes de col.
      for (final side in [-1, 1]) {
        final flap = Path()
          ..moveTo(_cx + side * (nh + 8), y - 6)
          ..lineTo(_cx + side * 4, y + 30)
          ..lineTo(_cx + side * 30, y + 92)
          ..lineTo(_cx + side * (nh + 30), y + 62)
          ..close();
        canvas.drawPath(flap, Paint()..color = collar);
        canvas.drawPath(flap, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.round
          ..color = _shade(collar, -0.35));
      }
      return;
    }
    canvas.drawPath(shape.neckline, rib);
  }

  void _shadeGarment(Canvas canvas, GarmentShape shape) {
    canvas.save();
    canvas.clipPath(shape.outline);
    final r = shape.outline.getBounds();
    // Côtés plus sombres, milieu éclairé : effet de volume.
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(r.left, 0),
          Offset(r.right, 0),
          [
            Colors.black.withValues(alpha: 0.14),
            Colors.transparent,
            Colors.white.withValues(alpha: 0.06),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.14),
          ],
          [0, 0.28, 0.5, 0.72, 1],
        ),
    );
    // Plis sous les bras et à la taille.
    final fold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = Colors.black.withValues(alpha: 0.05)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    for (final side in [-1, 1]) {
      canvas.drawLine(Offset(_cx + side * 250, 345), Offset(_cx + side * 170, 420), fold);
      canvas.drawLine(Offset(_cx + side * 245, 560), Offset(_cx + side * 150, 600), fold);
    }
    // Coutures (surpiqûres) en pointillés : bas du vêtement.
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.black.withValues(alpha: 0.22);
    final hem = shape.spec.hemY - 14;
    for (var x = _cx - shape.spec.hemX; x < _cx + shape.spec.hemX; x += 9) {
      canvas.drawLine(Offset(x, hem), Offset(x + 5, hem), seam);
    }
    canvas.restore();
  }

  void _design(Canvas canvas, GarmentShape shape, String design, Color d1, Color d2, Color base) {
    final r = shape.bodyBounds.inflate(4);
    final p1 = Paint()..color = d1;
    final p2 = Paint()..color = d2;
    switch (design) {
      case 'rayures_v':
        for (var x = _cx - 30; x > r.left - 90; x -= 120) {
          canvas.drawRect(Rect.fromLTWH(x - 60, r.top, 60, r.height), p1);
        }
        for (var x = _cx + 30; x < r.right + 90; x += 120) {
          canvas.drawRect(Rect.fromLTWH(x, r.top, 60, r.height), p1);
        }
      case 'rayures_h':
        for (var y = r.top + 150; y < r.bottom; y += 110) {
          canvas.drawRect(Rect.fromLTWH(r.left, y, r.width, 55), p1);
        }
      case 'echarpe':
        final band = Path()
          ..moveTo(r.left, r.top + 60)
          ..lineTo(r.left + 170, r.top)
          ..lineTo(r.right, r.bottom - 220)
          ..lineTo(r.right, r.bottom - 50)
          ..close();
        canvas.drawPath(band, p1);
        final thin = Path()
          ..moveTo(r.left, r.top + 115)
          ..lineTo(r.left, r.top + 150)
          ..lineTo(r.right, r.bottom + 10)
          ..lineTo(r.right, r.bottom - 25)
          ..close();
        canvas.drawPath(thin, p2);
      case 'moitie':
        canvas.drawRect(Rect.fromLTRB(_cx, r.top, r.right, r.bottom), p1);
      case 'bande':
        canvas.drawRect(Rect.fromLTWH(r.left, r.top + 190, r.width, 120), p1);
        canvas.drawRect(Rect.fromLTWH(r.left, r.top + 178, r.width, 8), p2);
        canvas.drawRect(Rect.fromLTWH(r.left, r.top + 314, r.width, 8), p2);
      case 'degrade':
        canvas.drawRect(
          r,
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, r.top + 120), Offset(0, r.bottom), [d1.withValues(alpha: 0), d1]),
        );
      case 'flancs':
        for (final side in [-1, 1]) {
          final x = side < 0 ? r.left : r.right - 95;
          canvas.drawRect(Rect.fromLTWH(x, r.top, 95, r.height), p1);
          canvas.drawRect(Rect.fromLTWH(side < 0 ? r.left + 95 : r.right - 107, r.top, 12, r.height), p2);
        }
      case 'chevron':
        final c = Path()
          ..moveTo(r.left, r.top + 120)
          ..lineTo(_cx, r.top + 300)
          ..lineTo(r.right, r.top + 120)
          ..lineTo(r.right, r.top + 220)
          ..lineTo(_cx, r.top + 400)
          ..lineTo(r.left, r.top + 220)
          ..close();
        canvas.drawPath(c, p1);
        final c2 = Path()
          ..moveTo(r.left, r.top + 240)
          ..lineTo(_cx, r.top + 420)
          ..lineTo(r.right, r.top + 240)
          ..lineTo(r.right, r.top + 260)
          ..lineTo(_cx, r.top + 440)
          ..lineTo(r.left, r.top + 260)
          ..close();
        canvas.drawPath(c2, p2);
      case 'epaules':
        canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, 150), p1);
        canvas.drawRect(Rect.fromLTWH(r.left, r.top + 150, r.width, 10), p2);
      case 'eclair':
        final z = Path()..moveTo(r.left, r.top + 230);
        var up = true;
        for (var x = r.left; x <= r.right + 60; x += 60) {
          z.lineTo(x, r.top + (up ? 200 : 290));
          up = !up;
        }
        z.lineTo(r.right + 60, r.top + 360);
        up = false;
        for (var x = r.right + 60; x >= r.left - 60; x -= 60) {
          z.lineTo(x, r.top + (up ? 270 : 360));
          up = !up;
        }
        z.close();
        canvas.drawPath(z, p1);
      case 'points':
        for (var y = r.top + 260; y < r.bottom; y += 22) {
          final t = (y - r.top - 260) / (r.bottom - r.top - 260);
          for (var x = r.left + ((y ~/ 22).isOdd ? 11 : 0); x < r.right; x += 22) {
            canvas.drawCircle(Offset(x, y), 2 + 8 * t, p1);
          }
        }
      case 'kente':
        for (final x in [r.left, r.right - 85]) {
          _pattern(canvas, 'kente', Rect.fromLTWH(x, r.top, 85, r.height), 42, d1, d2, base);
        }
      case 'wax':
        _pattern(canvas, 'wax', Rect.fromLTRB(r.left, r.top + 470, r.right, r.bottom), 70, d1, d2, base);
        canvas.drawRect(Rect.fromLTWH(r.left, r.top + 462, r.width, 10), p2);
      case 'bogolan':
        _pattern(canvas, 'bogolan', r, 60, d1, d2, base);
      case 'vagues':
        _pattern(canvas, 'vagues', Rect.fromLTRB(r.left, r.top + 380, r.right, r.bottom), 80, d1, d2, base);
      case 'uni':
      default:
        break;
    }
  }

  void _pattern(Canvas canvas, String kind, Rect r, double cell, Color c1, Color c2, Color c3) {
    canvas.save();
    canvas.clipRect(r);
    canvas.translate(r.left, r.top);
    PatternPainter(kind: kind, cell: cell, background: null, c1: c1, c2: c2, c3: kind == 'kente' ? _shade(c1, 0.4) : c3)
        .paint(canvas, r.size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(GarmentPainter old) => true;
}

/// Découpe les calques posés sur le vêtement selon sa silhouette.
class GarmentClipper extends CustomClipper<Path> {
  final StudioLayer garment;
  final double u;
  GarmentClipper(this.garment, this.u);

  @override
  Path getClip(Size size) {
    final shape = shapeOfLayer(garment);
    final kx = garment.w / garmentPageW, ky = garment.h / garmentPageH;
    final sx = kx * u, sy = ky * u;
    // Matrice 4×4 (colonnes) : échelle puis translation.
    final m = Float64List.fromList([sx, 0, 0, 0, 0, sy, 0, 0, 0, 0, 1, 0, garment.x * u, garment.y * u, 0, 1]);
    return shape.outline.transform(m);
  }

  @override
  bool shouldReclip(GarmentClipper old) => true;
}

/// Calque vêtement par défaut (couvre toute la page).
StudioLayer newGarmentLayer({
  String kind = 'tshirt',
  bool back = false,
  String body = 'w',
  String? sleeves,
  String collar = 's',
  String? trim,
  String design = 'uni',
  String d1 = 'p',
  String d2 = 'a',
  bool designSleeves = false,
}) =>
    StudioLayer(
      type: LayerType.garment,
      x: 0,
      y: 0,
      w: garmentPageW,
      h: garmentPageH,
      locked: true,
      tag: 'garment',
      props: {
        'kind': kind,
        'side': back ? 'back' : 'front',
        'body': body,
        if (sleeves != null) 'sleeves': sleeves,
        'collar': collar,
        if (trim != null) 'trim': trim,
        'design': design,
        'd1': d1,
        'd2': d2,
        if (designSleeves) 'designSleeves': true,
      },
    );

double garmentScale(String size) => garmentSizes[size] ?? 1.0;

/// Rectangle d'une pièce (avec marge de fond perdu) en millimètres de la page M.
Rect pieceRect(Path p, {double bleed = 10}) => p.getBounds().inflate(bleed);

double degToRad(double d) => d * math.pi / 180;
