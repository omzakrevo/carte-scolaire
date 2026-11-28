import 'dart:typed_data';

import 'garments.dart';
import 'studio_models.dart';

// Modèles de vêtements : deux pages (devant, dos) avec le vêtement, le logo,
// les textes, et pour les maillots le nom et le numéro du joueur.

class ApparelSeed {
  String org;
  String slogan;
  String phone;
  String playerName;
  String playerNumber;
  Uint8List? logo;
  StudioPalette? palette;

  ApparelSeed({
    this.org = '',
    this.slogan = '',
    this.phone = '',
    this.playerName = 'KABORÉ',
    this.playerNumber = '10',
    this.logo,
    this.palette,
  });
}

class ApparelTemplate {
  final String id;
  final String name;
  final String category; // sport, entreprise, restaurant, transport, evenement, boutique, eglise
  final String palette;
  final String kind;
  final List<StudioLayer> Function(ApparelSeed s, bool back) layers;

  const ApparelTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.palette,
    required this.kind,
    required this.layers,
  });

  String get kindName => garmentKinds[kind] ?? kind;

  StudioDoc build(ApparelSeed s) {
    final f = formatById('vetement');
    final pal = (s.palette ?? studioPalettes.firstWhere((p) => p.name == palette, orElse: () => studioPalettes.first)).copy();
    final doc = StudioDoc(
      id: newLayerId(),
      name: '$name${s.org.isEmpty ? '' : ' – ${s.org}'}',
      kind: 'apparel',
      template: id,
      format: f.id,
      widthMm: f.widthMm,
      heightMm: f.heightMm,
      palette: pal,
      holidays: '',
      meta: {'players': '', 'size': 'M'},
      pages: [
        StudioPage(name: 'Devant', background: '#FFECEFF1', layers: layers(s, false)),
        StudioPage(name: 'Dos', background: '#FFECEFF1', layers: layers(s, true)),
      ],
    );
    final logo = s.logo == null ? null : doc.addImage(s.logo!);
    for (final p in doc.pages) {
      if (logo == null) {
        p.layers.removeWhere((l) => l.type == LayerType.image && (l.tag ?? '').contains('logo'));
      } else {
        for (final l in p.layers) {
          if (l.type == LayerType.image && (l.tag ?? '').contains('logo')) l.image = logo;
        }
      }
    }
    return doc;
  }
}

const apparelCategories = {
  'tous': 'Tous',
  'sport': 'Maillots de sport',
  'entreprise': 'Entreprises',
  'restaurant': 'Restaurants',
  'transport': 'Transport',
  'boutique': 'Boutiques',
  'evenement': 'Événements',
  'eglise': 'Églises / associations',
};

// ---------------------------------------------------------------------------
// Fabriques.

const _c = garmentPageW / 2;

StudioLayer _txt(String text, double cx, double y, double w, double h,
        {String font = 'Poppins',
        double size = 30,
        String color = 'i',
        String stroke = 'none',
        double strokeWidth = 0,
        bool upper = false,
        bool bold = false,
        String? role,
        String? tag,
        double spacing = 0,
        int align = 1}) =>
    StudioLayer(
      type: LayerType.text,
      x: cx - w / 2,
      y: y,
      w: w,
      h: h,
      text: text,
      font: font,
      fontSize: size,
      fill: color,
      stroke: stroke,
      strokeWidth: strokeWidth,
      upper: upper,
      bold: bold,
      align: align,
      letterSpacing: spacing,
      tag: tag,
      props: {if (role != null) 'role': role},
    );

StudioLayer _logo(double cx, double cy, double size, {String tag = 'logo'}) => StudioLayer(
      type: LayerType.image,
      x: cx - size / 2,
      y: cy - size / 2,
      w: size,
      h: size,
      fit: 'contain',
      tag: tag,
      props: {'hint': 'Logo'},
    );

/// Numéro et nom du joueur au dos (style maillot).
List<StudioLayer> _playerBack(ApparelSeed s, {String font = 'Graduate', String color = 'w', String stroke = 'i', double y = 150}) => [
      _txt(s.playerName, _c, y, 440, 80, font: font, size: 75, color: color, stroke: stroke, strokeWidth: 1.2, upper: true, role: 'name', spacing: 3),
      _txt(s.playerNumber, _c, y + 85, 340, 290, font: font, size: 300, color: color, stroke: stroke, strokeWidth: 2.5, role: 'number'),
    ];

/// Petit numéro sur la poitrine.
StudioLayer _chestNumber(ApparelSeed s, {String font = 'Graduate', String color = 'w', String stroke = 'i'}) =>
    _txt(s.playerNumber, _c, 270, 120, 110, font: font, size: 100, color: color, stroke: stroke, strokeWidth: 1.2, role: 'number');

String _org(ApparelSeed s) => s.org.isEmpty ? 'VOTRE NOM' : s.org;

final apparelTemplates = <ApparelTemplate>[
  // --- Maillots de football ---
  ApparelTemplate(
    id: 'foot_etalons',
    name: 'Étalons',
    category: 'sport',
    palette: 'Faso',
    kind: 'maillot',
    layers: (s, back) => [
      newGarmentLayer(kind: 'maillot', back: back, body: 'a', sleeves: 'p', collar: 's', trim: 's', design: 'echarpe', d1: 'p', d2: 's'),
      if (!back) ...[
        _logo(_c + 120, 205, 85),
        _txt(_org(s), _c, 440, 420, 60, font: 'BebasNeue', size: 55, color: 'w', upper: true, tag: 'sponsor'),
        _chestNumber(s, color: 's', stroke: 'i'),
      ] else
        ..._playerBack(s, color: 's', stroke: 'i'),
    ],
  ),
  ApparelTemplate(
    id: 'foot_rayures',
    name: 'Rayures classiques',
    category: 'sport',
    palette: 'Bleu pro',
    kind: 'maillot',
    layers: (s, back) => [
      newGarmentLayer(kind: 'maillot', back: back, body: 'w', sleeves: 'p', collar: 'p', trim: 'w', design: 'rayures_v', d1: 'p', d2: 's'),
      if (!back) ...[
        _logo(_c + 120, 205, 85),
        _txt(_org(s), _c, 430, 420, 70, font: 'Anton', size: 60, color: 'a', stroke: 'w', strokeWidth: 1.5, upper: true, tag: 'sponsor'),
      ] else
        ..._playerBack(s, font: 'SquadaOne', color: 'a', stroke: 'w'),
    ],
  ),
  ApparelTemplate(
    id: 'foot_degrade',
    name: 'Dégradé Feu',
    category: 'sport',
    palette: 'Saveurs',
    kind: 'maillot',
    layers: (s, back) => [
      newGarmentLayer(kind: 'maillot', back: back, body: 's', sleeves: 'p', collar: 'i', trim: 'i', design: 'degrade', d1: 'p', d2: 'i'),
      if (!back) ...[
        _logo(_c - 120, 205, 85),
        _txt(_org(s), _c, 420, 440, 70, font: 'RacingSansOne', size: 60, color: 'w', upper: true, tag: 'sponsor'),
        _chestNumber(s, font: 'ChakraPetch'),
      ] else
        ..._playerBack(s, font: 'ChakraPetch'),
    ],
  ),
  ApparelTemplate(
    id: 'foot_kente',
    name: 'Kente Pride',
    category: 'sport',
    palette: 'Kente',
    kind: 'maillot',
    layers: (s, back) => [
      newGarmentLayer(kind: 'maillot', back: back, body: 'i', sleeves: 'p', collar: 'p', trim: 'p', design: 'kente', d1: 'p', d2: 's'),
      if (!back) ...[
        _logo(_c, 215, 95),
        _txt(_org(s), _c, 430, 400, 60, font: 'BowlbyOneSC', size: 50, color: 'p', upper: true, tag: 'sponsor'),
      ] else
        ..._playerBack(s, font: 'BowlbyOneSC', color: 'p', stroke: 'w'),
    ],
  ),
  ApparelTemplate(
    id: 'foot_eclair',
    name: 'Éclair',
    category: 'sport',
    palette: 'Violet',
    kind: 'maillot_col',
    layers: (s, back) => [
      newGarmentLayer(kind: 'maillot_col', back: back, body: 'p', sleeves: 'p', collar: 's', trim: 's', design: 'eclair', d1: 's', d2: 'a'),
      if (!back) ...[
        _logo(_c + 120, 215, 85),
        _txt(_org(s), _c, 470, 420, 60, font: 'Audiowide', size: 50, color: 'w', upper: true, tag: 'sponsor'),
      ] else
        ..._playerBack(s, font: 'Audiowide', color: 'w', stroke: 'p', y: 170),
    ],
  ),
  ApparelTemplate(
    id: 'basket_pro',
    name: 'Basket',
    category: 'sport',
    palette: 'Nuit',
    kind: 'basket',
    layers: (s, back) => [
      newGarmentLayer(kind: 'basket', back: back, body: 'p', collar: 's', trim: 's', design: 'flancs', d1: 's', d2: 'w'),
      if (!back) ...[
        _txt(_org(s), _c, 220, 380, 70, font: 'Bangers', size: 65, color: 's', stroke: 'w', strokeWidth: 1, upper: true, tag: 'sponsor', spacing: 2),
        _txt(s.playerNumber, _c, 300, 260, 220, font: 'Bangers', size: 220, color: 'w', stroke: 's', strokeWidth: 2, role: 'number'),
      ] else
        ..._playerBack(s, font: 'Bangers', color: 'w', stroke: 's', y: 190),
    ],
  ),

  // --- Polos ---
  ApparelTemplate(
    id: 'polo_pro',
    name: 'Polo Entreprise',
    category: 'entreprise',
    palette: 'Bleu pro',
    kind: 'polo',
    layers: (s, back) => [
      newGarmentLayer(kind: 'polo', back: back, body: 'p', collar: 'w', trim: 'w'),
      if (!back) ...[
        _logo(_c + 130, 225, 80),
        _txt(_org(s), _c + 130, 275, 170, 30, size: 18, color: 'w', bold: true, upper: true, tag: 'org_chest'),
      ] else ...[
        _logo(_c, 200, 110, tag: 'logo_back'),
        _txt(_org(s), _c, 270, 460, 60, font: 'Poppins', size: 45, color: 'w', bold: true, upper: true, tag: 'org'),
        _txt(s.slogan.isEmpty ? 'Votre slogan' : s.slogan, _c, 335, 440, 40, size: 24, color: 's', tag: 'slogan'),
      ],
    ],
  ),
  ApparelTemplate(
    id: 'polo_resto',
    name: 'Polo Service',
    category: 'restaurant',
    palette: 'Saveurs',
    kind: 'polo',
    layers: (s, back) => [
      newGarmentLayer(kind: 'polo', back: back, body: 'i', collar: 'p', trim: 'p', design: 'bande', d1: 'p', d2: 's'),
      if (!back) ...[
        _logo(_c - 130, 225, 80),
        _txt(_org(s), _c - 130, 275, 170, 30, font: 'Pacifico', size: 20, color: 's', tag: 'org_chest'),
      ] else ...[
        _txt(_org(s), _c, 150, 460, 70, font: 'Pacifico', size: 55, color: 's', tag: 'org'),
        _txt('SERVICE', _c, 285, 420, 90, font: 'BebasNeue', size: 90, color: 'w', spacing: 6, tag: 'role'),
        _txt(s.phone, _c, 420, 400, 40, size: 28, color: 's', bold: true, tag: 'phone'),
      ],
    ],
  ),
  ApparelTemplate(
    id: 'polo_transport',
    name: 'Polo Transport',
    category: 'transport',
    palette: 'Lagune',
    kind: 'polo',
    layers: (s, back) => [
      newGarmentLayer(kind: 'polo', back: back, body: 'w', sleeves: 'p', collar: 'p', trim: 'a', design: 'epaules', d1: 'p', d2: 'a'),
      if (!back) ...[
        _logo(_c + 130, 250, 80),
        _txt(_org(s), _c + 130, 298, 170, 30, size: 16, color: 'p', bold: true, upper: true, tag: 'org_chest'),
      ] else ...[
        _logo(_c, 250, 120, tag: 'logo_back'),
        _txt(_org(s), _c, 325, 480, 70, font: 'Anton', size: 60, color: 'p', upper: true, tag: 'org'),
        _txt(s.phone, _c, 400, 400, 40, size: 30, color: 'a', bold: true, tag: 'phone'),
      ],
    ],
  ),

  // --- T-shirts ---
  ApparelTemplate(
    id: 'tshirt_event',
    name: 'Événement',
    category: 'evenement',
    palette: 'Faso',
    kind: 'tshirt',
    layers: (s, back) => [
      newGarmentLayer(kind: 'tshirt', back: back, body: 'w', collar: 'p', trim: 'p', design: 'uni'),
      if (!back) ...[
        _logo(_c, 230, 120),
        _txt(_org(s), _c, 310, 440, 110, font: 'Anton', size: 90, color: 'p', upper: true, tag: 'title'),
        _txt('ÉDITION 2027', _c, 425, 380, 50, font: 'BebasNeue', size: 45, color: 'a', spacing: 4, tag: 'subtitle'),
      ] else ...[
        _txt(s.slogan.isEmpty ? 'Ensemble, on avance !' : s.slogan, _c, 170, 460, 120, font: 'KaushanScript', size: 60, color: 'p', tag: 'slogan'),
        _txt('STAFF', _c, 320, 380, 120, font: 'Staatliches', size: 120, color: 'a', spacing: 8, tag: 'role'),
      ],
    ],
  ),
  ApparelTemplate(
    id: 'tshirt_wax',
    name: 'Wax',
    category: 'boutique',
    palette: 'Wax rose',
    kind: 'tshirt',
    layers: (s, back) => [
      newGarmentLayer(kind: 'tshirt', back: back, body: 'w', sleeves: 'p', collar: 'p', trim: 's', design: 'wax', d1: 'p', d2: 's'),
      if (!back) ...[
        _logo(_c, 240, 120),
        _txt(_org(s), _c, 320, 440, 90, font: 'Lobster', size: 70, color: 'p', tag: 'title'),
      ] else
        _txt(s.slogan.isEmpty ? 'Fier d\'être Africain' : s.slogan, _c, 200, 460, 100, font: 'Lobster', size: 60, color: 'p', tag: 'slogan'),
    ],
  ),
  ApparelTemplate(
    id: 'tshirt_eglise',
    name: 'Foi et Unité',
    category: 'eglise',
    palette: 'Violet',
    kind: 'tshirt_v',
    layers: (s, back) => [
      newGarmentLayer(kind: 'tshirt_v', back: back, body: 'w', collar: 'p', trim: 'p', design: 'chevron', d1: 'p', d2: 's'),
      if (!back) ...[
        _txt(_org(s), _c, 460, 460, 80, font: 'DMSerifDisplay', size: 55, color: 'p', tag: 'title'),
        _txt(s.slogan.isEmpty ? '« Unis dans la foi »' : s.slogan, _c, 545, 440, 50, font: 'GreatVibes', size: 45, color: 's', tag: 'slogan'),
      ] else ...[
        _logo(_c, 230, 130, tag: 'logo_back'),
        _txt(_org(s), _c, 320, 460, 70, font: 'DMSerifDisplay', size: 50, color: 'p', tag: 'org'),
      ],
    ],
  ),
  ApparelTemplate(
    id: 'tshirt_boutique',
    name: 'Boutique Pop',
    category: 'boutique',
    palette: 'Lagune',
    kind: 'tshirt',
    layers: (s, back) => [
      newGarmentLayer(kind: 'tshirt', back: back, body: 'p', collar: 's', trim: 's', design: 'points', d1: 's', d2: 'a'),
      if (!back) ...[
        _logo(_c, 250, 140),
        _txt(_org(s), _c, 340, 460, 90, font: 'Righteous', size: 75, color: 'w', upper: true, tag: 'title'),
      ] else ...[
        _txt(s.phone.isEmpty ? '+226 00 00 00 00' : s.phone, _c, 180, 420, 60, font: 'Righteous', size: 45, color: 'w', tag: 'phone'),
        _txt(_org(s), _c, 250, 460, 80, font: 'Righteous', size: 60, color: 's', upper: true, tag: 'org'),
      ],
    ],
  ),
  ApparelTemplate(
    id: 'tshirt_bogolan',
    name: 'Bogolan Terroir',
    category: 'restaurant',
    palette: 'Terre',
    kind: 'manches_longues',
    layers: (s, back) => [
      newGarmentLayer(kind: 'manches_longues', back: back, body: 'w', sleeves: 'p', collar: 'p', trim: 'a', design: 'bogolan', d1: 'p', d2: 's'),
      if (!back) ...[
        _logo(_c, 250, 130),
        _txt(_org(s), _c, 335, 460, 90, font: 'AlfaSlabOne', size: 60, color: 'a', tag: 'title'),
      ] else
        _txt(_org(s), _c, 200, 460, 90, font: 'AlfaSlabOne', size: 55, color: 'a', tag: 'org'),
    ],
  ),
];

ApparelTemplate apparelTemplateById(String id) =>
    apparelTemplates.firstWhere((t) => t.id == id, orElse: () => apparelTemplates.first);

/// Joueurs saisis : « NOM ; NUMÉRO ; TAILLE », un par ligne.
class Player {
  final String name;
  final String number;
  final String size;
  const Player(this.name, this.number, this.size);
}

List<Player> parsePlayers(String text) {
  final out = <Player>[];
  for (final line in text.split('\n')) {
    final t = line.trim();
    if (t.isEmpty) continue;
    final parts = t.split(RegExp(r'\s*[;,\t]\s*'));
    final name = parts.isNotEmpty ? parts[0].trim() : '';
    final number = parts.length > 1 ? parts[1].trim() : '';
    var size = parts.length > 2 ? parts[2].trim().toUpperCase() : 'M';
    if (size == 'XXL') size = '2XL';
    if (size == 'XXXL') size = '3XL';
    if (!garmentSizes.containsKey(size)) {
      size = garmentSizes.keys.firstWhere((k) => k.toUpperCase() == size, orElse: () => 'M');
    }
    out.add(Player(name, number, size));
  }
  return out;
}

/// Copie d'une page où les calques « nom » et « numéro » portent ceux du joueur.
StudioPage pageForPlayer(StudioPage p, Player pl) {
  final c = StudioPage.fromJson(p.toJson());
  for (final l in c.layers) {
    if (l.props['role'] == 'name') l.text = pl.name;
    if (l.props['role'] == 'number') l.text = pl.number;
  }
  return c;
}
