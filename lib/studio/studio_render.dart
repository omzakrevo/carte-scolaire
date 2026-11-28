import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'calendar_logic.dart';
import 'garments.dart';
import 'studio_models.dart';

// Dessin d'une page du Studio. Le même code sert à l'éditeur (à l'écran)
// et à l'export PDF (rendu en haute définition), pour un résultat identique.

/// Polices proposées dans le Studio (déclarées dans pubspec.yaml).
const studioFonts = <String, String>{
  'Poppins': 'Poppins (moderne)',
  'Roboto': 'Roboto (simple)',
  'Montserrat': 'Montserrat',
  'Anton': 'Anton (affiche)',
  'BebasNeue': 'Bebas Neue (titre)',
  'Staatliches': 'Staatliches',
  'Oswald': 'Oswald',
  'RussoOne': 'Russo One (sport)',
  'Graduate': 'Graduate (maillot)',
  'BlackOpsOne': 'Black Ops One (militaire)',
  'SquadaOne': 'Squada One (maillot)',
  'BowlbyOneSC': 'Bowlby One (maillot épais)',
  'SairaStencilOne': 'Saira Stencil (pochoir)',
  'ChakraPetch': 'Chakra Petch (numéros)',
  'Audiowide': 'Audiowide (futuriste)',
  'RacingSansOne': 'Racing Sans (course)',
  'ChangaOne': 'Changa One (sport)',
  'Bangers': 'Bangers (BD)',
  'Bungee': 'Bungee (enseigne)',
  'Righteous': 'Righteous (rétro)',
  'AlfaSlabOne': 'Alfa Slab One',
  'AbrilFatface': 'Abril Fatface (élégant)',
  'DMSerifDisplay': 'DM Serif (classique)',
  'Pacifico': 'Pacifico (manuscrit)',
  'Lobster': 'Lobster (manuscrit)',
  'KaushanScript': 'Kaushan Script (pinceau)',
  'GreatVibes': 'Great Vibes (calligraphie)',
};

/// Polices réellement embarquées (les autres retombent sur Poppins).
const _bundledFonts = {
  'Poppins', 'Anton', 'BebasNeue', 'Pacifico', 'Lobster', 'GreatVibes', 'RussoOne', 'BlackOpsOne',
  'Bungee', 'Graduate', 'AlfaSlabOne', 'Righteous', 'AbrilFatface', 'Staatliches', 'KaushanScript',
  'DMSerifDisplay', 'SquadaOne', 'BowlbyOneSC', 'SairaStencilOne', 'ChakraPetch', 'Audiowide', 'RacingSansOne',
  'ChangaOne', 'Bangers',
};

/// Liste affichée dans le sélecteur : uniquement les polices disponibles.
Map<String, String> get availableFonts => {
      for (final e in studioFonts.entries)
        if (e.key == 'Roboto' || _bundledFonts.contains(e.key)) e.key: e.value,
    };

String? fontFamily(String f) {
  if (f == 'Roboto') return null; // police par défaut de l'application
  return _bundledFonts.contains(f) ? f : 'Poppins';
}

/// Icônes proposées (constantes : nécessaire pour la compilation optimisée).
const studioIcons = <String, IconData>{
  'telephone': Icons.phone,
  'mobile': Icons.phone_android,
  'message': Icons.chat,
  'email': Icons.email,
  'web': Icons.language,
  'adresse': Icons.location_on,
  'horaires': Icons.schedule,
  'bus': Icons.directions_bus,
  'voiture': Icons.directions_car,
  'camion': Icons.local_shipping,
  'avion': Icons.flight,
  'moto': Icons.two_wheeler,
  'restaurant': Icons.restaurant,
  'cafe': Icons.local_cafe,
  'livraison': Icons.delivery_dining,
  'gateau': Icons.cake,
  'boutique': Icons.storefront,
  'sac': Icons.shopping_bag,
  'panier': Icons.shopping_cart,
  'ecole': Icons.school,
  'livre': Icons.menu_book,
  'eglise': Icons.church,
  'mosquee': Icons.mosque,
  'sante': Icons.local_hospital,
  'football': Icons.sports_soccer,
  'fete': Icons.celebration,
  'etoile': Icons.star,
  'coeur': Icons.favorite,
  'valide': Icons.check_circle,
  'cadeau': Icons.card_giftcard,
  'maison': Icons.home,
  'travail': Icons.work,
  'labo': Icons.science,
  'pharmacie': Icons.local_pharmacy,
  'diagnostic': Icons.biotech,
  'outils': Icons.build,
  'imprimante': Icons.print,
  'idee': Icons.lightbulb,
  'groupe': Icons.groups,
  'banque': Icons.account_balance,
  'beaute': Icons.face_retouching_natural,
  'coiffure': Icons.content_cut,
  'clim': Icons.ac_unit,
  'mode': Icons.checkroom,
};

/// Sortes de motifs (dessinés par l'application, inspirés des tissus d'Afrique de l'Ouest).
const patternKinds = <String, String>{
  'kente': 'Kente (bandes tissées)',
  'wax': 'Wax (cercles)',
  'bogolan': 'Bogolan (zigzags)',
  'losanges': 'Losanges',
  'chevrons': 'Chevrons',
  'vagues': 'Vagues',
  'points': 'Points',
  'rayures': 'Rayures',
};

/// Texte d'un calque : fixe, ou calculé (nom du mois, numéro du mois, année).
String autoText(StudioLayer l) {
  final month = ((l.props['month'] as num?)?.toInt() ?? 1).clamp(1, 12);
  final year = (l.props['year'] as num?)?.toInt() ?? DateTime.now().year;
  return switch (l.props['auto']) {
    'month' => monthNamesFr[month - 1],
    'monthYear' => '${monthNamesFr[month - 1]} $year',
    'monthNum' => month.toString().padLeft(2, '0'),
    'year' => '$year',
    'schoolYear' => '$year-${year + 1}',
    'hijri' => hijriYears(year),
    'yearVertical' => '$year'.split('').join('\n'),
    _ => l.text,
  };
}

/// Dessine une page entière. [u] = pixels par millimètre.
/// [wrap] permet à l'éditeur d'entourer chaque calque (sélection, glisser).
class StudioPageView extends StatelessWidget {
  final StudioDoc doc;
  final StudioPage page;
  final double u;
  final bool editing;
  final bool watermark;
  final Widget Function(StudioLayer layer, Widget child)? wrap;
  final List<Widget> overlay;

  /// Vêtements : ne pas dessiner le vêtement (impression des seuls motifs posés dessus).
  final bool hideGarment;

  /// Vêtements : plis et ombres de la maquette (faux pour les pièces à imprimer).
  final bool garmentShading;

  const StudioPageView({
    super.key,
    required this.doc,
    required this.page,
    required this.u,
    this.editing = false,
    this.watermark = false,
    this.wrap,
    this.overlay = const [],
    this.hideGarment = false,
    this.garmentShading = true,
  });

  @override
  Widget build(BuildContext context) {
    final pal = doc.palette;
    final bgImg = page.backgroundImage == null ? null : doc.images[page.backgroundImage];
    return SizedBox(
      width: doc.widthMm * u,
      height: doc.heightMm * u,
      child: ClipRect(
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: ColoredBox(color: resolveColor(page.background, pal) ?? Colors.white)),
          if (bgImg != null) Positioned.fill(child: Image.memory(bgImg, fit: BoxFit.cover, gaplessPlayback: true)),
          ..._layers(),
          if (watermark) Positioned.fill(child: IgnorePointer(child: _Watermark(u: u))),
          ...overlay,
        ]),
      ),
    );
  }

  Widget _positioned(StudioLayer l) => Positioned(
        left: l.x * u,
        top: l.y * u,
        width: math.max(1, l.w * u),
        height: math.max(1, l.h * u),
        child: () {
          final child = (l.type == LayerType.garment && hideGarment)
              ? const SizedBox.expand()
              : LayerView(doc: doc, layer: l, u: u, editing: editing, garmentShading: garmentShading);
          return wrap == null ? child : wrap!(l, child);
        }(),
      );

  /// Calques de la page. Sur un vêtement, ce qui est posé dessus est découpé selon sa forme.
  List<Widget> _layers() {
    final g = page.layers.indexWhere((l) => l.type == LayerType.garment);
    if (g < 0 || doc.meta['clip'] == false) return [for (final l in page.layers) _positioned(l)];
    return [
      for (final l in page.layers.take(g + 1)) _positioned(l),
      Positioned.fill(
        child: ClipPath(
          clipper: GarmentClipper(page.layers[g], u),
          child: Stack(clipBehavior: Clip.none, children: [
            for (final l in page.layers.skip(g + 1)) _positioned(l),
          ]),
        ),
      ),
    ];
  }
}

class _Watermark extends StatelessWidget {
  final double u;
  const _Watermark({required this.u});

  @override
  Widget build(BuildContext context) => Center(
        child: Transform.rotate(
          angle: -0.6,
          child: Text('VERSION D\'ESSAI',
              style: TextStyle(fontSize: 22 * u, fontWeight: FontWeight.w900, color: const Color(0x55C62828))),
        ),
      );
}

/// Dessine un calque (sans sa position, déjà donnée par le parent).
class LayerView extends StatelessWidget {
  final StudioDoc doc;
  final StudioLayer layer;
  final double u;
  final bool editing;
  final bool garmentShading;

  const LayerView({
    super.key,
    required this.doc,
    required this.layer,
    required this.u,
    this.editing = false,
    this.garmentShading = true,
  });

  @override
  Widget build(BuildContext context) {
    final l = layer;
    Widget child = switch (l.type) {
      LayerType.text => _text(),
      LayerType.image => _image(),
      LayerType.rect => _shape(false),
      LayerType.ellipse => _shape(true),
      LayerType.pattern => _pattern(),
      LayerType.calendar => CalendarBox(doc: doc, layer: l, u: u),
      LayerType.icon => _icon(),
      LayerType.qr => _qr(),
      LayerType.barcode => _barcode(),
      LayerType.garment => CustomPaint(
          painter: GarmentPainter(layer: l, palette: doc.palette, shading: garmentShading),
          child: const SizedBox.expand(),
        ),
      _ => const SizedBox.shrink(),
    };
    if (l.opacity < 1) child = Opacity(opacity: l.opacity.clamp(0.0, 1.0), child: child);
    if (l.rotation != 0) child = Transform.rotate(angle: l.rotation * math.pi / 180, child: child);
    return child;
  }

  StudioPalette get pal => doc.palette;

  Widget _qr() {
    final l = layer;
    final c = resolveColor(l.fill, pal) ?? Colors.black;
    final bg = resolveColor(l.props['bg'] as String? ?? 'w', pal);
    final data = l.text.trim().isEmpty ? ' ' : l.text.trim();
    return Container(
      color: bg,
      padding: EdgeInsets.all(math.min(l.w, l.h) * u * 0.04),
      child: QrImageView(
        data: data,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.transparent,
        eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: c),
        dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: c),
        errorStateBuilder: (_, __) => const Center(child: Icon(Icons.qr_code_2)),
      ),
    );
  }

  Widget _barcode() {
    final l = layer;
    final c = resolveColor(l.fill, pal) ?? Colors.black;
    final bg = resolveColor(l.props['bg'] as String? ?? 'w', pal);
    return Container(
      color: bg,
      child: CustomPaint(painter: Ean13Painter(l.text, c), child: const SizedBox.expand()),
    );
  }

  Widget _text() {
    final l = layer;
    final color = resolveColor(l.fill, pal) ?? Colors.black;
    final outline = resolveColor(l.stroke, pal);
    final raw = autoText(l);
    final text = l.upper ? raw.toUpperCase() : raw;
    final align = switch (l.align) { 1 => TextAlign.center, 2 => TextAlign.right, _ => TextAlign.left };
    final valign = (l.props['valign'] as num?)?.toDouble() ?? 0;
    TextStyle style(Paint? fg) => TextStyle(
          fontFamily: fontFamily(l.font),
          fontSize: math.max(0.5, l.fontSize * u),
          fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
          fontStyle: l.italic ? FontStyle.italic : FontStyle.normal,
          letterSpacing: l.letterSpacing * u,
          height: l.lineHeight,
          color: fg == null ? color : null,
          foreground: fg,
          shadows: l.shadow && fg == null
              ? [Shadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 1.2 * u, offset: Offset(0.4 * u, 0.5 * u))]
              : null,
        );
    Widget t = Text(text.isEmpty && editing ? 'Texte' : text, textAlign: align, style: style(null));
    if (outline != null && l.strokeWidth > 0) {
      t = Stack(children: [
        Text(text, textAlign: align, style: style(Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = l.strokeWidth * u * 2
          ..strokeJoin = StrokeJoin.round
          ..color = outline)),
        t,
      ]);
    }
    final bg = resolveColor(l.props['bg'] as String?, pal);
    final pad = ((l.props['pad'] as num?)?.toDouble() ?? 0) * u;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: pad),
      decoration: bg == null ? null : BoxDecoration(color: bg, borderRadius: BorderRadius.circular(l.radius * u)),
      alignment: Alignment(l.align == 1 ? 0.0 : (l.align == 2 ? 1.0 : -1.0), valign),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment(l.align == 1 ? 0.0 : (l.align == 2 ? 1.0 : -1.0), valign),
        child: SizedBox(width: math.max(1, l.w * u - 2 * pad), child: t),
      ),
    );
  }

  Widget _image() {
    final l = layer;
    final bytes = l.image == null ? null : doc.images[l.image];
    final circle = l.props['shape'] == 'circle';
    final border = resolveColor(l.stroke, pal);
    Widget child;
    if (bytes == null) {
      if (!editing) return const SizedBox.shrink();
      child = Container(
        color: const Color(0xFFE0E0E0),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.add_photo_alternate_outlined, size: math.max(1.0, math.min(l.w, l.h) * u * 0.3), color: Colors.black45),
            if (l.h * u > 40)
              SizedBox(
                width: math.max(10.0, l.w * u * 0.85),
                child: Text(l.props['hint'] as String? ?? 'Touchez pour ajouter une image',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ),
          ]),
        ),
      );
    } else {
      child = Image.memory(bytes,
          fit: l.fit == 'contain' ? BoxFit.contain : BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true);
    }
    final side = border == null || l.strokeWidth <= 0 ? BorderSide.none : BorderSide(color: border, width: l.strokeWidth * u);
    if (circle) {
      return Container(
        decoration: ShapeDecoration(shape: OvalBorder(side: side)),
        child: ClipOval(child: child),
      );
    }
    return Container(
      foregroundDecoration: BoxDecoration(
        border: side == BorderSide.none ? null : Border.fromBorderSide(side),
        borderRadius: BorderRadius.circular(l.radius * u),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(l.radius * u), child: child),
    );
  }

  Gradient? _gradient() {
    final g = resolveColor(layer.props['gradient'] as String?, pal);
    final a = resolveColor(layer.fill, pal);
    if (g == null || a == null) return null;
    final angle = ((layer.props['gAngle'] as num?)?.toDouble() ?? 90) * math.pi / 180;
    return LinearGradient(
      begin: Alignment(-math.cos(angle), -math.sin(angle)),
      end: Alignment(math.cos(angle), math.sin(angle)),
      colors: [a, g],
    );
  }

  Widget _shape(bool oval) {
    final l = layer;
    final fill = resolveColor(l.fill, pal);
    final stroke = resolveColor(l.stroke, pal);
    final side = stroke == null || l.strokeWidth <= 0 ? BorderSide.none : BorderSide(color: stroke, width: l.strokeWidth * u);
    final gradient = _gradient();
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: gradient == null ? fill : null,
        gradient: gradient,
        shape: oval
            ? OvalBorder(side: side)
            : RoundedRectangleBorder(side: side, borderRadius: BorderRadius.circular(l.radius * u)),
      ),
      child: const SizedBox.expand(),
    );
  }

  Widget _pattern() {
    final l = layer;
    return ClipRRect(
      borderRadius: BorderRadius.circular(l.radius * u),
      child: CustomPaint(
        painter: PatternPainter(
          kind: l.props['kind'] as String? ?? 'kente',
          cell: ((l.props['size'] as num?)?.toDouble() ?? 12) * u,
          background: resolveColor(l.fill, pal),
          c1: resolveColor(l.props['c1'] as String? ?? 'p', pal) ?? pal.primary,
          c2: resolveColor(l.props['c2'] as String? ?? 's', pal) ?? pal.secondary,
          c3: resolveColor(l.props['c3'] as String? ?? 'a', pal) ?? pal.accent,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _icon() {
    final l = layer;
    final ic = studioIcons[l.props['icon'] as String? ?? 'etoile'] ?? Icons.star;
    final bg = resolveColor(l.props['bg'] as String?, pal);
    final size = math.min(l.w, l.h) * u;
    final icon = Icon(ic, size: bg == null ? size : size * 0.6, color: resolveColor(l.fill, pal) ?? Colors.black);
    if (bg == null) return Center(child: icon);
    return Container(
      decoration: BoxDecoration(color: bg, shape: l.props['square'] == true ? BoxShape.rectangle : BoxShape.circle),
      alignment: Alignment.center,
      child: icon,
    );
  }
}

/// Motifs géométriques répétés.
class PatternPainter extends CustomPainter {
  final String kind;
  final double cell;
  final Color? background;
  final Color c1, c2, c3;

  PatternPainter({
    required this.kind,
    required this.cell,
    required this.background,
    required this.c1,
    required this.c2,
    required this.c3,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.max(2.0, cell);
    if (background != null) canvas.drawRect(Offset.zero & size, Paint()..color = background!);
    final p1 = Paint()..color = c1;
    final p2 = Paint()..color = c2;
    final p3 = Paint()..color = c3;
    final cols = (size.width / s).ceil() + 1;
    final rows = (size.height / s).ceil() + 1;
    switch (kind) {
      case 'kente':
        // Blocs tissés : bandes horizontales et verticales en alternance.
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            final o = Offset(c * s, r * s);
            final horiz = (r + c).isEven;
            final base = [p1, p2, p3][(r * 2 + c) % 3];
            canvas.drawRect(o & Size(s, s), base);
            final stripe = Paint()..color = Colors.black.withValues(alpha: 0.8);
            final light = Paint()..color = [p2, p3, p1][(r * 2 + c) % 3].color;
            for (var k = 0; k < 3; k++) {
              final t = s * (0.18 + k * 0.28);
              if (horiz) {
                canvas.drawRect(Rect.fromLTWH(o.dx, o.dy + t, s, s * 0.08), stripe);
                canvas.drawRect(Rect.fromLTWH(o.dx, o.dy + t + s * 0.1, s, s * 0.05), light);
              } else {
                canvas.drawRect(Rect.fromLTWH(o.dx + t, o.dy, s * 0.08, s), stripe);
                canvas.drawRect(Rect.fromLTWH(o.dx + t + s * 0.1, o.dy, s * 0.05, s), light);
              }
            }
          }
        }
      case 'wax':
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            final center = Offset(c * s + (r.isOdd ? s / 2 : 0), r * s);
            canvas.drawCircle(center, s * 0.46, p1);
            canvas.drawCircle(center, s * 0.34, p2);
            canvas.drawCircle(center, s * 0.22, p3);
            canvas.drawCircle(center, s * 0.09, p1);
            canvas.drawCircle(center + Offset(s / 2, s / 2), s * 0.07, p3);
          }
        }
      case 'bogolan':
        _bogolan(canvas, s, cols, rows, p2);
      case 'losanges':
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            final o = Offset(c * s + (r.isOdd ? s / 2 : 0), r * s * 0.6);
            final d = Path()
              ..moveTo(o.dx, o.dy - s * 0.5)
              ..lineTo(o.dx + s * 0.4, o.dy)
              ..lineTo(o.dx, o.dy + s * 0.5)
              ..lineTo(o.dx - s * 0.4, o.dy)
              ..close();
            canvas.drawPath(d, (r + c).isEven ? p1 : p2);
            canvas.drawCircle(o, s * 0.1, p3);
          }
        }
      case 'chevrons':
        _lines(canvas, s, cols, rows, false);
      case 'vagues':
        _lines(canvas, s, cols, rows, true);
      case 'points':
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            canvas.drawCircle(Offset(c * s + (r.isOdd ? s / 2 : 0), r * s), s * 0.18, [p1, p2, p3][(r + c) % 3]);
          }
        }
      case 'rayures':
      default:
        for (var c = 0; c < cols * 3; c++) {
          canvas.drawRect(Rect.fromLTWH(c * s / 3, 0, s / 3 * 0.6, size.height), [p1, p2, p3][c % 3]);
        }
    }
  }

  void _bogolan(Canvas canvas, double s, int cols, int rows, Paint dot) {
    final line = Paint()
      ..color = c1
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.09
      ..strokeCap = StrokeCap.round;
    for (var r = 0; r < rows; r++) {
      final y = r * s;
      if (r.isEven) {
        final path = Path()..moveTo(0, y + s * 0.5);
        for (var c = 0; c < cols * 2; c++) {
          path.lineTo(c * s / 2 + s / 4, y + (c.isEven ? s * 0.2 : s * 0.8));
        }
        canvas.drawPath(path, line);
      } else {
        for (var c = 0; c < cols; c++) {
          final o = Offset(c * s + s / 2, y + s / 2);
          canvas.drawLine(o - Offset(s * 0.18, s * 0.18), o + Offset(s * 0.18, s * 0.18), line);
          canvas.drawLine(o + Offset(s * 0.18, -s * 0.18), o + Offset(-s * 0.18, s * 0.18), line);
          canvas.drawCircle(Offset(c * s, y + s / 2), s * 0.07, dot);
        }
      }
    }
  }

  /// Chevrons ou vagues sur plusieurs lignes de couleurs alternées.
  void _lines(Canvas canvas, double s, int cols, int rows, bool waves) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * (waves ? 0.16 : 0.22)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.miter;
    for (var r = 0; r < rows * 2; r++) {
      pen.color = [c1, c2, c3][r % 3];
      final y = r * s * 0.5;
      final path = Path()..moveTo(-s, y);
      for (var c = -1; c <= cols; c++) {
        if (waves) {
          path.quadraticBezierTo(c * s + s / 4, y - s * 0.25, c * s + s / 2, y);
          path.quadraticBezierTo(c * s + 3 * s / 4, y + s * 0.25, c * s + s, y);
        } else {
          path.lineTo(c * s + s / 2, y + s * 0.35);
          path.lineTo(c * s + s, y);
        }
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(PatternPainter o) =>
      o.kind != kind || o.cell != cell || o.background != background || o.c1 != c1 || o.c2 != c2 || o.c3 != c3;
}

/// Calendrier : un mois (grille) ou l'année entière (12 petits mois).
class CalendarBox extends StatelessWidget {
  final StudioDoc doc;
  final StudioLayer layer;
  final double u;

  const CalendarBox({super.key, required this.doc, required this.layer, required this.u});

  @override
  Widget build(BuildContext context) {
    final p = layer.props;
    final year = (p['year'] as num?)?.toInt() ?? DateTime.now().year;
    final holidays = parseHolidays(doc.holidays);
    if (p['mode'] == 'year') {
      final from = ((p['from'] as num?)?.toInt() ?? 1).clamp(1, 12);
      final count = ((p['count'] as num?)?.toInt() ?? 12).clamp(1, 12);
      final months = [for (var i = 0; i < count; i++) ((from - 1 + i) % 12 + 1, year + (from - 1 + i) ~/ 12)];
      final columns = p['layout'] == 'columns';
      final cols = columns ? count : ((p['cols'] as num?)?.toInt() ?? 3).clamp(1, 12);
      final rows = (count / cols).ceil();
      final gap = ((p['gap'] as num?)?.toDouble() ?? 3) * u;
      return LayoutBuilder(builder: (context, c) {
        final cw = math.max(0.0, (c.maxWidth - gap * (cols - 1)) / cols);
        final ch = math.max(0.0, (c.maxHeight - gap * (rows - 1)) / rows);
        return Stack(children: [
          for (final (i, (m, y)) in months.indexed)
            Positioned(
              left: (i % cols) * (cw + gap),
              top: (i ~/ cols) * (ch + gap),
              width: cw,
              height: ch,
              child: columns
                  ? _MonthColumn(doc: doc, layer: layer, year: y, month: m, index: i, holidays: holidays, u: u)
                  : _Month(doc: doc, layer: layer, year: y, month: m, holidays: holidays, u: u, mini: true, index: i),
            ),
        ]);
      });
    }
    final month = ((p['month'] as num?)?.toInt() ?? 1).clamp(1, 12);
    return _Month(doc: doc, layer: layer, year: year, month: month, holidays: holidays, u: u, mini: false);
  }
}

class _Month extends StatelessWidget {
  final StudioDoc doc;
  final StudioLayer layer;
  final int year;
  final int month;
  final Map<(int, int), String> holidays;
  final double u;
  final bool mini;
  final int index;

  const _Month({
    required this.doc,
    required this.layer,
    required this.year,
    required this.month,
    required this.holidays,
    required this.u,
    required this.mini,
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = layer.props;
    final pal = doc.palette;
    Color? col(String key, String def) => resolveColor(p[key] as String? ?? def, pal);
    final ink = col('ink', 'i') ?? Colors.black;
    final sunday = col('sunday', 'a') ?? Colors.red;
    final headFill = col('headFill', mini ? 'none' : 'p');
    final headText = col('headText', mini ? 'p' : 'w') ?? Colors.white;
    final titleColor = col('titleColor', 'p') ?? ink;
    final cellFill = col('cellFill', 'none');
    final lineColor = col('lines', '#33000000');
    final todayFill = col('holidayFill', 'none');
    final style = p['style'] as String? ?? 'grid';
    final showTitle = p['title'] as bool? ?? true;
    final showLegend = mini ? p['miniLegend'] == true : (p['legend'] as bool? ?? true);
    final mondayFirst = p['mondayFirst'] as bool? ?? true;
    final titleFont = fontFamily(p['titleFont'] as String? ?? layer.font);
    final bodyFont = fontFamily(layer.font);
    final titleUpper = p['titleUpper'] as bool? ?? mini;
    final showYear = p['titleYear'] as bool? ?? false;
    final grid = monthGrid(year, month, mondayFirst: mondayFirst);
    final names = mondayFirst ? dayShortFr : [dayShortFr[6], ...dayShortFr.take(6)];
    final letters = mondayFirst ? dayLetterFr : [dayLetterFr[6], ...dayLetterFr.take(6)];
    final sundayIndex = mondayFirst ? 6 : 0;
    final monthHolidays = holidays.entries.where((e) => e.key.$1 == month).toList()
      ..sort((a, b) => a.key.$2.compareTo(b.key.$2));

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final titleH = showTitle ? h * (mini ? 0.17 : 0.13) : 0.0;
      final legendRows = (math.min(monthHolidays.length, 4) / 2).ceil();
      final double legendH =
          showLegend && monthHolidays.isNotEmpty ? math.min(h * 0.12, legendRows * h * 0.045 + h * 0.01).toDouble() : 0.0;
      final headH = (h - titleH - legendH) * (mini ? 0.14 : 0.09);
      final rowsH = h - titleH - legendH - headH;
      final rowH = rowsH / 6; // toujours 6 lignes : même hauteur pour tous les mois
      final cellW = w / 7;
      final gap = style == 'rounded' || style == 'circles' ? math.min(cellW, rowH) * 0.08 : 0.0;
      final numSize = math.min(rowH * (mini ? 0.62 : 0.42), cellW * (mini ? 0.5 : 0.42));
      final numbered = p['numbered'] as bool? ?? false;
      final titleText = '${numbered ? '${month.toString().padLeft(2, '0')}  ' : ''}${monthNamesFr[month - 1]}${showYear ? ' $year' : ''}';
      final band = monthBandColor(p, pal, index);

      Widget cell(int ci, int day) {
        if (day == 0) return const SizedBox.shrink();
        final key = (month, day);
        final hol = holidays[key];
        final red = ci == sundayIndex || hol != null;
        final fg = red ? sunday : ink;
        final bigCells = !mini && rowH > 14 * u;
        final align = bigCells && style == 'grid' ? Alignment.topLeft : Alignment.center;
        Widget number = Text('$day',
            style: TextStyle(
              fontFamily: bodyFont,
              fontSize: numSize,
              height: 1,
              fontWeight: red || mini ? FontWeight.w700 : FontWeight.w600,
              color: hol != null && todayFill != null ? Colors.white : fg,
            ));
        if (hol != null && todayFill != null) {
          number = Container(
            padding: EdgeInsets.all(numSize * 0.25),
            decoration: BoxDecoration(color: todayFill, shape: BoxShape.circle),
            child: number,
          );
        }
        // Pas de Column ici : le contenu se réduit au lieu de déborder de la case.
        final label = bigCells && hol != null && hol.isNotEmpty && style == 'grid';
        final content = Padding(
          padding: EdgeInsets.all(bigCells ? numSize * 0.25 : 0),
          child: Stack(children: [
            Align(alignment: align, child: FittedBox(fit: BoxFit.scaleDown, child: number)),
            if (label)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Text(hol,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: bodyFont, fontSize: numSize * 0.36, height: 1.05, color: sunday)),
              ),
          ]),
        );
        switch (style) {
          case 'rounded':
            return Container(
              margin: EdgeInsets.all(gap),
              decoration: BoxDecoration(
                color: cellFill ?? ink.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(math.min(cellW, rowH) * 0.18),
              ),
              alignment: Alignment.center,
              child: content,
            );
          case 'circles':
            final d = math.min(cellW, rowH) - 2 * gap;
            return Center(
              child: Container(
                width: d,
                height: d,
                decoration: BoxDecoration(
                  color: cellFill ?? (red ? sunday.withValues(alpha: 0.12) : ink.withValues(alpha: 0.05)),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: FittedBox(fit: BoxFit.scaleDown, child: number),
              ),
            );
          case 'clean':
            return content;
          case 'grid':
          default:
            return Container(
              decoration: BoxDecoration(
                color: cellFill,
                border: lineColor == null || mini ? null : Border.all(color: lineColor, width: math.max(0.5, 0.25 * u)),
              ),
              alignment: align,
              child: content,
            );
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (showTitle)
          SizedBox(
            height: titleH,
            child: Padding(
            padding: EdgeInsets.only(bottom: band == null ? 0 : titleH * 0.08),
            child: Container(
            padding: band == null ? null : EdgeInsets.symmetric(horizontal: titleH * 0.3, vertical: titleH * 0.1),
            decoration: band == null ? null : BoxDecoration(color: band, borderRadius: BorderRadius.circular(titleH * 0.25)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: mini || band != null ? Alignment.center : Alignment.centerLeft,
              child: Text(titleUpper ? titleText.toUpperCase() : titleText,
                  style: TextStyle(
                    fontFamily: titleFont,
                    fontSize: titleH * 0.78,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: mini ? titleH * 0.04 : 0,
                    color: titleColor,
                  )),
            ),
          ),
          ),
          ),
        Container(
          height: headH,
          decoration: BoxDecoration(
            color: headFill,
            borderRadius: style == 'grid' ? null : BorderRadius.circular(headH * 0.3),
          ),
          child: Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(mini || cellW < 14 * u ? letters[i] : names[i],
                      style: TextStyle(
                        fontFamily: bodyFont,
                        fontSize: headH * 0.55,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: i == sundayIndex && headFill == null ? sunday : headText,
                      )),
                ),
              ),
          ]),
        ),
        SizedBox(
          height: rowsH,
          child: Column(children: [
            for (final week in grid)
              SizedBox(
                height: rowH,
                child: Row(children: [
                  for (var i = 0; i < 7; i++) SizedBox(width: cellW, height: rowH, child: cell(i, week[i])),
                ]),
              ),
          ]),
        ),
        if (legendH > 0)
          SizedBox(
            height: legendH,
            child: Padding(
              padding: EdgeInsets.only(top: h * 0.01),
              child: Wrap(spacing: w * 0.04, runSpacing: h * 0.005, children: [
                for (final e in monthHolidays.take(4))
                  Text('${e.key.$2} : ${e.value}',
                      style: TextStyle(fontFamily: bodyFont, fontSize: h * 0.026, color: ink, height: 1.1)),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// Couleurs « arc-en-ciel » pour les bandeaux de mois.
const monthRainbow = <Color>[
  Color(0xFF2E7D32), Color(0xFFF9A825), Color(0xFFEF6C00), Color(0xFFC62828),
  Color(0xFF6A1B9A), Color(0xFF1565C0), Color(0xFF00838F), Color(0xFF558B2F),
  Color(0xFFAD1457), Color(0xFF5D4037), Color(0xFF283593), Color(0xFF00695C),
];

/// Couleur du bandeau d'un mois (fixe, alternée ou arc-en-ciel), ou null.
Color? monthBandColor(Map<String, dynamic> p, StudioPalette pal, int index) {
  if (p['rainbow'] == true) return monthRainbow[index % monthRainbow.length];
  final a = resolveColor(p['titleFill'] as String? ?? 'none', pal);
  if (a == null) return null;
  if (index.isOdd) return resolveColor(p['titleFill2'] as String? ?? 'none', pal) ?? a;
  return a;
}

/// Un mois en colonne : une ligne par jour (lettre, numéro, fête), dimanches en couleur.
class _MonthColumn extends StatelessWidget {
  final StudioDoc doc;
  final StudioLayer layer;
  final int year;
  final int month;
  final int index;
  final Map<(int, int), String> holidays;
  final double u;

  const _MonthColumn({
    required this.doc,
    required this.layer,
    required this.year,
    required this.month,
    required this.index,
    required this.holidays,
    required this.u,
  });

  @override
  Widget build(BuildContext context) {
    final p = layer.props;
    final pal = doc.palette;
    Color? col(String key, String def) => resolveColor(p[key] as String? ?? def, pal);
    final ink = col('ink', 'i') ?? Colors.black;
    final sunday = col('sunday', 'a') ?? Colors.red;
    final band = monthBandColor({...p, 'titleFill': p['titleFill'] ?? 'p'}, pal, index) ?? pal.primary;
    final titleColor = col('titleColor', 'w') ?? Colors.white;
    final sundayFill = col('weekendFill', 'none') ?? sunday.withValues(alpha: 0.18);
    final satFill = col('satFill', 'none');
    final cellFill = col('cellFill', 'w');
    final lineColor = col('lines', '#33000000') ?? Colors.black26;
    final titleFont = fontFamily(p['titleFont'] as String? ?? layer.font);
    final bodyFont = fontFamily(layer.font);
    final numbered = p['numbered'] as bool? ?? false;
    final showYear = p['titleYear'] as bool? ?? false;
    final upper = p['titleUpper'] as bool? ?? true;
    final days = daysInMonth(year, month);
    var title = '${numbered ? '${month.toString().padLeft(2, '0')}  ' : ''}${monthNamesFr[month - 1]}${showYear ? ' $year' : ''}';
    if (upper) title = title.toUpperCase();

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      if (w <= 0 || h <= 0) return const SizedBox.shrink();
      final headH = math.min(h * 0.07, w * 0.4);
      final rowH = (h - headH) / 31;
      final r = math.min(w * 0.08, headH * 0.4);
      final letterW = math.min(rowH * 1.3, w * 0.22);
      final numW = math.min(rowH * 1.7, w * 0.25);
      final fs = rowH * 0.62;
      final line = math.max(0.3, 0.2 * u);

      Widget row(int d) {
        if (d > days) return SizedBox(height: rowH);
        final wd = DateTime.utc(year, month, d).weekday;
        final hol = holidays[(month, d)];
        final red = wd == 7 || hol != null;
        final fill = red ? sundayFill : (wd == 6 ? satFill : null);
        final fg = red ? sunday : ink;
        final style = TextStyle(fontFamily: bodyFont, fontSize: fs, height: 1, color: fg);
        return Container(
          height: rowH,
          decoration: BoxDecoration(
            color: fill,
            border: Border(bottom: BorderSide(color: lineColor, width: line)),
          ),
          child: Row(children: [
            SizedBox(
              width: letterW,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(dayLetterFr[wd - 1], style: style.copyWith(fontWeight: FontWeight.w600))),
            ),
            SizedBox(
              width: numW,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('$d', style: style.copyWith(fontWeight: FontWeight.w800)),
              ),
            ),
            Expanded(
              child: hol == null || hol.isEmpty
                  ? const SizedBox.shrink()
                  : Text(hol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(fontSize: fs * 0.72, fontWeight: FontWeight.w600)),
            ),
          ]),
        );
      }

      return Container(
        decoration: BoxDecoration(color: cellFill, borderRadius: BorderRadius.circular(r)),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          border: Border.all(color: band, width: math.max(0.5, 0.35 * u)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: headH,
            color: band,
            padding: EdgeInsets.symmetric(horizontal: headH * 0.15, vertical: headH * 0.12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title,
                  style: TextStyle(fontFamily: titleFont, fontSize: headH * 0.6, height: 1, fontWeight: FontWeight.w700, color: titleColor)),
            ),
          ),
          for (var d = 1; d <= 31; d++) row(d),
        ]),
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Code-barres EAN-13.

const _eanL = ['0001101', '0011001', '0010011', '0111101', '0100011', '0110001', '0101111', '0111011', '0110111', '0001011'];
const _eanG = ['0100111', '0110011', '0011011', '0100001', '0011101', '0111001', '0000101', '0010001', '0001001', '0010111'];
const _eanR = ['1110010', '1100110', '1101100', '1000010', '1011100', '1001110', '1010000', '1000100', '1001000', '1110100'];
const _eanParity = ['LLLLLL', 'LLGLGG', 'LLGGLG', 'LLGGGL', 'LGLLGG', 'LGGLLG', 'LGGGLL', 'LGLGLG', 'LGLGGL', 'LGGLGL'];

/// Chiffre de contrôle EAN-13 pour 12 chiffres.
int ean13Check(String d12) {
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(d12[i]) * (i.isOdd ? 3 : 1);
  }
  return (10 - sum % 10) % 10;
}

/// Les 13 chiffres complets (contrôle calculé ou corrigé), ou null si la saisie n'est pas valable.
String? ean13Digits(String raw) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length != 12 && d.length != 13) return null;
  final d12 = d.substring(0, 12);
  return '$d12${ean13Check(d12)}';
}

/// Les 95 modules (1 = barre) du code EAN-13.
String ean13Modules(String d13) {
  final b = StringBuffer('101');
  final parity = _eanParity[int.parse(d13[0])];
  for (var i = 1; i <= 6; i++) {
    final n = int.parse(d13[i]);
    b.write(parity[i - 1] == 'L' ? _eanL[n] : _eanG[n]);
  }
  b.write('01010');
  for (var i = 7; i <= 12; i++) {
    b.write(_eanR[int.parse(d13[i])]);
  }
  b.write('101');
  return b.toString();
}

class Ean13Painter extends CustomPainter {
  final String raw;
  final Color color;
  Ean13Painter(this.raw, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final d = ean13Digits(raw);
    final paint = Paint()..color = color;
    if (d == null) {
      final tp = TextPainter(
        text: TextSpan(text: 'Code-barres : 12 ou 13 chiffres', style: TextStyle(color: color, fontSize: size.height * 0.15)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width);
      tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
      return;
    }
    final modules = ean13Modules(d);
    // Marge à gauche pour le premier chiffre (comme sur les vrais codes).
    final unit = size.width / (95 + 11);
    final left = unit * 9;
    final textH = size.height * 0.2;
    for (var i = 0; i < modules.length; i++) {
      if (modules[i] != '1') continue;
      final guard = i < 3 || (i >= 45 && i < 50) || i >= 92;
      final h = size.height - (guard ? textH * 0.5 : textH);
      canvas.drawRect(Rect.fromLTWH(left + i * unit, 0, unit * 1.02, h), paint);
    }
    void txt(String s, double cx) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: TextStyle(color: color, fontSize: textH * 0.9, height: 1, letterSpacing: unit * 1.5)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, size.height - textH));
    }

    txt(d[0], unit * 4);
    txt(d.substring(1, 7), left + unit * 24);
    txt(d.substring(7), left + unit * 70);
  }

  @override
  bool shouldRepaint(Ean13Painter old) => old.raw != raw || old.color != color;
}
