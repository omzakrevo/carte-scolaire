import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

// Studio : éditeur libre de mise en page (calendriers, puis t-shirts, cartes de visite…).
// Toutes les positions et tailles sont en millimètres sur la page réelle.

/// Format de page.
class StudioFormat {
  final String id;
  final String name;
  final double widthMm;
  final double heightMm;
  const StudioFormat(this.id, this.name, this.widthMm, this.heightMm);
}

const studioFormats = <StudioFormat>[
  StudioFormat('a4', 'A4 portrait (21 × 29,7 cm)', 210, 297),
  StudioFormat('a4l', 'A4 paysage (29,7 × 21 cm)', 297, 210),
  StudioFormat('a3', 'A3 portrait (29,7 × 42 cm)', 297, 420),
  StudioFormat('a3l', 'A3 paysage (42 × 29,7 cm)', 420, 297),
  StudioFormat('chevalet', 'Chevalet de bureau (21 × 14,8 cm)', 210, 148),
  StudioFormat('a5', 'A5 portrait (14,8 × 21 cm)', 148, 210),
  StudioFormat('a5l', 'A5 paysage (21 × 14,8 cm)', 210, 148),
  StudioFormat('a6', 'A6 / badge (10,5 × 14,8 cm)', 105, 148),
  StudioFormat('carte', 'Carte de visite (8,5 × 5,5 cm)', 85, 55),
  StudioFormat('carte_v', 'Carte de visite verticale (5,5 × 8,5 cm)', 55, 85),
  StudioFormat('cr80', 'Badge carte (5,4 × 8,6 cm)', 54, 86),
  StudioFormat('carre', 'Carré réseaux sociaux (20 × 20 cm)', 200, 200),
  StudioFormat('story', 'Affiche 4:5 réseaux sociaux (20 × 25 cm)', 200, 250),
  StudioFormat('banniere', 'Banderole (3 × 1 m, échelle 1/2)', 1500, 500),
  StudioFormat('bandeau', 'Bannière large (3:1, 60 × 20 cm)', 600, 200),
  StudioFormat('etiquette', 'Étiquette de produit (20 × 8 cm)', 200, 80),
  StudioFormat('etiquette_c', 'Étiquette carrée (10 × 10 cm)', 100, 100),
  StudioFormat('porte_cle', 'Porte-clés (3,5 × 4,5 cm)', 35, 45),
  StudioFormat('ticket', 'Ticket (20 × 7 cm)', 200, 70),
  StudioFormat('rollup', 'Roll-up / kakémono (85 × 200 cm, échelle 1/4)', 212.5, 500),
  StudioFormat('etole', 'Étole de diplôme (2 bandes, 12 × 80 cm)', 300, 850),
  StudioFormat('eventail', 'Éventail (24 × 26 cm)', 240, 260),
  StudioFormat('mug', 'Mug (tour complet 20 × 8,5 cm)', 200, 85),
  StudioFormat('tote', 'Sac tote bag (zone 28 × 32 cm)', 280, 320),
  StudioFormat('casquette', 'Casquette (devant 10 × 6 cm)', 100, 60),
  // Vêtements : la page est le vêtement à plat, en taille réelle (taille M).
  StudioFormat('vetement', 'Vêtement à plat (taille M, échelle réelle)', 900, 840),
];

/// Formats proposés pour une page libre (pas le vêtement, réservé aux modèles de vêtements).
List<StudioFormat> get pageFormats => studioFormats.where((f) => f.id != 'vetement').toList();

StudioFormat formatById(String id) => studioFormats.firstWhere((f) => f.id == id, orElse: () => studioFormats.first);

/// Couleurs du document. Les calques peuvent pointer vers ces couleurs (« p », « s »…) :
/// changer la palette recolore tout le document d'un coup.
class StudioPalette {
  final String name;
  Color primary;
  Color secondary;
  Color accent;
  Color ink;
  Color paper;

  StudioPalette({
    this.name = '',
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.ink,
    required this.paper,
  });

  StudioPalette copy() =>
      StudioPalette(name: name, primary: primary, secondary: secondary, accent: accent, ink: ink, paper: paper);

  Map<String, dynamic> toJson() => {
        'name': name,
        'p': colorToHex(primary),
        's': colorToHex(secondary),
        'a': colorToHex(accent),
        'i': colorToHex(ink),
        'w': colorToHex(paper),
      };

  factory StudioPalette.fromJson(Map<String, dynamic> j) => StudioPalette(
        name: j['name'] as String? ?? '',
        primary: hexToColor(j['p'] as String?) ?? const Color(0xFF0B6B3A),
        secondary: hexToColor(j['s'] as String?) ?? const Color(0xFFE8B400),
        accent: hexToColor(j['a'] as String?) ?? const Color(0xFFC62828),
        ink: hexToColor(j['i'] as String?) ?? const Color(0xFF1A1A1A),
        paper: hexToColor(j['w'] as String?) ?? Colors.white,
      );
}

/// Palettes prêtes à l'emploi, inspirées des couleurs courantes en Afrique de l'Ouest.
final studioPalettes = <StudioPalette>[
  StudioPalette(name: 'Faso', primary: const Color(0xFF0B6B3A), secondary: const Color(0xFFE8B400), accent: const Color(0xFFC62828), ink: const Color(0xFF1A1A1A), paper: Colors.white),
  StudioPalette(name: 'Kente', primary: const Color(0xFFE0A100), secondary: const Color(0xFF1B7F3B), accent: const Color(0xFFB71C1C), ink: const Color(0xFF111111), paper: const Color(0xFFFFFBF2)),
  StudioPalette(name: 'Terre', primary: const Color(0xFF8D4A24), secondary: const Color(0xFFD9A066), accent: const Color(0xFF3E2723), ink: const Color(0xFF2B1B12), paper: const Color(0xFFFBF3E8)),
  StudioPalette(name: 'Bleu pro', primary: const Color(0xFF0D3B66), secondary: const Color(0xFF1E88E5), accent: const Color(0xFFF4A300), ink: const Color(0xFF0F172A), paper: Colors.white),
  StudioPalette(name: 'Saveurs', primary: const Color(0xFFD84315), secondary: const Color(0xFFFFB300), accent: const Color(0xFF2E7D32), ink: const Color(0xFF231F20), paper: const Color(0xFFFFF8F0)),
  StudioPalette(name: 'Wax rose', primary: const Color(0xFFC2185B), secondary: const Color(0xFFFF8F00), accent: const Color(0xFF00897B), ink: const Color(0xFF1A1A1A), paper: Colors.white),
  StudioPalette(name: 'Nuit', primary: const Color(0xFF111827), secondary: const Color(0xFFD4AF37), accent: const Color(0xFF9CA3AF), ink: const Color(0xFF111827), paper: Colors.white),
  StudioPalette(name: 'Lagune', primary: const Color(0xFF00695C), secondary: const Color(0xFF26C6DA), accent: const Color(0xFFFF7043), ink: const Color(0xFF102A27), paper: Colors.white),
  StudioPalette(name: 'Violet', primary: const Color(0xFF4A148C), secondary: const Color(0xFFAB47BC), accent: const Color(0xFFFFC107), ink: const Color(0xFF1A1A1A), paper: Colors.white),
  StudioPalette(name: 'Sahel', primary: const Color(0xFFB45309), secondary: const Color(0xFF15803D), accent: const Color(0xFF1D4ED8), ink: const Color(0xFF1C1917), paper: const Color(0xFFFFFDF7)),
  StudioPalette(name: 'Santé', primary: const Color(0xFF1E3A8A), secondary: const Color(0xFF2E9E48), accent: const Color(0xFFD32F2F), ink: const Color(0xFF0F172A), paper: Colors.white),
  StudioPalette(name: 'Agence', primary: const Color(0xFF2E2A7A), secondary: const Color(0xFFF28C00), accent: const Color(0xFFD32F2F), ink: const Color(0xFF1F1F2E), paper: Colors.white),
  StudioPalette(name: 'Ciel', primary: const Color(0xFF1565C0), secondary: const Color(0xFF4FC3F7), accent: const Color(0xFFE53935), ink: const Color(0xFF0F172A), paper: Colors.white),
  StudioPalette(name: 'Vert pharma', primary: const Color(0xFF138A3D), secondary: const Color(0xFFE65100), accent: const Color(0xFFD84315), ink: const Color(0xFF14261A), paper: Colors.white),
];

String colorToHex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

Color? hexToColor(String? s) {
  if (s == null) return null;
  var h = s.replaceAll('#', '').trim();
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(v);
}

/// Références de couleur : « p » primaire, « s » secondaire, « a » accent, « i » encre, « w » papier,
/// « none » transparent, ou une couleur fixe « #AARRGGBB ».
const colorSlots = ['p', 's', 'a', 'i', 'w'];
const colorSlotNames = {'p': 'Principale', 's': 'Secondaire', 'a': 'Accent', 'i': 'Texte', 'w': 'Papier'};

Color? resolveColor(String? ref, StudioPalette pal) {
  switch (ref) {
    case null:
    case '':
    case 'none':
      return null;
    case 'p':
      return pal.primary;
    case 's':
      return pal.secondary;
    case 'a':
      return pal.accent;
    case 'i':
      return pal.ink;
    case 'w':
      return pal.paper;
  }
  return hexToColor(ref);
}

/// Types de calque.
class LayerType {
  static const text = 'text';
  static const image = 'image';
  static const rect = 'rect';
  static const ellipse = 'ellipse';
  static const pattern = 'pattern';
  static const calendar = 'calendar';
  static const icon = 'icon';
  static const garment = 'garment';
  static const qr = 'qr';
  static const barcode = 'barcode';
  static const all = [text, image, rect, ellipse, pattern, calendar, icon, garment, qr, barcode];
}

const layerTypeNames = {
  LayerType.qr: 'QR code',
  LayerType.barcode: 'Code-barres',
  LayerType.text: 'Texte',
  LayerType.image: 'Image',
  LayerType.rect: 'Rectangle',
  LayerType.ellipse: 'Cercle',
  LayerType.pattern: 'Motif',
  LayerType.calendar: 'Calendrier',
  LayerType.icon: 'Icône',
  LayerType.garment: 'Vêtement',
};

int _seq = 0;
String newLayerId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_seq++ % 1000).toRadixString(36)}${math.Random().nextInt(1 << 20).toRadixString(36)}';

/// Un élément posé sur la page.
class StudioLayer {
  String id;
  String type;
  double x, y, w, h; // mm
  double rotation; // degrés
  double opacity;
  String fill; // référence de couleur
  String stroke;
  double strokeWidth; // mm
  double radius; // mm (coins arrondis)

  // Texte
  String text;
  String font;
  double fontSize; // mm (hauteur du corps)
  bool bold;
  bool italic;
  int align; // 0 gauche, 1 centre, 2 droite
  double letterSpacing; // mm
  double lineHeight;
  bool upper;
  bool shadow;

  // Image : clé dans StudioDoc.images
  String? image;
  String fit; // cover, contain

  /// Réglages propres au type (calendrier : mois, année… ; motif : sorte ; icône : nom).
  Map<String, dynamic> props;

  /// Calques reliés entre les pages (même étiquette) : modifier l'un modifie les autres.
  String? tag;
  bool locked;

  StudioLayer({
    String? id,
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.rotation = 0,
    this.opacity = 1,
    this.fill = 'none',
    this.stroke = 'none',
    this.strokeWidth = 0,
    this.radius = 0,
    this.text = '',
    this.font = 'Poppins',
    this.fontSize = 6,
    this.bold = false,
    this.italic = false,
    this.align = 0,
    this.letterSpacing = 0,
    this.lineHeight = 1.15,
    this.upper = false,
    this.shadow = false,
    this.image,
    this.fit = 'cover',
    Map<String, dynamic>? props,
    this.tag,
    this.locked = false,
  })  : id = id ?? newLayerId(),
        props = props ?? <String, dynamic>{};

  bool get isText => type == LayerType.text;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        if (rotation != 0) 'rot': rotation,
        if (opacity != 1) 'op': opacity,
        'fill': fill,
        if (stroke != 'none') 'stroke': stroke,
        if (strokeWidth != 0) 'sw': strokeWidth,
        if (radius != 0) 'r': radius,
        if (text.isNotEmpty) 'text': text,
        'font': font,
        'fs': fontSize,
        if (bold) 'b': true,
        if (italic) 'it': true,
        if (align != 0) 'al': align,
        if (letterSpacing != 0) 'ls': letterSpacing,
        if (lineHeight != 1.15) 'lh': lineHeight,
        if (upper) 'up': true,
        if (shadow) 'sh': true,
        if (image != null) 'img': image,
        if (fit != 'cover') 'fit': fit,
        if (props.isNotEmpty) 'props': props,
        if (tag != null) 'tag': tag,
        if (locked) 'lock': true,
      };

  factory StudioLayer.fromJson(Map<String, dynamic> j) => StudioLayer(
        id: j['id'] as String?,
        type: j['type'] as String? ?? LayerType.text,
        x: _d(j['x']),
        y: _d(j['y']),
        w: _d(j['w'], 20),
        h: _d(j['h'], 10),
        rotation: _d(j['rot']),
        opacity: _d(j['op'], 1),
        fill: j['fill'] as String? ?? 'none',
        stroke: j['stroke'] as String? ?? 'none',
        strokeWidth: _d(j['sw']),
        radius: _d(j['r']),
        text: j['text'] as String? ?? '',
        font: j['font'] as String? ?? 'Poppins',
        fontSize: _d(j['fs'], 6),
        bold: j['b'] == true,
        italic: j['it'] == true,
        align: (j['al'] as num?)?.toInt() ?? 0,
        letterSpacing: _d(j['ls']),
        lineHeight: _d(j['lh'], 1.15),
        upper: j['up'] == true,
        shadow: j['sh'] == true,
        image: j['img'] as String?,
        fit: j['fit'] as String? ?? 'cover',
        props: (j['props'] as Map?)?.cast<String, dynamic>(),
        tag: j['tag'] as String?,
        locked: j['lock'] == true,
      );

  StudioLayer clone({bool newId = true}) {
    final c = StudioLayer.fromJson(jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>);
    if (newId) c.id = newLayerId();
    return c;
  }

  /// Recopie l'apparence d'un calque relié, en gardant ce qui est propre à la page
  /// (identifiant, et le mois pour un calendrier).
  void copyLinkedFrom(StudioLayer o) {
    final keepMonth = props['month'];
    final keepYear = props['year'];
    final keepSide = props['side'];
    final keepFrom = props['from'];
    final j = o.toJson();
    final c = StudioLayer.fromJson(jsonDecode(jsonEncode(j)) as Map<String, dynamic>);
    x = c.x;
    y = c.y;
    w = c.w;
    h = c.h;
    rotation = c.rotation;
    opacity = c.opacity;
    fill = c.fill;
    stroke = c.stroke;
    strokeWidth = c.strokeWidth;
    radius = c.radius;
    font = c.font;
    fontSize = c.fontSize;
    bold = c.bold;
    italic = c.italic;
    align = c.align;
    letterSpacing = c.letterSpacing;
    lineHeight = c.lineHeight;
    upper = c.upper;
    shadow = c.shadow;
    fit = c.fit;
    locked = c.locked;
    props = c.props;
    if (keepMonth != null) props['month'] = keepMonth;
    if (keepYear != null) props['year'] = keepYear;
    if (keepSide != null) props['side'] = keepSide;
    if (keepFrom != null) props['from'] = keepFrom;
    if (type == LayerType.garment) {
      // Le vêtement garde sa place sur chaque page (devant, dos).
      return;
    }
    if (type != LayerType.calendar) {
      text = c.text;
      image = c.image;
    }
  }
}

double _d(Object? v, [double def = 0]) => (v as num?)?.toDouble() ?? def;

/// Une page du document.
class StudioPage {
  String background; // référence de couleur
  String? backgroundImage; // clé dans StudioDoc.images
  String name;
  List<StudioLayer> layers;

  StudioPage({this.background = 'w', this.backgroundImage, this.name = '', List<StudioLayer>? layers})
      : layers = layers ?? [];

  Map<String, dynamic> toJson() => {
        'bg': background,
        if (backgroundImage != null) 'bgImg': backgroundImage,
        if (name.isNotEmpty) 'name': name,
        'layers': [for (final l in layers) l.toJson()],
      };

  factory StudioPage.fromJson(Map<String, dynamic> j) => StudioPage(
        background: j['bg'] as String? ?? 'w',
        backgroundImage: j['bgImg'] as String?,
        name: j['name'] as String? ?? '',
        layers: [
          for (final l in (j['layers'] as List? ?? const [])) StudioLayer.fromJson((l as Map).cast<String, dynamic>()),
        ],
      );

  StudioPage clone() => StudioPage.fromJson(jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>)
    ..layers.forEach((l) => l.id = newLayerId());
}

/// Un document du Studio (un calendrier complet, un t-shirt…).
class StudioDoc {
  String id;
  String name;
  String kind; // calendar, …
  String template;
  String format;
  double widthMm;
  double heightMm;
  StudioPalette palette;
  List<StudioPage> pages;

  /// Images du document (JPEG/PNG), partagées entre les pages.
  Map<String, Uint8List> images;

  /// Jours fériés et événements : « JJ/MM Libellé », un par ligne.
  String holidays;

  /// Calques reliés entre les pages.
  bool linked;
  DateTime updated;

  /// Réglages propres au type de document (vêtement : liste des joueurs…).
  Map<String, dynamic> meta;

  StudioDoc({
    required this.id,
    required this.name,
    this.kind = 'calendar',
    this.template = '',
    required this.format,
    required this.widthMm,
    required this.heightMm,
    required this.palette,
    List<StudioPage>? pages,
    Map<String, Uint8List>? images,
    this.holidays = '',
    this.linked = true,
    DateTime? updated,
    Map<String, dynamic>? meta,
  })  : meta = meta ?? <String, dynamic>{},
        pages = pages ?? [],
        images = images ?? {},
        updated = updated ?? DateTime.now();

  factory StudioDoc.blank(StudioFormat f, {String name = 'Nouveau document', StudioPalette? palette}) => StudioDoc(
        id: newLayerId(),
        name: name,
        kind: 'free',
        format: f.id,
        widthMm: f.widthMm,
        heightMm: f.heightMm,
        palette: (palette ?? studioPalettes.first).copy(),
        pages: [StudioPage()],
      );

  String addImage(Uint8List bytes) {
    // Même image déjà présente : on la réutilise.
    for (final e in images.entries) {
      if (e.value.length == bytes.length && _same(e.value, bytes)) return e.key;
    }
    final k = newLayerId();
    images[k] = bytes;
    return k;
  }

  static bool _same(Uint8List a, Uint8List b) {
    for (var i = 0; i < a.length; i += math.max(1, a.length ~/ 64)) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Supprime les images qui ne servent plus.
  void pruneImages() {
    final used = <String>{
      for (final p in pages) ...[
        if (p.backgroundImage != null) p.backgroundImage!,
        for (final l in p.layers)
          if (l.image != null) l.image!,
      ],
    };
    images.removeWhere((k, _) => !used.contains(k));
  }

  /// Applique une modification d'un calque relié à ses jumeaux des autres pages.
  void propagate(StudioLayer src) {
    if (!linked || src.tag == null) return;
    for (final p in pages) {
      for (final l in p.layers) {
        if (l.id != src.id && l.tag == src.tag && l.type == src.type) l.copyLinkedFrom(src);
      }
    }
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'id': id,
        'name': name,
        'kind': kind,
        'template': template,
        'format': format,
        'wMm': widthMm,
        'hMm': heightMm,
        'palette': palette.toJson(),
        'pages': [for (final p in pages) p.toJson()],
        'images': {for (final e in images.entries) e.key: base64Encode(e.value)},
        'holidays': holidays,
        'linked': linked,
        'updated': updated.toIso8601String(),
        if (meta.isNotEmpty) 'meta': meta,
      };

  factory StudioDoc.fromJson(Map<String, dynamic> j) {
    final f = formatById(j['format'] as String? ?? 'a4');
    return StudioDoc(
      id: j['id'] as String? ?? newLayerId(),
      name: j['name'] as String? ?? 'Document',
      kind: j['kind'] as String? ?? 'calendar',
      template: j['template'] as String? ?? '',
      format: f.id,
      widthMm: _d(j['wMm'], f.widthMm),
      heightMm: _d(j['hMm'], f.heightMm),
      palette: StudioPalette.fromJson(((j['palette'] as Map?) ?? const {}).cast<String, dynamic>()),
      pages: [
        for (final p in (j['pages'] as List? ?? const [])) StudioPage.fromJson((p as Map).cast<String, dynamic>()),
      ],
      images: {
        for (final e in ((j['images'] as Map?) ?? const {}).entries) e.key as String: base64Decode(e.value as String),
      },
      holidays: j['holidays'] as String? ?? '',
      linked: j['linked'] as bool? ?? true,
      updated: DateTime.tryParse(j['updated'] as String? ?? ''),
      meta: (j['meta'] as Map?)?.cast<String, dynamic>(),
    );
  }

  StudioDoc clone() => StudioDoc.fromJson(jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>);
}
