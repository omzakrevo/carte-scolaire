import 'dart:typed_data';

import 'studio_kit.dart';
import 'studio_models.dart';

// Modèles de « Créations » : cartes de visite, affiches, bannières, étiquettes, badges,
// porte-clés, dépliants, cahiers, invitations, tickets, roll-ups, étoles, éventails,
// CV, lettres et procurations. Chaque modèle fabrique un document libre, entièrement
// modifiable dans l'éditeur du Studio. Inspirés de créations africaines, sans reprendre
// de marque existante.

/// Informations saisies avant de créer le document.
class CreationSeed {
  String org;
  String slogan;
  String name;
  String role;
  String phone;
  String email;
  String address;
  String website;
  String services;
  Uint8List? logo;
  Uint8List? photo;
  StudioPalette? palette;

  CreationSeed({
    this.org = '',
    this.slogan = '',
    this.name = '',
    this.role = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.website = '',
    this.services = '',
    this.logo,
    this.photo,
    this.palette,
  });
}

class CreationTemplate {
  final String id;
  final String name;
  final String type;
  final String format;
  final String palette;
  final List<String> pageNames;
  final List<StudioPage> Function(CreationSeed s) build;

  const CreationTemplate({
    required this.id,
    required this.name,
    required this.type,
    required this.format,
    required this.palette,
    required this.build,
    this.pageNames = const ['Page'],
  });

  String get formatName => formatById(format).name;

  StudioDoc create(CreationSeed s) {
    final f = formatById(format);
    final pal = (s.palette ?? studioPalettes.firstWhere((p) => p.name == palette, orElse: () => studioPalettes.first)).copy();
    final pages = build(s);
    for (var i = 0; i < pages.length; i++) {
      pages[i].name = i < pageNames.length ? pageNames[i] : 'Page ${i + 1}';
    }
    final doc = StudioDoc(
      id: newLayerId(),
      name: '$name${s.org.isEmpty ? '' : ' – ${s.org}'}',
      kind: 'free',
      template: id,
      format: f.id,
      widthMm: f.widthMm,
      heightMm: f.heightMm,
      palette: pal,
      pages: pages,
      // Recto et verso ont des mises en page différentes : pas de calques reliés.
      linked: false,
    );
    final logo = s.logo == null ? null : doc.addImage(s.logo!);
    final photo = s.photo == null ? null : doc.addImage(s.photo!);
    for (final p in doc.pages) {
      for (final l in p.layers) {
        if (l.type != LayerType.image || l.tag == null) continue;
        if (l.tag!.startsWith('logo') && logo != null) l.image = logo;
        if (l.tag == 'photo' && photo != null) l.image = photo;
      }
    }
    return doc;
  }
}

/// Familles de créations (ordre d'affichage).
const creationTypes = {
  'carte': 'Cartes de visite',
  'affiche': 'Affiches et flyers',
  'reseaux': 'Réseaux sociaux',
  'banniere': 'Bannières et banderoles',
  'etiquette': 'Étiquettes de produits',
  'badge': 'Badges',
  'porte_cle': 'Porte-clés',
  'depliant': 'Dépliants',
  'cahier': 'Couvertures de cahier',
  'invitation': 'Invitations',
  'ticket': 'Tickets',
  'rollup': 'Roll-up / kakémono',
  'etole': 'Étoles de diplôme',
  'eventail': 'Éventails',
  'tableau': 'Tableaux photo',
  'mug': 'Mugs',
  'sac': 'Sacs (tote bag)',
  'casquette': 'Casquettes',
  'cv': 'CV',
  'lettre': 'Lettres et procurations',
};

// ---------------------------------------------------------------------------
// Raccourcis.

const _t = kText;
const _b = kBox;
const _p = kPat;
const _i = kImg;
const _c = kIco;
const _q = kQr;
const _bc = kBarcode;

String _or(String v, String def) => v.trim().isEmpty ? def : v.trim();
String _org(CreationSeed s) => _or(s.org, 'Nom de votre entreprise');
String _slogan(CreationSeed s) => _or(s.slogan, 'Votre slogan ici');
String _name(CreationSeed s) => _or(s.name, 'Prénom NOM');
String _role(CreationSeed s) => _or(s.role, 'Fonction');
String _phone(CreationSeed s) => _or(s.phone, '+226 70 00 00 00');
String _email(CreationSeed s) => _or(s.email, 'contact@exemple.com');
String _addr(CreationSeed s) => _or(s.address, 'Ouagadougou, Burkina Faso');
String _web(CreationSeed s) => _or(s.website, 'www.votresite.com');

List<String> _svc(CreationSeed s, {List<String> def = const ['Service 1', 'Service 2', 'Service 3', 'Service 4']}) {
  final l = s.services.split(RegExp(r'[\n;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  return l.isEmpty ? def : l;
}

String _qrData(CreationSeed s) {
  final digits = _phone(s).replaceAll(RegExp(r'[^0-9]'), '');
  return s.website.isNotEmpty ? s.website : 'https://wa.me/$digits';
}

/// Liste à puces (icône + texte), une ligne par élément.
List<StudioLayer> _list(List<String> items, double x, double y, double w,
        {double step = 7, double size = 3, String color = 'i', String icon = 'valide', String iconColor = 'p', bool bold = false, String tag = 'liste'}) =>
    [
      for (var k = 0; k < items.length; k++) ...[
        if (icon.isNotEmpty) _c(icon, x, y + k * step, size * 1.3, color: iconColor, tag: '${tag}_ico${k + 1}'),
        _t(items[k], x + (icon.isEmpty ? 0 : size * 1.8), y + k * step, w - size * 1.8, size * 1.4,
            size: size, color: color, bold: bold, valign: 0.5, tag: '$tag${k + 1}'),
      ],
    ];

/// Coordonnées l'une sous l'autre.
List<StudioLayer> _contacts(CreationSeed s, double x, double y, double w,
    {double size = 2.6, double step = 5, String color = 'i', String iconColor = 'p', bool email = true, bool web = false, bool addr = true}) {
  final items = <(String, String, String)>[
    ('telephone', _phone(s), 'phone'),
    if (email) ('email', _email(s), 'email'),
    if (addr) ('adresse', _addr(s), 'addr'),
    if (web) ('web', _web(s), 'web'),
  ];
  return [
    for (var k = 0; k < items.length; k++) ...[
      _c(items[k].$1, x, y + k * step, size * 1.4, color: iconColor, tag: '${items[k].$3}_ico'),
      _t(items[k].$2, x + size * 2, y + k * step, w - size * 2, size * 1.4, size: size, color: color, valign: 0.5, tag: items[k].$3),
    ],
  ];
}

/// Coordonnées sur une ligne.
List<StudioLayer> _contactLine(CreationSeed s, double x, double y, double w,
    {double size = 3, String color = 'w', String iconColor = 's', bool email = true, bool addr = true}) {
  final items = <(String, String, String)>[
    ('telephone', _phone(s), 'phone'),
    if (email) ('email', _email(s), 'email'),
    if (addr) ('adresse', _addr(s), 'addr'),
  ];
  final col = w / items.length;
  return [
    for (var k = 0; k < items.length; k++) ...[
      _c(items[k].$1, x + k * col, y, size * 1.4, color: iconColor, tag: '${items[k].$3}_ico'),
      _t(items[k].$2, x + k * col + size * 1.9, y, col - size * 2.2, size * 1.4, size: size, color: color, valign: 0.5, tag: items[k].$3),
    ],
  ];
}

String _pick(List<String> l, int k) => l[k % l.length];

StudioLayer _faded(StudioLayer l, double o) => l..opacity = o;

// ---------------------------------------------------------------------------
// Modèles.

final creationTemplates = <CreationTemplate>[
  // ===== Cartes de visite (8,5 × 5,5 cm, recto + verso) =====
  CreationTemplate(
    id: 'carte_arc',
    name: 'Arc et photo',
    type: 'carte',
    format: 'carte',
    palette: 'Bleu pro',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(38, 0, 47, 55, tag: 'photo', hint: 'Photo'),
        _b(-30, -12, 76, 79, fill: 'w', oval: true, stroke: 'p', strokeWidth: 2.2),
        _b(40, 15, 25, 25, fill: 'p', oval: true, stroke: 'w', strokeWidth: 1.2),
        _i(43, 18, 19, 19, tag: 'logo', fit: 'contain', circle: true, hint: 'Logo'),
        _t(_name(s), 5, 8, 36, 6, size: 4, bold: true, color: 'i', tag: 'name', upper: true),
        _t(_role(s), 5, 14, 36, 4, size: 2.3, bold: true, color: 'p', tag: 'role', upper: true),
        ..._contacts(s, 5, 24, 34, size: 2, step: 7),
      ]),
      StudioPage(background: 'w', layers: [
        _b(46, 0, 39, 55, fill: 'p'),
        _b(30, -14, 50, 83, fill: 'w', oval: true, stroke: 'p', strokeWidth: 2),
        _i(5, 5, 26, 10, tag: 'logo_v', fit: 'contain', hint: 'Logo'),
        _t('Nos services :', 5, 19, 34, 4.5, size: 2.8, bold: true, color: 's', tag: 'titre_services'),
        ..._list(_svc(s).take(5).toList(), 5, 25, 36, step: 5, size: 2.2, icon: 'etoile', iconColor: 's'),
        _i(56, 6, 24, 18, tag: 'galerie1', stroke: 'w', strokeWidth: 1, rot: 6),
        _i(52, 28, 24, 18, tag: 'galerie2', stroke: 'w', strokeWidth: 1, rot: -5),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_diagonale',
    name: 'Diagonales et services',
    type: 'carte',
    format: 'carte',
    palette: 'Agence',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: '#FFF3F5FA', layers: [
        _b(52, -20, 40, 100, fill: 'p', rot: 22),
        _b(46, 40, 5, 40, fill: 's', rot: 22),
        _i(56, 8, 26, 22, tag: 'photo', fit: 'contain', hint: 'Produit'),
        _i(4, 4, 12, 12, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 17, 4, 36, 7, size: 3.6, bold: true, color: 'p', tag: 'org', upper: true),
        _t(_slogan(s), 17, 11, 36, 4, size: 1.8, italic: true, color: 'i', tag: 'slogan'),
        _t('Nos services :', 4, 19, 26, 4.5, size: 2.4, bold: true, color: 'w', bg: 's', radius: 1, tag: 'titre_services'),
        ..._list(_svc(s).take(6).toList(), 4, 25, 44, step: 4.6, size: 2.1),
        _t('RC : 000000', 60, 44, 22, 5, size: 2.2, bold: true, color: 'p', bg: 'w', align: 1, tag: 'rc'),
      ]),
      StudioPage(background: 'p', layers: [
        _b(40, -10, 90, 75, fill: 'w', oval: true),
        _b(36, 38, 8, 40, fill: 's', rot: 25),
        _i(54, 8, 28, 24, tag: 'photo2', fit: 'contain', hint: 'Produit'),
        _i(4, 4, 12, 12, tag: 'logo_v', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 17, 4, 30, 7, size: 3.2, bold: true, color: 'w', tag: 'org_v', upper: true),
        _t('CONTACTEZ-NOUS', 4, 19, 30, 4.5, size: 2.3, bold: true, color: 'i', bg: 's', tag: 'contact_titre'),
        ..._contacts(s, 4, 26, 38, size: 2.1, step: 6, color: 'w', iconColor: 's'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_beaute',
    name: 'Beauté bandes rouges',
    type: 'carte',
    format: 'carte',
    palette: 'Saveurs',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(50, 0, 35, 55, tag: 'photo', hint: 'Photo'),
        _b(46, 0, 3, 55, fill: '#FFB71C1C'),
        _b(43, 0, 1.5, 55, fill: '#FFB71C1C'),
        _i(10, 5, 26, 14, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 4, 20, 38, 8, font: 'GreatVibes', size: 5.5, color: 'i', align: 1, tag: 'org'),
        _t(_slogan(s), 4, 28, 38, 5, font: 'Pacifico', size: 3, color: '#FFB71C1C', align: 1, tag: 'slogan'),
        _b(0, 38, 14, 6, fill: '#FFB71C1C', radius: 3),
        _c('telephone', 9, 38.5, 5, color: 'w', tag: 'phone_ico'),
        _t(_phone(s), 16, 37.5, 28, 8, size: 2.4, bold: true, tag: 'phone'),
        _b(36, 47, 12, 12, fill: '#FF1A2238', rot: 45),
      ]),
      StudioPage(background: '#FFF7F7F7', layers: [
        _b(0, 4, 4, 7, fill: '#FFB71C1C'),
        _c('travail', 5, 4.5, 6, color: '#FFB71C1C', tag: 'role_ico'),
        _t(_name(s), 12, 3, 32, 5, size: 2.8, bold: true, tag: 'name'),
        _t(_role(s), 12, 8, 32, 4, size: 2.2, color: '#FFB71C1C', tag: 'role'),
        _t('NOS SERVICES :', 0, 15, 36, 5, size: 2.6, bold: true, color: 'w', bg: '#FF1A2238', tag: 'titre_services'),
        ..._list(_svc(s, def: const ['Maquillage', 'Tresses', 'Pose', 'Pédicure', 'Massage']).take(6).toList(), 3, 22, 34,
            step: 5, size: 2.3, icon: 'etoile', iconColor: '#FFB71C1C', bold: true),
        _b(41, 0, 2, 55, fill: '#FFB71C1C', rot: 8),
        for (var k = 0; k < 6; k++) _i(45 + (k % 2) * 20.0, 1 + (k ~/ 2) * 18.0, 19, 17, tag: 'galerie${k + 1}'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_ronds',
    name: 'Ronds gourmands',
    type: 'carte',
    format: 'carte',
    palette: 'Faso',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(-30, -10, 62, 75, fill: 'p', oval: true),
        _b(26, -5, 3, 70, fill: 'p', rot: 20),
        _i(4, 4, 24, 24, circle: true, stroke: 's', strokeWidth: 1.2, tag: 'galerie1'),
        _i(2, 28, 20, 20, circle: true, stroke: 's', strokeWidth: 1.2, tag: 'galerie2'),
        _i(20, 30, 15, 15, circle: true, stroke: 's', strokeWidth: 1.2, tag: 'galerie3'),
        _i(52, 4, 22, 14, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 38, 18, 45, 9, font: 'Lobster', size: 5.5, color: 'p', align: 1, tag: 'org', stroke: 'w', strokeWidth: 0.3, shadow: true),
        _t(_slogan(s), 38, 27, 45, 4, size: 2.2, bold: true, color: 'p', align: 1, tag: 'slogan'),
        ..._contacts(s, 40, 35, 43, size: 2.1, step: 5, addr: false),
      ]),
      StudioPage(background: 'w', layers: [
        _b(60, 40, 40, 6, fill: 'p', rot: -30),
        _b(-10, -2, 40, 4, fill: 'p', rot: -20),
        _i(30, 6, 25, 14, tag: 'logo_v', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 5, 20, 75, 9, font: 'Lobster', size: 6, color: 'p', align: 1, tag: 'org_v'),
        _t(_slogan(s), 5, 29, 75, 4, size: 2.4, bold: true, color: 'p', align: 1, tag: 'slogan_v'),
        _t('${_phone(s)}   ·   ${_email(s)}', 5, 38, 75, 5, size: 2.2, color: 'i', align: 1, tag: 'contacts_v'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_qr',
    name: 'Logo et QR code',
    type: 'carte',
    format: 'carte',
    palette: 'Saveurs',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 6, 55, fill: 'i'),
        _b(6, 0, 1, 55, fill: 'p'),
        _i(28, 6, 30, 22, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 10, 29, 70, 9, font: 'KaushanScript', size: 6, color: 'i', align: 1, tag: 'org'),
        _t('✦ ✦ ✦ ✦ ✦', 10, 39, 70, 4, size: 2.2, color: 'p', align: 1, tag: 'deco'),
        _t(_slogan(s), 10, 44, 70, 5, size: 2.2, color: 'i', align: 1, tag: 'slogan'),
      ]),
      StudioPage(background: 'w', layers: [
        _b(0, 0, 85, 7, fill: 'p'),
        _b(0, 48, 85, 7, fill: 'p'),
        _b(46, 13, 36, 9, fill: 'i', radius: 4.5),
        _c('travail', 47, 14, 7, color: 'w', tag: 'name_ico'),
        _t(_name(s), 55, 13.5, 26, 5, size: 2.4, bold: true, color: 'w', tag: 'name'),
        _t(_role(s), 55, 18, 26, 3.5, size: 1.6, color: 's', tag: 'role'),
        _q(_qrData(s), 6, 12, 30, color: 'i', tag: 'qr'),
        _b(40, 12, 0.3, 32, fill: 'i'),
        ..._contacts(s, 44, 26, 38, size: 2.1, step: 6, email: false),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_supermarche',
    name: 'Vague et icônes',
    type: 'carte',
    format: 'carte',
    palette: 'Bleu pro',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(-20, 34, 125, 40, fill: 'p', oval: true),
        _b(-20, 33, 125, 3, fill: 'a', rot: -4),
        _i(4, 8, 26, 22, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 31, 9, 52, 10, font: 'RussoOne', size: 6, color: 'p', upper: true, tag: 'org'),
        _t(_slogan(s), 31, 19, 52, 6, size: 2.4, italic: true, color: 'p', tag: 'slogan'),
      ]),
      StudioPage(background: 'w', layers: [
        _b(0, 0, 40, 55, fill: 'p'),
        _b(30, -10, 22, 75, fill: 'w', oval: true, stroke: 'a', strokeWidth: 0.8),
        _t('Gérant', 3, 3, 30, 4, font: 'GreatVibes', size: 3.2, color: 'a', tag: 'role'),
        _t(_name(s), 3, 7, 30, 6, font: 'DMSerifDisplay', size: 3.6, color: 'w', tag: 'name'),
        ..._contacts(s, 3, 17, 30, size: 1.9, step: 6, color: 'w', iconColor: 'a'),
        _t('OUVERT : 8 h – 22 h', 3, 46, 30, 5, size: 2, bold: true, color: 'i', bg: 'a', align: 1, radius: 2, tag: 'horaires'),
        _t('Pourquoi nous choisir ?', 44, 3, 39, 5, font: 'KaushanScript', size: 2.8, color: 'p', align: 1, tag: 'pourquoi'),
        for (final (k, e) in [('panier', 'Grand choix'), ('etoile', 'Qualité'), ('cadeau', 'Petits prix'), ('message', 'Service')].indexed) ...[
          _c(e.$1, 45 + k * 9.5, 10, 7, color: 'w', bg: 'p', tag: 'atout${k + 1}_ico'),
          _t(e.$2, 43 + k * 9.5, 18, 11, 5, size: 1.5, align: 1, tag: 'atout${k + 1}'),
        ],
        _q(_qrData(s), 52, 26, 20, color: 'p', tag: 'qr'),
        _t('SCANNEZ-MOI', 50, 47, 24, 4, size: 1.8, bold: true, color: 'w', bg: 'p', align: 1, tag: 'scan'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_mode',
    name: 'Couture et mode',
    type: 'carte',
    format: 'carte',
    palette: 'Terre',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _p('rayures', 0, 0, 85, 3, size: 2, bg: 'w', c1: 'p', c2: 'w', c3: 'p', opacity: 0.4),
        _i(8, 6, 26, 26, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 34, 10, 28, 14, font: 'DMSerifDisplay', size: 4.5, color: 'p', tag: 'org'),
        _i(60, 3, 24, 34, tag: 'photo', fit: 'contain', hint: 'Modèle'),
        _b(0, 37, 85, 18, fill: 'p'),
        _p('rayures', 0, 37, 85, 3, size: 2, bg: 'p', c1: 'w', c2: 'p', c3: 'w'),
        _c('telephone', 18, 44, 4, color: 'w', tag: 'phone_ico'),
        _t(_phone(s), 23, 43, 50, 6, size: 2.8, color: 'w', tag: 'phone'),
      ]),
      StudioPage(background: 'p', layers: [
        _t('NOUS COUSONS', 3, 4, 22, 5, size: 2.2, bold: true, color: 'w', bg: 'a', tag: 'titre'),
        _t(_svc(s, def: const ['Boubou', 'Costume', 'Robe', 'Chemise', 'Tenue de fête']).join('  |  '), 26, 3, 56, 8, size: 2, color: 'w', upper: true, tag: 'services'),
        for (var k = 0; k < 4; k++) _i(3 + k * 15.0, 14, 14, 24, tag: 'galerie${k + 1}', stroke: 's', strokeWidth: 0.4),
        _i(63, 10, 21, 30, tag: 'photo2', fit: 'contain', hint: 'Modèle'),
        _b(0, 42, 85, 13, fill: 'w'),
        ..._contactLine(s, 3, 45, 80, size: 1.8, color: 'i', iconColor: 'p', addr: false),
        _t(_addr(s), 3, 50, 80, 4, size: 1.8, color: 'i', tag: 'addr2'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_technicien',
    name: 'Technicien et galerie',
    type: 'carte',
    format: 'carte',
    palette: 'Bleu pro',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'p', layers: [
        _p('losanges', 0, 0, 85, 55, size: 6, bg: 'none', c1: 's', c2: 's', c3: 's', opacity: 0.25),
        _i(6, 10, 26, 26, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_name(s), 34, 10, 48, 12, font: 'Poppins', size: 4.6, bold: true, color: 'w', tag: 'name'),
        _t(_role(s), 34, 22, 48, 5, size: 2.8, italic: true, color: 'a', bold: true, tag: 'role'),
        _t(_slogan(s), 34, 28, 48, 5, size: 2.2, color: 'w', tag: 'slogan'),
        _t('Un service propre et fiable, pour la maison et l\'entreprise', 6, 44, 74, 5, size: 1.9, color: 'w', align: 1, tag: 'phrase'),
      ]),
      StudioPage(background: 'w', layers: [
        _b(42, 0, 43, 55, fill: 'p'),
        _t('Nos services', 2, 3, 30, 5, size: 2.6, bold: true, color: 'w', bg: 'p', tag: 'titre_services'),
        ..._list(_svc(s).take(6).toList(), 3, 9, 38, step: 4.2, size: 2, icon: 'etoile', bold: true),
        _t('Contacts', 2, 36, 30, 5, size: 2.6, bold: true, color: 'w', bg: 'p', tag: 'titre_contacts'),
        ..._contacts(s, 3, 42, 38, size: 1.8, step: 4, addr: false),
        for (var k = 0; k < 9; k++) _i(44 + (k % 3) * 13.5, 3 + (k ~/ 3) * 17.0, 12.5, 15.5, tag: 'galerie${k + 1}', stroke: 'w', strokeWidth: 0.4),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_location',
    name: 'Location et transport',
    type: 'carte',
    format: 'carte',
    palette: 'Saveurs',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(40, 30, 70, 50, fill: '#FFC62828', rot: -25),
        _i(40, 16, 44, 30, tag: 'photo', fit: 'contain', hint: 'Véhicule'),
        _i(60, 3, 22, 12, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('LOUEZ LE MEILLEUR', 4, 5, 40, 5, size: 3, bold: true, color: 'i', tag: 'accroche1'),
        _t('VÉHICULE', 4, 10, 22, 7, size: 4.6, bold: true, color: 'w', bg: '#FFC62828', tag: 'accroche2'),
        _t('AUJOURD\'HUI', 27, 10, 25, 7, size: 4.2, bold: true, color: 'i', tag: 'accroche3'),
        _t('Votre voiture au meilleur prix', 4, 18, 40, 4, size: 1.9, color: 'i', tag: 'accroche4', upper: true),
        _c('telephone', 4, 25, 6, color: 'w', bg: '#FFC62828', tag: 'phone_ico'),
        _t(_phone(s), 11, 25, 34, 6, size: 3.2, bold: true, tag: 'phone'),
        _t('Réservez →', 4, 35, 22, 6, size: 2.6, bold: true, color: 'w', bg: '#FFC62828', radius: 3, align: 1, tag: 'bouton'),
        _t(_web(s), 4, 44, 40, 5, size: 2.2, bold: true, tag: 'web'),
      ]),
      StudioPage(background: '#FFC62828', layers: [
        _i(28, 6, 30, 20, tag: 'logo_v', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 5, 27, 75, 8, size: 4.6, bold: true, color: 'w', align: 1, upper: true, tag: 'org'),
        _t(_slogan(s), 5, 36, 75, 5, size: 2.4, color: 'w', align: 1, tag: 'slogan'),
        _t('${_phone(s)}  ·  ${_addr(s)}', 5, 44, 75, 5, size: 2.2, color: 'w', align: 1, tag: 'contacts'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'carte_verticale',
    name: 'Verticale élégante',
    type: 'carte',
    format: 'carte_v',
    palette: 'Nuit',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'p', layers: [
        _p('bogolan', 0, 70, 55, 15, size: 6, bg: 'p', c1: 's', c2: 's', c3: 's', opacity: 0.6),
        _i(12, 10, 31, 31, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 4, 44, 47, 9, font: 'DMSerifDisplay', size: 4.6, color: 's', align: 1, tag: 'org'),
        _t(_slogan(s), 4, 54, 47, 6, size: 2.2, color: 'w', align: 1, tag: 'slogan'),
      ]),
      StudioPage(background: 'w', layers: [
        _i(15, 6, 25, 25, circle: true, tag: 'photo', stroke: 's', strokeWidth: 1, hint: 'Photo'),
        _t(_name(s), 3, 33, 49, 6, font: 'DMSerifDisplay', size: 3.8, align: 1, tag: 'name'),
        _t(_role(s), 3, 39, 49, 4, size: 2.2, color: 's', align: 1, bold: true, tag: 'role', upper: true),
        _b(17, 45, 21, 0.4, fill: 's'),
        ..._contacts(s, 5, 50, 46, size: 2, step: 6, web: true, addr: false),
        _b(0, 80, 55, 5, fill: 'p'),
      ]),
    ],
  ),

  // ===== Affiches et flyers (A4 ou 4:5) =====
  CreationTemplate(
    id: 'affiche_services',
    name: 'Services et portrait',
    type: 'affiche',
    format: 'story',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(0, 0, 110, 250, tag: 'photo', hint: 'Portrait'),
        _b(95, -40, 140, 330, fill: 'w', oval: true),
        _b(98, -40, 6, 330, fill: '#FFC62828', rot: 8),
        _i(6, 6, 50, 22, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 110, 30, 85, 12, size: 9, bold: true, color: 'i', tag: 'titre1'),
        _t('SERVICES', 110, 42, 85, 18, size: 15, bold: true, color: '#FFC62828', tag: 'titre2'),
        _b(110, 62, 30, 1.2, fill: '#FFC62828'),
        for (final (k, e) in _svc(s).take(5).indexed) ...[
          _c(['web', 'fete', 'message', 'etoile', 'travail'][k % 5], 112, 72 + k * 24.0, 14, color: 'w', bg: '#FFC62828', tag: 'svc${k + 1}_ico'),
          _b(129, 74 + k * 24.0, 0.5, 10, fill: 'i'),
          _t(e.toUpperCase(), 132, 72 + k * 24.0, 64, 14, size: 4.6, bold: true, valign: 0.5, tag: 'svc${k + 1}'),
        ],
        _b(110, 205, 86, 22, fill: '#FFC62828', radius: 11),
        _c('telephone', 114, 208, 16, color: '#FFC62828', bg: 'w', tag: 'phone_ico'),
        _t(_phone(s), 134, 207, 60, 18, size: 8, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_menu',
    name: 'Menu du restaurant',
    type: 'affiche',
    format: 'a4',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: '#FFF4F1EE', layers: [
        _b(12, 20, 108, 230, fill: 'p', radius: 8, gradient: '#FF8C2A0C', gAngle: 90),
        _t('Nous servons', 22, 12, 70, 16, size: 8, bold: true, color: 'w', bg: 's', radius: 8, align: 1, valign: 0.5, tag: 'titre_menu'),
        for (var k = 0; k < 6; k++) ...[
          _i(20 + (k % 2) * 50.0, 34 + (k ~/ 2) * 70.0, 44, 50, radius: 4, stroke: 'w', strokeWidth: 1, tag: 'plat${k + 1}'),
          _t(['Attiéké poisson', 'Riz sauce', 'Soupe de poisson', 'Tô sauce gombo', 'Viande et riz', 'Poulet braisé'][k], 18 + (k % 2) * 50.0, 86 + (k ~/ 2) * 70.0, 48, 10,
              size: 4, bold: true, color: 'w', align: 1, tag: 'plat${k + 1}_nom'),
        ],
        _i(4, 225, 70, 70, circle: true, tag: 'plat_vedette'),
        _i(150, 10, 50, 26, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 125, 45, 80, 50, size: 16, bold: true, color: 'i', tag: 'org'),
        _i(125, 100, 85, 160, tag: 'photo', fit: 'contain', hint: 'Cuisinier(ère)'),
        _b(110, 255, 100, 32, fill: 'p', radius: 4),
        _t('Contacts : ${_phone(s)}', 114, 259, 92, 10, size: 4.4, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
        _t('Adresse : ${_addr(s)}', 114, 271, 92, 10, size: 4.4, bold: true, color: 'w', valign: 0.5, tag: 'addr'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_evenement',
    name: 'Journée / événement',
    type: 'affiche',
    format: 'story',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _faded(_i(0, 0, 200, 120, tag: 'photo', hint: 'Photo de fond'), 0.35),
        _i(8, 6, 36, 36, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('Journée', 40, 20, 150, 26, font: 'GreatVibes', size: 20, color: 'p', tag: 'titre1'),
        _t('NATIONALE DU SPORT', 30, 46, 165, 22, size: 12, bold: true, color: 'p', tag: 'titre2'),
        _t('Thème :', 20, 72, 160, 10, size: 6, bold: true, color: 'p', align: 1, spacing: 2, tag: 'theme_titre'),
        _t('Écrivez ici le thème de votre événement, en une ou deux lignes', 15, 83, 170, 18, size: 5, bold: true, color: 'i', align: 1, tag: 'theme'),
        _b(80, 102, 40, 2, fill: 's'),
        _b(-30, 150, 270, 130, fill: 'p', oval: true),
        _b(-30, 146, 270, 8, fill: 's', rot: -3),
        for (var k = 0; k < 3; k++) _i(14 + k * 60.0, 120, 52, 46, radius: 6, stroke: 'w', strokeWidth: 2, tag: 'galerie${k + 1}'),
        _c('horaires', 14, 190, 22, color: 'p', bg: 's', tag: 'date_ico'),
        _t('27 JUIN', 40, 186, 60, 16, size: 11, bold: true, color: 'w', tag: 'date'),
        _t('HEURE : 06 H', 40, 203, 60, 10, size: 6, bold: true, color: 'w', tag: 'heure'),
        _b(108, 186, 82, 34, fill: 'w', radius: 3),
        _c('adresse', 110, 192, 18, color: '#FFC62828', tag: 'lieu_ico'),
        _t('Départ : …\nArrivée : …', 130, 188, 58, 30, size: 4.4, color: 'i', valign: 0.5, tag: 'lieu'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_recrutement',
    name: 'Avis de recrutement',
    type: 'affiche',
    format: 'a4',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(150, -10, 90, 30, fill: 'i', rot: -20),
        _i(10, 8, 60, 22, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('AVIS DE RECRUTEMENT', 8, 34, 194, 16, size: 11, bold: true, color: 'w', bg: 'i', radius: 8, align: 1, valign: 0.5, tag: 'titre'),
        _t('INTERNE ET EXTERNE', 45, 51, 120, 10, size: 6, bold: true, color: 'w', bg: 'p', radius: 5, align: 1, valign: 0.5, tag: 'sous_titre'),
        _t('Recrutement de deux (02) chauffeurs', 10, 64, 110, 24, size: 7, bold: true, color: 'i', tag: 'poste'),
        _i(122, 62, 80, 36, tag: 'photo', radius: 4, hint: 'Photo'),
        for (final (k, e) in [
          ('valide', 'Missions principales', 10.0, 100.0, 95.0, 70.0),
          ('groupe', 'Profil recherché', 108.0, 100.0, 94.0, 70.0),
          ('etoile', 'Atout', 10.0, 174.0, 95.0, 28.0),
          ('adresse', 'Lieu de travail', 108.0, 174.0, 94.0, 28.0),
          ('livre', 'Dossier de candidature', 10.0, 206.0, 95.0, 46.0),
          ('horaires', 'Date limite', 108.0, 206.0, 94.0, 46.0),
        ].indexed) ...[
          _b(e.$3, e.$4, e.$5, e.$6, fill: '#FFF4F4F6', radius: 4),
          _t(e.$2, e.$3 + 8, e.$4, e.$5 - 10, 8, size: 4.2, bold: true, color: 'w', bg: 'p', radius: 4, valign: 0.5, tag: 'bloc${k + 1}_titre'),
          _c(e.$1, e.$3 - 1, e.$4 - 1, 10, color: 'w', bg: 'p', tag: 'bloc${k + 1}_ico'),
          _t(k == 5 ? '18 novembre à 17 h 00' : '• Point 1\n• Point 2\n• Point 3', e.$3 + 4, e.$4 + 10, e.$5 - 8, e.$6 - 12,
              size: k == 5 ? 6 : 3.4, bold: k == 5, color: 'i', align: k == 5 ? 1 : 0, valign: k == 5 ? 0.5 : 0, tag: 'bloc${k + 1}'),
        ],
        _t('Envoyez votre dossier à : ${_email(s)}', 10, 256, 190, 10, size: 4, bold: true, color: 'i', tag: 'depot'),
        _b(-10, 272, 230, 30, fill: 'i', rot: -2),
        _t('Rejoignez notre équipe !', 10, 276, 190, 14, size: 6, italic: true, bold: true, color: 'w', align: 1, valign: 0.5, tag: 'appel'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_tarifs',
    name: 'Grille de tarifs',
    type: 'affiche',
    format: 'carre',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: '#FFE3F2FD', layers: [
        _i(0, 60, 110, 120, tag: 'photo', fit: 'contain', hint: 'Photo (livreur, produit…)'),
        _i(8, 6, 40, 18, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('VOS COLIS LIVRÉS', 50, 6, 145, 18, size: 11, bold: true, italic: true, color: '#FF0D3B66', tag: 'titre1'),
        _t('PARTOUT EN VILLE', 50, 24, 145, 12, size: 7, bold: true, italic: true, color: '#FF0D3B66', tag: 'titre2'),
        _t('7j/7 de 8 h à 20 h', 50, 37, 145, 8, size: 4.4, italic: true, color: 'i', tag: 'horaires'),
        _t('NOS TARIFS (FCFA)', 112, 52, 82, 12, size: 5.6, bold: true, color: 'w', bg: 'p', valign: 0.5, tag: 'titre_tarifs'),
        _b(112, 64, 82, 112, fill: 'w'),
        for (var k = 0; k < 10; k++) ...[
          _t(['Quartier 1', 'Quartier 2', 'Quartier 3', 'Quartier 4', 'Quartier 5', 'Quartier 6', 'Quartier 7', 'Quartier 8', 'Quartier 9', 'Quartier 10'][k],
              115, 66 + k * 11.0, 52, 10, size: 4, bold: true, color: 'i', valign: 0.5, upper: true, tag: 'zone${k + 1}'),
          _t('1 500', 168, 66 + k * 11.0, 24, 10, size: 4, bold: true, color: 'i', align: 2, valign: 0.5, tag: 'prix${k + 1}'),
          _b(114, 76.5 + k * 11.0, 78, 0.3, fill: '#33000000'),
        ],
        _b(0, 182, 200, 18, fill: 'w'),
        _t('CONTACTEZ-NOUS', 6, 186, 46, 10, size: 3.6, bold: true, color: 'w', bg: 'p', valign: 0.5, align: 1, tag: 'contact'),
        _c('telephone', 60, 186, 10, color: 'p', tag: 'phone_ico'),
        _t(_phone(s), 72, 186, 60, 10, size: 5, bold: true, valign: 0.5, tag: 'phone'),
        _c('message', 135, 186, 10, color: '#FF2E7D32', tag: 'wa_ico'),
        _t(_phone(s), 147, 186, 50, 10, size: 4.4, bold: true, valign: 0.5, tag: 'whatsapp'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_horaires',
    name: 'Horaires de bus',
    type: 'affiche',
    format: 'story',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: '#FFFFF59D', layers: [
        _i(0, 0, 110, 60, tag: 'photo', fit: 'contain', hint: 'Véhicule'),
        _t('Pour le BUS', 110, 4, 86, 18, font: 'RussoOne', size: 10, color: 'a', align: 2, tag: 'titre'),
        _b(118, 24, 80, 26, fill: 'p', radius: 6),
        ..._list(const ['Sûr', 'Économique', 'Écologique'], 122, 26, 74, step: 7.5, size: 4.6, color: 'w', icon: 'valide', iconColor: 's', bold: true),
        _t(_org(s), 4, 62, 192, 14, font: 'RussoOne', size: 9, color: 's', bg: 'p', align: 1, radius: 6, valign: 0.5, tag: 'org'),
        _t('Ligne : Ville A – Ville B', 6, 79, 188, 10, size: 6, bold: true, italic: true, color: 'w', bg: 'a', radius: 5, align: 1, valign: 0.5, tag: 'ligne'),
        for (var k = 0; k < 8; k++) ...[
          _t(k.isEven ? 'Ville A – Ville B' : 'Ville B – Ville A', 6, 93 + k * 15.0, 112, 13, size: 6, bold: true, color: 'w', bg: 'p', radius: 3, valign: 0.5, tag: 'trajet${k + 1}'),
          _t('${(5 + k * 2).toString().padLeft(2, '0')} h 30', 120, 93 + k * 15.0, 74, 13, size: 7, bold: true, color: 'i', bg: 'w', radius: 3, align: 1, valign: 0.5, tag: 'heure${k + 1}'),
        ],
        _b(6, 216, 188, 28, fill: 'a', radius: 6),
        _c('horaires', 10, 220, 20, color: 'w', tag: 'fin_ico'),
        _t('Fin de service : 20 h 00\n${_addr(s)}', 34, 218, 156, 24, size: 5.4, bold: true, italic: true, color: 'w', valign: 0.5, tag: 'fin'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_salon',
    name: 'Salon de coiffure',
    type: 'affiche',
    format: 'story',
    palette: 'Wax rose',
    build: (s) => [
      StudioPage(background: '#FFF8F3F0', layers: [
        _i(100, 0, 100, 120, tag: 'photo', fit: 'cover', hint: 'Photo principale'),
        _b(-60, 100, 330, 200, fill: '#FF6D1B4E', rot: -14),
        _p('vagues', -60, 100, 330, 200, size: 14, bg: 'none', c1: '#22FFFFFF', c2: '#22FFFFFF', c3: '#22FFFFFF', rot: -14),
        _i(10, 6, 30, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 6, 38, 96, 22, size: 14, bold: true, color: '#FF6D1B4E', tag: 'org'),
        _t(_slogan(s), 10, 62, 80, 16, size: 4, bold: true, color: 'i', bg: 'w', radius: 4, align: 1, valign: 0.5, tag: 'slogan'),
        _t('SERVICES', 10, 128, 44, 9, size: 4.6, bold: true, color: '#FF6D1B4E', bg: 'w', radius: 4, align: 1, valign: 0.5, tag: 'titre_services'),
        ..._list(_svc(s, def: const ['Tresses', 'Queue de cheval', 'Nattes', 'Locks', 'Coiffure', 'Rasta']).take(6).toList(), 10, 142, 70,
            step: 10, size: 5, color: 'w', icon: 'etoile', iconColor: 'w'),
        for (final (k, xy) in [(96.0, 118.0), (146.0, 132.0), (100.0, 170.0), (148.0, 184.0)].indexed)
          _i(xy.$1, xy.$2, 50, 50, circle: true, stroke: 'w', strokeWidth: 2, tag: 'galerie${k + 1}'),
        _t('CONTACTEZ-NOUS :', 10, 222, 80, 8, size: 4, bold: true, color: 's', tag: 'contact'),
        _t(_phone(s), 10, 230, 100, 14, size: 9, bold: true, color: 's', tag: 'phone'),
        _b(0, 246, 200, 4, fill: 's'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_formules',
    name: 'Formules et packs',
    type: 'affiche',
    format: 'story',
    palette: 'Ciel',
    build: (s) => [
      StudioPage(background: 'p', layers: [
        _b(0, 0, 200, 250, fill: 'p', gradient: 's', gAngle: 45),
        _i(8, 6, 50, 18, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('PACK', 50, 28, 100, 10, size: 6, color: 'w', align: 1, tag: 'titre0'),
        _t('Nos formules', 30, 38, 140, 26, size: 15, bold: true, color: 'w', align: 1, shadow: true, tag: 'titre'),
        for (var k = 0; k < 3; k++) ...[
          _b(8 + k * 63.0, 74, 58, 118, fill: '#FF5D1A0A', radius: 6, gradient: '#FF8B3A0E', gAngle: 90),
          _t(['Basique', 'Standard', 'Premium'][k], 14 + k * 63.0, 70, 46, 11, size: 5, bold: true, color: 'w',
              bg: ['#FF2E9E48', '#FFD32F2F', '#FFF9A825'][k], radius: 4, align: 1, valign: 0.5, tag: 'pack${k + 1}_nom'),
          ..._list(['Logo', 'Charte graphique', '${k + 1} affiche(s)', '${(k + 1) * 5} cartes de visite', '${k + 1} révision(s)', 'Livré en ${5 + k * 5} jours'], 12 + k * 63.0, 88, 52,
              step: 12, size: 3.2, color: 'w', iconColor: 'w', tag: 'pack${k + 1}_l'),
          _t('${30 + k * 30}.000 FCFA', 12 + k * 63.0, 172, 50, 12, size: 5, bold: true, color: 'i', bg: 's', radius: 5, align: 1, valign: 0.5, tag: 'pack${k + 1}_prix'),
        ],
        _t('Choisissez l\'offre qui vous convient.', 10, 198, 180, 10, size: 4, bold: true, color: 'w', align: 1, tag: 'phrase'),
        _b(10, 220, 180, 20, fill: 'i', radius: 10),
        _c('email', 16, 224, 12, color: 'w', tag: 'email_ico'),
        _t(_email(s), 30, 223, 70, 14, size: 4, color: 'w', valign: 0.5, tag: 'email'),
        _c('telephone', 104, 224, 12, color: 'w', tag: 'phone_ico'),
        _t(_phone(s), 118, 223, 70, 14, size: 5.4, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'affiche_quincaillerie',
    name: 'Commerce et produits',
    type: 'affiche',
    format: 'a4',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: '#FF8E0E0E', layers: [
        _i(90, 0, 120, 210, tag: 'photo', hint: 'Photo (vous, votre boutique)'),
        _b(0, 0, 120, 210, fill: '#FF8E0E0E', gradient: '#008E0E0E', gAngle: 0),
        _t(_org(s).toUpperCase(), 10, 10, 120, 40, size: 13, bold: true, color: 'w', tag: 'org'),
        _t(_slogan(s), 10, 52, 100, 16, size: 4.6, color: 'w', stroke: 'none', bg: '#33FFFFFF', radius: 8, align: 1, valign: 0.5, tag: 'slogan'),
        _t('Nos services', 18, 80, 50, 10, size: 5, bold: true, color: 'i', bg: 's', radius: 5, align: 1, valign: 0.5, tag: 'titre_services'),
        _b(10, 92, 95, 92, fill: '#33FFFFFF', radius: 8),
        ..._list(_svc(s, def: const ['Matériel électrique', 'Plomberie', 'Électroménager', 'Outillage', 'Installation', 'Dépannage']).take(6).toList(), 14, 96, 88,
            step: 14, size: 4, color: 'w', icon: 'valide', iconColor: 's'),
        _b(10, 196, 190, 56, fill: '#FF6A0A0A', radius: 8),
        for (var k = 0; k < 3; k++) _i(16 + k * 62.0, 201, 56, 46, radius: 4, stroke: 's', strokeWidth: 0.8, tag: 'galerie${k + 1}'),
        _b(0, 258, 210, 39, fill: 'w'),
        _c('livraison', 12, 262, 14, color: 'i', bg: 's', tag: 'livraison_ico'),
        _t('Livraison possible pour toute commande !', 30, 262, 70, 14, size: 3.6, bold: true, valign: 0.5, tag: 'livraison'),
        _t(_addr(s), 12, 280, 90, 12, size: 3.4, tag: 'addr'),
        _t('Commandez dès maintenant', 120, 262, 80, 12, size: 4.2, bold: true, bg: 's', radius: 6, align: 1, valign: 0.5, tag: 'bouton'),
        _c('telephone', 112, 280, 12, color: 'w', bg: '#FF8E0E0E', tag: 'phone_ico'),
        _t(_phone(s), 126, 279, 80, 14, size: 6, bold: true, valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),

  // ===== Réseaux sociaux (carré) =====
  CreationTemplate(
    id: 'post_semaine',
    name: 'Bon début de semaine',
    type: 'reseaux',
    format: 'carre',
    palette: 'Ciel',
    build: (s) => [
      StudioPage(background: '#FFE1F5FE', layers: [
        _b(80, -40, 180, 200, fill: 's', oval: true, opacity: 0.5),
        _i(90, 30, 110, 170, tag: 'photo', fit: 'contain', hint: 'Personne (fond détouré)'),
        _i(70, 6, 60, 18, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('Bon', 10, 36, 90, 26, size: 22, bold: true, color: 'p', tag: 'titre1'),
        _t('Début', 10, 60, 100, 26, size: 22, bold: true, color: 'p', tag: 'titre2'),
        _t('de semaine', 10, 86, 100, 20, size: 14, bold: true, color: 'p', tag: 'titre3'),
        _b(10, 108, 70, 2, fill: 'p'),
        _t('Que cette semaine vous apporte réussite et sérénité.', 10, 114, 80, 30, size: 5.4, color: 'i', tag: 'message'),
        _b(0, 176, 200, 24, fill: 'w'),
        _t('Commandez\nvotre affiche !', 8, 178, 60, 20, size: 4.4, bold: true, color: 'p', valign: 0.5, tag: 'appel'),
        _t(_phone(s), 80, 178, 112, 20, size: 7, bold: true, color: 'p', valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'post_promo_plats',
    name: 'Promo restaurant',
    type: 'reseaux',
    format: 'carre',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: 's', layers: [
        _b(0, 0, 200, 200, fill: 's', gradient: 'p', gAngle: 90),
        _b(150, -30, 90, 150, fill: '#FF2E9E48', oval: true),
        _b(-50, 140, 110, 110, fill: '#FF2E9E48', oval: true),
        _i(-10, 40, 80, 100, tag: 'photo', fit: 'contain', hint: 'Plat vedette'),
        _t('Restaurant', 30, 4, 140, 22, font: 'Pacifico', size: 14, color: 'w', align: 1, stroke: 'p', strokeWidth: 0.6, tag: 'titre'),
        _t(_org(s), 70, 28, 60, 10, font: 'KaushanScript', size: 6, color: 'w', bg: '#FF2E9E48', radius: 4, align: 1, valign: 0.5, tag: 'org'),
        for (var k = 0; k < 3; k++) ...[
          _b(50, 46 + k * 38.0, 140, 34, fill: 'w', radius: 8),
          _t(['Poulet', 'Poisson', 'Riz gras'][k], 56, 48 + k * 38.0, 60, 18, size: 10, bold: true, color: 'p', tag: 'plat${k + 1}'),
          _t(['braisé', 'braisé', 'au poulet'][k], 56, 64 + k * 38.0, 60, 10, size: 5, color: 'p', tag: 'plat${k + 1}_detail'),
          _i(122, 46 + k * 38.0, 66, 34, fit: 'contain', tag: 'plat${k + 1}_photo'),
        ],
        _t('Accompagnement', 128, 162, 60, 8, size: 3.6, bold: true, color: '#FF2E9E48', bg: 'w', radius: 4, align: 1, tag: 'accomp_titre'),
        _t('Frites · Attiéké', 124, 170, 70, 18, size: 6, bold: true, color: 'w', bg: '#FF2E9E48', radius: 6, align: 1, valign: 0.5, tag: 'accomp'),
        _t(_phone(s), 10, 182, 100, 12, size: 6, bold: true, color: 'w', tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'post_merci',
    name: 'Merci pour votre confiance',
    type: 'reseaux',
    format: 'carre',
    palette: 'Ciel',
    build: (s) => [
      StudioPage(background: 's', layers: [
        _b(0, 0, 200, 200, fill: 's', gradient: 'p', gAngle: 135),
        _i(8, 8, 60, 18, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('Merci pour votre', 20, 34, 160, 18, size: 11, color: 'w', align: 1, tag: 'titre1'),
        _t('Confiance', 20, 52, 160, 26, size: 18, bold: true, color: '#FF0D3B66', align: 1, tag: 'titre2'),
        _b(60, 80, 80, 2.5, fill: '#FFFDD835', rot: -2),
        _i(10, 88, 180, 80, tag: 'photo', fit: 'contain', hint: 'Image (poignée de main, produit…)'),
        _c('valide', 160, 70, 24, color: 'w', bg: 'p', tag: 'deco1'),
        _c('valide', 10, 140, 20, color: 'w', bg: 'p', tag: 'deco2'),
        _b(16, 174, 168, 18, fill: 'i', radius: 9),
        _c('email', 22, 177, 12, color: 'w', tag: 'email_ico'),
        _t(_email(s), 36, 176, 68, 14, size: 3.6, color: 'w', valign: 0.5, tag: 'email'),
        _c('telephone', 106, 177, 12, color: 'w', tag: 'phone_ico'),
        _t(_phone(s), 120, 176, 62, 14, size: 5, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'post_produit',
    name: 'Produit en vedette',
    type: 'reseaux',
    format: 'carre',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: '#FFF1F8E9', layers: [
        _b(120, 10, 74, 180, fill: 'p', radius: 30),
        _i(112, 20, 84, 170, tag: 'photo', fit: 'contain', hint: 'Produit (bouteille, sac…)'),
        _i(30, 6, 36, 36, tag: 'logo', fit: 'contain', circle: true, hint: 'Logo'),
        _t(_org(s), 6, 44, 100, 22, font: 'Bangers', size: 15, color: 'p', align: 1, tag: 'org'),
        for (var k = 0; k < 4; k++) _i(8 + (k % 2) * 50.0, 70 + (k ~/ 2) * 44.0, 48, 42, radius: 3, tag: 'galerie${k + 1}'),
        _b(6, 160, 104, 22, fill: '#FF3E2723', radius: 4),
        ..._list(_svc(s, def: const ['Cocktail', 'Bissap', 'Gingembre', 'Jus de fruits']).take(4).toList(), 10, 162, 50, step: 9, size: 3.6, color: 'w', iconColor: 'w'),
        _t(_phone(s), 8, 186, 104, 12, size: 6.4, bold: true, color: 'i', tag: 'phone'),
      ]),
    ],
  ),

  // ===== Bannières =====
  CreationTemplate(
    id: 'banniere_beaute',
    name: 'Institut de beauté',
    type: 'banniere',
    format: 'bandeau',
    palette: 'Wax rose',
    build: (s) => [
      StudioPage(background: '#FFFDF1F5', layers: [
        _i(0, 0, 140, 200, tag: 'photo', hint: 'Photo principale'),
        _i(150, 8, 46, 46, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_slogan(s).toUpperCase(), 200, 8, 260, 12, size: 8, color: 'p', tag: 'slogan'),
        _t(_org(s), 200, 20, 300, 46, font: 'DMSerifDisplay', size: 30, color: 'p', tag: 'org'),
        _t('SOINS  •  BEAUTÉ  •  DÉTENTE  •  CONFIANCE', 160, 70, 330, 14, size: 8, bold: true, color: 'w', bg: 'p', radius: 7, align: 1, valign: 0.5, tag: 'mots'),
        for (var k = 0; k < 6; k++) ...[
          _i(150 + k * 72.0, 92, 66, 66, radius: 8, stroke: 'w', strokeWidth: 2, tag: 'galerie${k + 1}'),
          _t(_pick(_svc(s, def: const ['Pédicure', 'Manucure', 'Soins visage', 'Gommage', 'Massage', 'Vernis gel']), k), 150 + k * 72.0, 152, 66, 12,
              size: 5, bold: true, color: 'w', bg: 'p', radius: 4, align: 1, valign: 0.5, upper: true, tag: 'service${k + 1}'),
        ],
        _t('Révélez la plus belle version de vous-même !', 500, 8, 94, 40, font: 'KaushanScript', size: 7, color: 'w', bg: 'p', radius: 6, align: 1, valign: 0.5, rot: -6, tag: 'accroche'),
        ..._list(const ['Professionnalisme', 'Hygiène garantie', 'Détente assurée', 'Résultats visibles'], 505, 56, 90, step: 10, size: 5, bold: true, iconColor: 'p', tag: 'atout'),
        _b(0, 172, 600, 28, fill: 'p'),
        _c('adresse', 10, 178, 16, color: 'w', tag: 'addr_ico'),
        _t(_addr(s), 30, 176, 130, 20, size: 7, color: 'w', valign: 0.5, tag: 'addr'),
        _t('Une pause beauté, un grand bien pour vous !', 180, 176, 240, 20, font: 'KaushanScript', size: 9, color: 'w', align: 1, valign: 0.5, tag: 'phrase'),
        _c('telephone', 430, 178, 16, color: 'w', tag: 'phone_ico'),
        _t(_phone(s), 450, 176, 145, 20, size: 9, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'banniere_boutique',
    name: 'Boutique et articles',
    type: 'banniere',
    format: 'bandeau',
    palette: 'Terre',
    build: (s) => [
      StudioPage(background: '#FFFFF5E0', layers: [
        _i(6, 6, 60, 40, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 70, 6, 240, 40, font: 'AbrilFatface', size: 26, color: 'p', tag: 'org'),
        ..._list(_svc(s, def: const ['Sacs pour dames', 'Chaussures et baskets', 'Habits hommes', 'Parfums', 'Jeans']).take(6).toList(), 12, 52, 160,
            step: 11, size: 5.4, bold: true, iconColor: 's'),
        _t('QUALITÉ\nPREMIUM', 180, 60, 50, 50, size: 7, bold: true, color: 'w', bg: 's', radius: 25, align: 1, valign: 0.5, rot: -10, tag: 'badge'),
        _i(240, 8, 250, 125, tag: 'photo', fit: 'contain', hint: 'Vos articles'),
        _i(500, 8, 90, 60, radius: 6, stroke: 's', strokeWidth: 1.5, tag: 'galerie_a'),
        _i(500, 74, 90, 60, radius: 6, stroke: 's', strokeWidth: 1.5, tag: 'galerie_b'),
        _b(0, 132, 600, 38, fill: 's'),
        for (var k = 0; k < 6; k++) _i(6 + k * 62.0, 136, 58, 30, radius: 3, stroke: 'w', strokeWidth: 1, tag: 'galerie${k + 1}'),
        _b(0, 172, 600, 28, fill: 'p'),
        _c('telephone', 10, 176, 18, color: 'p', bg: 'w', tag: 'phone_ico'),
        _t(_phone(s), 32, 175, 200, 22, size: 9, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
        _c('adresse', 300, 176, 18, color: 'p', bg: 'w', tag: 'addr_ico'),
        _t(_addr(s), 322, 175, 270, 22, size: 8, bold: true, italic: true, color: 'w', valign: 0.5, upper: true, tag: 'addr'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'banniere_fastfood',
    name: 'Fast-food',
    type: 'banniere',
    format: 'bandeau',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 600, 140, fill: 's', gradient: 'w', gAngle: 0),
        _i(0, 0, 140, 170, tag: 'photo', fit: 'contain', hint: 'Cuisinier(ère)'),
        _i(10, 140, 110, 56, tag: 'logo', fit: 'contain', circle: true, hint: 'Logo'),
        _t(_org(s), 160, 6, 220, 66, font: 'Bangers', size: 28, color: '#FFC62828', align: 1, stroke: 'w', strokeWidth: 0.8, tag: 'org'),
        _t(_slogan(s), 200, 72, 140, 16, size: 7, bold: true, color: 'w', bg: '#FFC62828', radius: 8, align: 1, valign: 0.5, tag: 'slogan'),
        _b(400, 8, 190, 76, fill: '#FFC62828', radius: 8, rot: -2),
        _t(_svc(s, def: const ['Hamburger', 'Sandwich poulet', 'Alloco et brochettes', 'Poulet braisé', 'Pizza, salades…']).take(5).map((e) => '»  $e').join('\n'),
            410, 12, 176, 68, size: 5.6, bold: true, color: 'w', rot: -2, tag: 'services'),
        _b(0, 140, 600, 60, fill: '#FF424242'),
        for (var k = 0; k < 4; k++) _i(150 + k * 112.0, 92, 104, 72, radius: 14, stroke: 'w', strokeWidth: 2.5, tag: 'galerie${k + 1}'),
        _t('${_phone(s)}', 160, 170, 170, 22, size: 9, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
        _t(_addr(s), 380, 170, 200, 22, size: 6.4, bold: true, color: 'i', bg: 'w', radius: 4, valign: 0.5, tag: 'addr'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'banderole_evenement',
    name: 'Banderole événement',
    type: 'banniere',
    format: 'banniere',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _p('kente', 0, 0, 1500, 40, size: 30),
        _p('kente', 0, 460, 1500, 40, size: 30),
        _i(40, 80, 300, 300, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _i(1160, 80, 300, 300, tag: 'logo2', fit: 'contain', hint: 'Logo partenaire'),
        _t(_org(s).toUpperCase(), 360, 60, 780, 80, size: 50, bold: true, color: 'p', align: 1, tag: 'org'),
        _t('GRANDE CÉRÉMONIE', 360, 150, 780, 130, font: 'Anton', size: 100, color: 'a', align: 1, tag: 'titre'),
        _t(_slogan(s), 360, 290, 780, 60, size: 34, italic: true, color: 'i', align: 1, tag: 'slogan'),
        _t('Samedi 12 décembre · 9 h · ${_addr(s)}', 360, 370, 780, 60, size: 30, bold: true, color: 'w', bg: 'p', radius: 30, align: 1, valign: 0.5, tag: 'date'),
      ]),
    ],
  ),

  // ===== Étiquettes de produits =====
  CreationTemplate(
    id: 'etiquette_boisson',
    name: 'Boisson locale',
    type: 'etiquette',
    format: 'etiquette',
    palette: 'Saveurs',
    build: (s) => [
      StudioPage(background: '#FFFFF8E7', layers: [
        _b(0, 0, 70, 80, fill: '#FF7B1E1E'),
        _b(55, -20, 40, 120, fill: '#FFFFF8E7', oval: true),
        _b(58, -20, 4, 120, fill: '#FFB71C1C', rot: 8),
        _t('• Sain   • Naturel\n• 100 % bio', 6, 10, 48, 18, size: 3.2, bold: true, color: 'w', bg: '#33FFFFFF', radius: 3, valign: 0.5, tag: 'atouts'),
        _c('telephone', 6, 34, 6, color: 'w', tag: 'phone_ico'),
        _t(_phone(s), 13, 34, 42, 6, size: 3, bold: true, color: 'w', valign: 0.5, tag: 'phone'),
        _bc('619000000000', 6, 50, 40, 22, tag: 'code'),
        _i(72, 6, 30, 30, tag: 'logo', fit: 'contain', circle: true, hint: 'Logo'),
        _t('Spécial', 104, 4, 60, 10, font: 'Pacifico', size: 6, color: '#FF7B1E1E', tag: 'mention'),
        _t(_org(s), 100, 14, 64, 22, font: 'Lobster', size: 13, color: '#FFB71C1C', tag: 'org'),
        _t(_slogan(s), 100, 36, 64, 8, size: 4, bold: true, color: 'i', tag: 'slogan'),
        _i(80, 46, 80, 32, tag: 'photo', fit: 'contain', hint: 'Fruits, ingrédients'),
        _b(166, 6, 30, 68, fill: '#FF7B1E1E', radius: 8),
        _t('100 %\nNATUREL', 168, 10, 26, 16, size: 3.2, bold: true, color: 'w', align: 1, tag: 'naturel'),
        _t('Agiter avant de servir. Servir frais.', 168, 30, 26, 22, size: 2.4, color: 'w', align: 1, tag: 'conseil'),
        _t('33 cl', 168, 58, 26, 12, size: 6, bold: true, color: 'w', align: 1, tag: 'volume'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'etiquette_produit_local',
    name: 'Produit local (ingrédients)',
    type: 'etiquette',
    format: 'etiquette',
    palette: 'Kente',
    build: (s) => [
      StudioPage(background: '#FFFFFBF0', layers: [
        _b(0, 0, 200, 64, fill: '#FFFFF3C4', gradient: 'w', gAngle: 0),
        _i(4, 4, 34, 18, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('Poudre de', 8, 18, 60, 8, font: 'GreatVibes', size: 6, color: 'i', tag: 'mention'),
        _t(_org(s), 6, 26, 84, 14, font: 'Poppins', size: 10, bold: true, color: 'p', stroke: 'w', strokeWidth: 0.4, tag: 'org'),
        _i(10, 40, 70, 24, tag: 'photo', fit: 'contain', hint: 'Produit'),
        _t('LES BIENFAITS', 132, 3, 40, 5, size: 2.6, bold: true, color: 'w', bg: 'p', radius: 2.5, align: 1, tag: 'bienfaits_titre'),
        _t('Décrivez ici les qualités de votre produit : naturel, riche en vitamines, bon pour la santé…', 96, 9, 100, 15,
            size: 2.4, color: 'i', bg: 'w', radius: 2, tag: 'bienfaits'),
        _t('MODE D\'EMPLOI', 132, 26, 40, 5, size: 2.6, bold: true, color: 'w', bg: 'p', radius: 2.5, align: 1, tag: 'emploi_titre'),
        _t('Expliquez ici comment utiliser le produit.', 96, 32, 100, 12, size: 2.4, color: 'i', bg: 'w', radius: 2, tag: 'emploi'),
        _t('À consommer avant : Juillet 2027', 96, 47, 100, 7, size: 3, bold: true, italic: true, color: 'p', tag: 'dlc'),
        _b(0, 64, 200, 16, fill: 'w'),
        _b(0, 63, 200, 1.2, fill: 'p'),
        _t('100 % naturel · Poids net : 1 kg\nProduit au Burkina Faso', 4, 65, 60, 14, size: 2.6, bold: true, valign: 0.5, tag: 'poids'),
        _c('valide', 70, 66, 10, color: '#FF2E7D32', tag: 'logo_bio'),
        _bc('619000000000', 84, 65, 34, 14, tag: 'code'),
        _q(_qrData(s), 120, 65, 14, tag: 'qr'),
        _t('Service commercial\n${_phone(s)}', 138, 65, 60, 14, size: 2.8, bold: true, align: 2, valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'etiquette_cosmetique',
    name: 'Cosmétique (savon, crème)',
    type: 'etiquette',
    format: 'etiquette',
    palette: 'Terre',
    build: (s) => [
      StudioPage(background: '#FFFFF4EA', layers: [
        _i(140, 0, 60, 80, tag: 'photo', hint: 'Mannequin / produit'),
        _t('01  INGRÉDIENTS', 4, 4, 50, 6, size: 2.8, bold: true, color: 'w', bg: 'p', radius: 3, valign: 0.5, tag: 'ingr_titre'),
        _t('Aloe vera, miel, beurre de karité, huile de coco…', 4, 11, 50, 14, size: 2.3, color: 'i', bg: 'w', radius: 2, tag: 'ingredients'),
        _t('02  UTILISATION', 4, 27, 50, 6, size: 2.8, bold: true, color: 'w', bg: 'p', radius: 3, valign: 0.5, tag: 'util_titre'),
        _t('Appliquer matin et soir sur peau propre.', 4, 34, 50, 14, size: 2.3, color: 'i', bg: 'w', radius: 2, tag: 'utilisation'),
        _bc('619000000000', 4, 52, 28, 14, tag: 'code'),
        _q(_qrData(s), 34, 52, 14, tag: 'qr'),
        _t(_phone(s), 4, 68, 54, 8, size: 3, bold: true, tag: 'phone'),
        _i(72, 2, 40, 18, tag: 'logo', fit: 'contain', circle: true, hint: 'Logo'),
        _t(_org(s), 58, 20, 86, 22, font: 'Bangers', size: 13, color: 'p', align: 1, stroke: 'w', strokeWidth: 0.4, tag: 'org'),
        _t(_slogan(s), 66, 42, 70, 7, size: 3, bold: true, italic: true, color: 'w', bg: 'p', radius: 3.5, align: 1, valign: 0.5, tag: 'slogan'),
        _i(64, 50, 70, 24, tag: 'ingredients_photo', fit: 'contain', hint: 'Ingrédients'),
        _t('Rend la peau douce et éclatante.', 58, 73, 84, 6, size: 2.6, bold: true, align: 1, tag: 'phrase'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'etiquette_farine',
    name: 'Farine / céréales',
    type: 'etiquette',
    format: 'etiquette',
    palette: 'Ciel',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 200, 80, fill: 'w', gradient: '#FFBBDEFB', gAngle: 0),
        _t('100 % NATURELLE SANS SUCRE AJOUTÉ', -32, 36, 72, 6, size: 2.4, bold: true, color: 'p', rot: -90, tag: 'mention_v'),
        _t('Farine de', 10, 4, 60, 8, font: 'GreatVibes', size: 6, color: 'p', tag: 'mention'),
        _t(_org(s), 8, 12, 90, 16, size: 11, bold: true, color: 'p', tag: 'org'),
        _i(10, 30, 80, 28, tag: 'photo', fit: 'contain', hint: 'Produit'),
        _bc('619000000000', 10, 62, 28, 14, tag: 'code'),
        _q(_qrData(s), 40, 62, 14, tag: 'qr'),
        _t('250 g', 58, 62, 18, 8, size: 4, bold: true, color: 'w', bg: 'p', radius: 4, align: 1, valign: 0.5, tag: 'poids'),
        _t('300 F', 76, 62, 18, 8, size: 4, bold: true, color: 'i', bg: 'a', radius: 4, align: 1, valign: 0.5, tag: 'prix'),
        _t('01  COMPOSITION', 104, 4, 90, 6, size: 2.8, bold: true, color: 'w', bg: 'p', radius: 3, valign: 0.5, tag: 'compo_titre'),
        _t('Mil, soja, arachide, pain de singe, moringa…', 104, 11, 90, 16, size: 2.4, color: 'i', bg: 'w', radius: 2, tag: 'composition'),
        _t('02  MODE D\'UTILISATION', 104, 29, 90, 6, size: 2.8, bold: true, color: 'w', bg: 'p', radius: 3, valign: 0.5, tag: 'mode_titre'),
        _t('Délayer dans l\'eau froide, cuire 5 à 10 minutes à feu doux.', 104, 36, 90, 16, size: 2.4, color: 'i', bg: 'w', radius: 2, tag: 'mode'),
        _t('Service commercial\n${_phone(s)}', 104, 58, 90, 16, size: 3.2, bold: true, color: 'p', valign: 0.5, tag: 'phone'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'etiquette_carree',
    name: 'Étiquette carrée (nectar, pot)',
    type: 'etiquette',
    format: 'etiquette_c',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: '#FFFFE082', layers: [
        _b(0, 0, 100, 100, fill: '#FFFFE082', gradient: '#FFFFB300', gAngle: 90),
        _i(25, 3, 50, 20, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t('Nectar de', 10, 22, 80, 8, size: 5, bold: true, italic: true, color: 'p', align: 1, tag: 'mention'),
        _t(_org(s), 4, 29, 92, 16, size: 12, bold: true, color: 'p', align: 1, stroke: 'w', strokeWidth: 0.5, tag: 'org'),
        _t('Bien agiter avant d\'ouvrir', 10, 45, 80, 6, font: 'GreatVibes', size: 4, color: 'i', align: 1, tag: 'conseil'),
        _i(10, 50, 80, 26, tag: 'photo', fit: 'contain', hint: 'Fruits'),
        _b(0, 76, 100, 24, fill: 'w'),
        _t('Contient\n33 cl', 3, 77, 20, 12, size: 3.4, bold: true, color: 'p', tag: 'volume'),
        _q(_qrData(s), 48, 77, 12, tag: 'qr'),
        _bc('619000000000', 62, 77, 34, 12, tag: 'code'),
        _t('INGRÉDIENTS : pulpe de fruit · sucre · eau', 3, 90, 94, 5, size: 2.2, bold: true, color: 'p', bg: '#FFFFE082', radius: 2.5, tag: 'ingredients'),
        _t('Contacts : ${_phone(s)}', 3, 95, 94, 4.5, size: 2.2, align: 1, tag: 'phone'),
      ]),
    ],
  ),

  // ===== Badges =====
  CreationTemplate(
    id: 'badge_identite',
    name: 'Carte d\'identité membre',
    type: 'badge',
    format: 'cr80',
    palette: 'Faso',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 54, 86, fill: 'none', stroke: 'p', strokeWidth: 2.5),
        _i(3, 3, 9, 9, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 13, 3, 38, 9, size: 2.2, bold: true, color: 'i', align: 1, valign: 0.5, tag: 'org'),
        _t('CARTE DE MEMBRE', 6, 14, 42, 5, size: 2.6, bold: true, color: 'w', bg: '#FFC2185B', radius: 2.5, align: 1, valign: 0.5, tag: 'titre'),
        _i(12, 21, 30, 30, tag: 'photo', stroke: 'p', strokeWidth: 0.8, radius: 2, hint: 'Photo'),
        _t(_name(s), 3, 52, 48, 7, size: 2.8, bold: true, color: 'i', align: 1, upper: true, tag: 'name'),
        _t(_role(s), 6, 59, 42, 5, size: 2.4, bold: true, color: 'w', bg: '#FFC2185B', radius: 2.5, align: 1, valign: 0.5, upper: true, tag: 'role'),
        _t('SERVICE : …\nMATRICULE : …\nTÉL : ${_phone(s)}', 4, 66, 46, 16, size: 2.2, bold: true, color: 'p', tag: 'details'),
      ]),
      StudioPage(background: 'w', layers: [
        _b(0, 0, 54, 86, fill: 'none', stroke: 'p', strokeWidth: 2.5),
        _faded(_i(7, 18, 40, 40, tag: 'logo_fond', fit: 'contain', hint: 'Logo en fond'), 0.2),
        _t('Le titulaire de cette carte, dont le nom et la photo figurent au recto, est membre de :', 4, 5, 46, 14, size: 2.2, align: 1, tag: 'texte1'),
        _t(_org(s).toUpperCase(), 4, 20, 46, 10, size: 2.8, bold: true, align: 1, tag: 'org_v'),
        _t('En cas de perte, merci de la retourner à l\'adresse ci-dessous.\n${_addr(s)}', 4, 34, 46, 18, size: 2.1, align: 1, tag: 'texte2'),
        _t('Signature du responsable', 4, 60, 46, 5, size: 2, italic: true, align: 1, tag: 'signature'),
        _bc('619000000000', 7, 68, 40, 14, tag: 'code'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'badge_evenement',
    name: 'Badge événement',
    type: 'badge',
    format: 'a6',
    palette: 'Violet',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(40, 8, 25, 18, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 6, 28, 93, 12, size: 5, bold: true, color: 'i', align: 1, tag: 'org'),
        _t('présente', 6, 40, 93, 6, size: 3.4, color: 'i', align: 1, spacing: 1, tag: 'presente'),
        _t('Comité', 6, 50, 93, 20, font: 'Bangers', size: 16, color: 'p', align: 1, stroke: 's', strokeWidth: 0.5, tag: 'titre'),
        _t('d\'organisation', 10, 70, 85, 11, size: 6, bold: true, color: 'w', bg: 'p', radius: 5, align: 1, valign: 0.5, tag: 'sous_titre'),
        _t('2026', 6, 82, 93, 20, font: 'Bangers', size: 16, color: 's', align: 1, stroke: 'p', strokeWidth: 0.4, tag: 'annee'),
        _t(_name(s), 6, 104, 93, 10, size: 5, bold: true, align: 1, upper: true, tag: 'name'),
        _b(-20, 118, 145, 40, fill: 'p', rot: -8),
        _b(-20, 115, 145, 3, fill: 's', rot: -8),
        _t('Bienvenue à tous !', 10, 128, 85, 10, size: 4.4, italic: true, bold: true, color: 's', align: 1, rot: -8, tag: 'bienvenue'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'badge_pro',
    name: 'Carte professionnelle',
    type: 'badge',
    format: 'cr80',
    palette: 'Lagune',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(-10, -20, 80, 40, fill: 'p', rot: -12),
        _t('CARTE', 4, 3, 46, 8, size: 5.4, bold: true, color: 'w', tag: 'titre1'),
        _t('PROFESSIONNELLE', 4, 10, 46, 5, size: 2.8, bold: true, color: 'w', tag: 'titre2'),
        _i(12, 20, 30, 30, circle: true, tag: 'photo', stroke: 'p', strokeWidth: 1.2, hint: 'Photo'),
        _c('travail', 4, 53, 5, color: 'w', bg: 'p', tag: 'name_ico'),
        _t(_name(s), 10, 52, 42, 7, size: 2.8, bold: true, valign: 0.5, tag: 'name'),
        _c('etoile', 4, 61, 5, color: 'w', bg: 'p', tag: 'role_ico'),
        _t(_role(s), 10, 60, 42, 7, size: 2.4, bold: true, valign: 0.5, tag: 'role'),
        _c('sante', 4, 69, 5, color: 'w', bg: 'p', tag: 'sang_ico'),
        _t('Groupe sanguin : O+', 10, 68, 42, 7, size: 2.4, bold: true, valign: 0.5, tag: 'sang'),
        _t('CETTE CARTE EST STRICTEMENT PERSONNELLE', 0, 79, 54, 7, size: 1.7, bold: true, color: 'w', bg: 'p', align: 1, valign: 0.5, tag: 'mention'),
      ]),
    ],
  ),

  // ===== Porte-clés (3,5 × 4,5 cm) =====
  CreationTemplate(
    id: 'porte_cle_diplome',
    name: 'Félicitations diplôme',
    type: 'porte_cle',
    format: 'porte_cle',
    palette: 'Bleu pro',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'p', layers: [
        _i(14, 8, 21, 30, tag: 'photo', fit: 'cover', hint: 'Photo'),
        _t('FÉLICITATIONS', 1, 1.5, 33, 4, size: 2.4, bold: true, color: 's', tag: 'titre'),
        _t('Diplôme\nde fin d\'études', 1, 6, 15, 8, size: 1.8, bold: true, color: 'w', tag: 'occasion'),
        _t('Le 8 août', 1, 16, 14, 3.5, size: 1.4, color: 'i', bg: 'w', radius: 1.5, align: 1, tag: 'date'),
        _t(_name(s), 1, 36, 33, 6, size: 2.6, bold: true, color: 'w', bg: 'i', radius: 1.5, align: 1, valign: 0.5, upper: true, tag: 'name'),
        _t('De la part de la famille', 1, 42, 33, 2.6, size: 1.2, color: 'w', align: 1, tag: 'signature'),
      ]),
      StudioPage(background: 'p', layers: [
        _i(4, 4, 27, 30, tag: 'photo', hint: 'Photo'),
        _t(_name(s), 1, 36, 33, 6, size: 2.6, bold: true, color: 'i', bg: 's', radius: 1.5, align: 1, valign: 0.5, upper: true, tag: 'name_v'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'porte_cle_logo',
    name: 'Logo publicitaire',
    type: 'porte_cle',
    format: 'porte_cle',
    palette: 'Faso',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _p('kente', 0, 0, 35, 5, size: 4),
        _i(5, 7, 25, 22, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s), 1, 30, 33, 7, size: 3, bold: true, color: 'p', align: 1, tag: 'org'),
        _t(_phone(s), 1, 37, 33, 4, size: 1.8, align: 1, tag: 'phone'),
        _p('kente', 0, 41, 35, 4, size: 4),
      ]),
      StudioPage(background: 'p', layers: [
        _q(_qrData(s), 7.5, 6, 20, color: 'i', tag: 'qr'),
        _t(_slogan(s), 1, 29, 33, 12, size: 2.2, bold: true, color: 'w', align: 1, tag: 'slogan'),
      ]),
    ],
  ),

  // ===== Dépliants (A4 paysage, 3 volets, recto + verso) =====
  CreationTemplate(
    id: 'depliant_entreprise',
    name: 'Dépliant entreprise',
    type: 'depliant',
    format: 'a4l',
    palette: 'Nuit',
    pageNames: ['Extérieur', 'Intérieur'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        // Volet intérieur rabattu (gauche), dos (milieu), couverture (droite).
        _b(0, 0, 99, 210, fill: '#FFF2F2F2'),
        _t('QUI SOMMES-NOUS ?', 15, 12, 70, 9, size: 4.2, bold: true, color: 'i', bg: 's', radius: 4.5, align: 1, valign: 0.5, tag: 'qui_titre'),
        _t('Présentez ici votre entreprise : votre histoire, votre savoir-faire, vos domaines d\'activité et ce qui vous rend unique.', 8, 26, 84, 60,
            size: 3.6, color: 'i', align: 1, tag: 'qui'),
        _t('NOTRE MISSION', 20, 96, 60, 9, size: 4.2, bold: true, color: 'i', bg: 's', radius: 4.5, align: 1, valign: 0.5, tag: 'mission_titre'),
        _t('Décrivez votre mission et vos engagements envers vos clients.', 8, 110, 84, 40, size: 3.6, color: 'i', align: 1, tag: 'mission'),
        _i(10, 156, 78, 46, radius: 3, tag: 'galerie1'),
        _b(99, 0, 99, 210, fill: 'p'),
        _t('CONTACT & RENDEZ-VOUS', 108, 12, 80, 9, size: 4, bold: true, color: 'i', bg: 's', radius: 4.5, align: 1, valign: 0.5, tag: 'contact_titre'),
        _t('Contactez-nous dès aujourd\'hui pour un partenariat de confiance.', 106, 28, 86, 20, size: 3.8, color: 'w', tag: 'contact_texte'),
        ..._contacts(s, 106, 54, 86, size: 3.4, step: 9, color: 'w', iconColor: 's', web: true),
        _t('SCANNEZ-MOI', 128, 104, 42, 7, size: 3.4, bold: true, color: 'w', align: 1, tag: 'scan'),
        _q(_qrData(s), 128, 112, 42, color: 'i', tag: 'qr'),
        for (var k = 0; k < 4; k++) _i(106 + k * 21.5, 168, 19, 19, circle: true, tag: 'galerie${k + 2}', stroke: 's', strokeWidth: 0.6),
        _b(198, 0, 99, 210, fill: 'p', gradient: '#FF1F2A44', gAngle: 90),
        _i(220, 8, 54, 20, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 204, 32, 87, 16, size: 8, bold: true, color: 'w', align: 1, tag: 'org'),
        _t(_slogan(s), 204, 50, 87, 10, size: 3.8, color: 's', align: 1, tag: 'slogan'),
        _t('BÂTIR L\'AVENIR AVEC EXCELLENCE', 204, 64, 87, 20, size: 5.4, bold: true, color: 'w', align: 1, tag: 'accroche'),
        _i(206, 90, 83, 100, tag: 'photo', fit: 'contain', hint: 'Photo'),
        _t('Depuis 2020 · ${_addr(s)}', 204, 194, 87, 10, size: 3.2, color: 'w', bg: '#33FFFFFF', radius: 5, align: 1, valign: 0.5, tag: 'depuis'),
      ]),
      StudioPage(background: 'w', layers: [
        for (var k = 0; k < 3; k++) ...[
          _t(['NOS SERVICES', 'NOS ATOUTS', 'NOS RÉALISATIONS'][k], 8 + k * 99.0, 10, 83, 10, size: 4.6, bold: true, color: 'w', bg: 'p', radius: 5, align: 1, valign: 0.5, tag: 'volet${k + 1}_titre'),
          _i(10 + k * 99.0, 26, 79, 60, radius: 3, tag: 'volet${k + 1}_photo'),
          ..._list(k == 0 ? _svc(s).take(6).toList() : ['Point fort 1', 'Point fort 2', 'Point fort 3', 'Point fort 4'], 10 + k * 99.0, 94, 79,
              step: 12, size: 3.8, iconColor: 's', tag: 'volet${k + 1}_l'),
          _b(99 + k * 99.0, 10, 0.3, 190, fill: '#22000000'),
        ],
      ]),
    ],
  ),
  CreationTemplate(
    id: 'depliant_ecole',
    name: 'Dépliant d\'inscription (école)',
    type: 'depliant',
    format: 'a4l',
    palette: 'Ciel',
    pageNames: ['Extérieur', 'Intérieur'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _t('PLACES DISPONIBLES', 8, 10, 83, 9, size: 4.2, bold: true, color: 'w', bg: 'p', radius: 4, align: 1, valign: 0.5, tag: 'places_titre'),
        _t('Maternelle, primaire, collège et lycée. Un cadre sain, des enseignants qualifiés et un suivi personnalisé.', 8, 24, 83, 40, size: 3.6, tag: 'places'),
        ..._list(const ['Cadre agréable', 'Enseignants qualifiés', 'Suivi des élèves', 'Activités sportives'], 8, 70, 83, step: 10, size: 3.6, iconColor: '#FF2E9E48'),
        _i(8, 118, 83, 60, radius: 3, tag: 'plan', hint: 'Plan d\'accès'),
        _t('Inscriptions : ${_phone(s)}', 8, 184, 83, 14, size: 4, bold: true, color: 'w', bg: 'p', radius: 4, align: 1, valign: 0.5, tag: 'phone'),
        _b(99, 0, 99, 210, fill: '#FFE3F2FD'),
        _t('CALENDRIER DES INSCRIPTIONS', 104, 10, 89, 9, size: 3.8, bold: true, color: 'w', bg: 'p', radius: 4, align: 1, valign: 0.5, tag: 'cal_titre'),
        for (var k = 0; k < 4; k++) ...[
          _c('horaires', 106, 26 + k * 22.0, 12, color: 'w', bg: 's', tag: 'etape${k + 1}_ico'),
          _t(['Dépôt des dossiers : …', 'Tests d\'entrée : …', 'Résultats : …', 'Rentrée : …'][k], 120, 26 + k * 22.0, 72, 12, size: 3.6, bold: true, valign: 0.5, tag: 'etape${k + 1}'),
        ],
        _q(_qrData(s), 128, 120, 40, tag: 'qr'),
        _t(_web(s), 104, 164, 89, 8, size: 3.4, bold: true, color: 'p', align: 1, tag: 'web'),
        _b(198, 0, 99, 210, fill: 'p'),
        _i(220, 8, 54, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 204, 40, 87, 16, size: 7, bold: true, color: 'w', align: 1, tag: 'org'),
        _t('INSCRIPTIONS OUVERTES', 206, 58, 83, 12, size: 5, bold: true, color: 'i', bg: 'a', radius: 6, align: 1, valign: 0.5, tag: 'accroche'),
        _i(206, 76, 83, 90, radius: 4, tag: 'photo', hint: 'Élèves'),
        _t('Année scolaire 2026-2027', 204, 172, 87, 10, size: 4.4, bold: true, color: 'w', align: 1, tag: 'annee'),
        _t(_slogan(s), 204, 184, 87, 14, size: 3.4, italic: true, color: 's', align: 1, tag: 'slogan'),
      ]),
      StudioPage(background: 'w', layers: [
        for (var k = 0; k < 3; k++) ...[
          _t(['NOS FONDATEURS', 'NOS INSTALLATIONS', 'NOS PROGRAMMES'][k], 8 + k * 99.0, 10, 83, 10, size: 4.4, bold: true, color: 'w', bg: 'p', radius: 5, align: 1, valign: 0.5, tag: 'volet${k + 1}_titre'),
          for (var j = 0; j < 4; j++) _i(10 + k * 99.0 + (j % 2) * 40.0, 26 + (j ~/ 2) * 42.0, 38, 38, radius: 3, tag: 'volet${k + 1}_photo${j + 1}'),
          ..._list(['Élément 1', 'Élément 2', 'Élément 3', 'Élément 4', 'Élément 5'], 10 + k * 99.0, 116, 79, step: 16, size: 3.8, iconColor: 'a', tag: 'volet${k + 1}_l'),
        ],
      ]),
    ],
  ),

  // ===== Couverture de cahier (A5) =====
  CreationTemplate(
    id: 'cahier_photo',
    name: 'Cahier personnalisé',
    type: 'cahier',
    format: 'a5',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: '#FFE3F2FD', layers: [
        _i(0, 0, 148, 140, tag: 'photo', hint: 'Photo de l\'élève'),
        _i(6, 6, 22, 22, tag: 'logo', fit: 'contain', circle: true, hint: 'Logo'),
        _b(-10, 128, 170, 10, fill: 'a', rot: -6),
        _b(-10, 132, 170, 10, fill: 'p', rot: -6),
        _b(0, 138, 148, 72, fill: 'w'),
        _b(0, 196, 148, 14, fill: 'p'),
        _t(_name(s), 6, 118, 136, 20, font: 'KaushanScript', size: 13, color: 'p', align: 1, stroke: 'w', strokeWidth: 0.6, tag: 'name'),
        _t('CLASSE DE …', 40, 140, 68, 7, size: 3.2, bold: true, color: 'w', bg: 'p', radius: 3.5, align: 1, valign: 0.5, tag: 'classe'),
        _b(8, 150, 132, 42, fill: 'none', radius: 5, stroke: 'p', strokeWidth: 0.5),
        _t('NOM : ………………………………\nÉCOLE : ………………………………\nCLASSE : ……………………………\nMATIÈRE : …………………………', 12, 152, 106, 38, size: 3.6, lineHeight: 1.5, tag: 'lignes'),
        _t('100\npages', 120, 172, 18, 18, size: 3.2, bold: true, color: 'w', bg: 'a', radius: 9, align: 1, valign: 0.5, tag: 'pages'),
      ]),
    ],
  ),

  // ===== Invitations =====
  CreationTemplate(
    id: 'invitation_conference',
    name: 'Invitation officielle',
    type: 'invitation',
    format: 'a5l',
    palette: 'Kente',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 210, 148, fill: '#FFFFF59D', gradient: 'w', gAngle: 45),
        _i(8, 6, 30, 16, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 40, 8, 120, 10, size: 3.6, bold: true, spacing: 1, tag: 'org'),
        _t('INVITATION', 30, 24, 150, 18, size: 12, bold: true, color: 'i', align: 1, tag: 'titre'),
        _b(80, 42, 50, 0.8, fill: 'i'),
        _t('${_org(s)} a le plaisir de vous inviter à prendre part à sa grande conférence, placée sous le thème : « Votre thème ici ». '
            'Elle se tiendra le samedi 29 novembre, de 8 h à 16 h, à ${_addr(s)}.', 16, 48, 178, 40, size: 4, align: 1, lineHeight: 1.4, tag: 'texte'),
        _t('Cette rencontre sera un cadre privilégié d\'échanges et de partage d\'expériences.', 16, 90, 178, 14, size: 3.6, align: 1, tag: 'texte2'),
        _t('Nous serions honorés de compter sur votre présence.', 10, 108, 190, 16, font: 'GreatVibes', size: 9, align: 1, tag: 'formule'),
        _t('RSVP : ${_phone(s)}', 10, 130, 190, 8, size: 3.4, bold: true, align: 1, tag: 'rsvp'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'invitation_mariage',
    name: 'Faire-part de mariage',
    type: 'invitation',
    format: 'a5',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: '#FFFFFDF7', layers: [
        _b(6, 6, 136, 198, fill: 'none', stroke: 's', strokeWidth: 0.8, radius: 3),
        _b(9, 9, 130, 192, fill: 'none', stroke: 's', strokeWidth: 0.3, radius: 2),
        _t('Les familles … et …\nont la joie de vous annoncer le mariage de', 14, 16, 120, 22, size: 3.8, align: 1, tag: 'familles'),
        _i(44, 40, 60, 60, circle: true, stroke: 's', strokeWidth: 1, tag: 'photo', hint: 'Photo du couple'),
        _t('Awa & Moussa', 10, 104, 128, 24, font: 'GreatVibes', size: 16, color: 's', align: 1, tag: 'maries'),
        _t('SAMEDI 12 DÉCEMBRE 2026', 14, 130, 120, 8, size: 4.4, bold: true, spacing: 1.5, align: 1, tag: 'date'),
        _t('Cérémonie à 10 h · ${_addr(s)}\nRéception à 19 h', 14, 140, 120, 18, size: 3.6, align: 1, tag: 'lieu'),
        _t('Votre présence nous honorera.', 14, 164, 120, 12, font: 'GreatVibes', size: 7, color: 's', align: 1, tag: 'formule'),
        _t('Contact : ${_phone(s)}', 14, 184, 120, 8, size: 3, align: 1, tag: 'contact'),
      ]),
    ],
  ),

  // ===== Tickets =====
  CreationTemplate(
    id: 'ticket_evenement',
    name: 'Ticket d\'entrée',
    type: 'ticket',
    format: 'ticket',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: '#FFF1F8E9', layers: [
        _i(0, 10, 45, 60, tag: 'photo', fit: 'contain', hint: 'Personnage / affiche'),
        _i(48, 3, 30, 10, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 48, 13, 80, 10, size: 5, bold: true, color: 'p', tag: 'org'),
        _t('GRANDE FÊTE', 46, 22, 86, 22, font: 'Bangers', size: 15, color: 's', stroke: 'p', strokeWidth: 0.5, tag: 'titre'),
        _t('Musique, jeux, danse, concours et beaucoup plus !', 48, 46, 80, 10, size: 2.8, tag: 'programme'),
        _t('${_addr(s)}', 48, 58, 80, 8, size: 2.8, bold: true, color: 'p', tag: 'lieu'),
        _t('1er OCT.\n12 H', 132, 16, 20, 24, size: 4.4, bold: true, color: 'w', bg: 'p', radius: 2, align: 1, valign: 0.5, tag: 'date'),
        _b(156, 0, 0.6, 70, fill: '#66000000'),
        _b(157, 0, 43, 70, fill: 'p'),
        _t('TICKET', 157, 6, 43, 10, size: 6, bold: true, color: 'w', align: 1, tag: 'ticket'),
        _t('1 000 F', 157, 18, 43, 24, font: 'Anton', size: 11, color: 'w', align: 1, valign: 0.5, tag: 'prix'),
        _t('N° 0001', 157, 52, 43, 8, size: 4, bold: true, color: 's', align: 1, tag: 'numero'),
      ]),
    ],
  ),

  // ===== Roll-up =====
  CreationTemplate(
    id: 'rollup_conference',
    name: 'Roll-up conférence',
    type: 'rollup',
    format: 'rollup',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(40, 14, 60, 60, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _i(112, 14, 60, 60, tag: 'logo2', fit: 'contain', hint: 'Logo 2'),
        _t(_org(s).toUpperCase(), 10, 82, 192, 30, size: 11, bold: true, color: '#FF8E1B1B', align: 1, tag: 'org'),
        _t(_slogan(s), 10, 114, 192, 18, size: 7, bold: true, color: 'p', align: 1, tag: 'slogan'),
        _t('20\n26', 40, 140, 132, 120, font: 'Anton', size: 50, color: 'p', align: 1, lineHeight: 0.9, tag: 'annee'),
        _t('CONFÉRENCE NATIONALE', 10, 266, 192, 34, size: 12, bold: true, color: 'p', align: 1, tag: 'titre'),
        _t('sur votre grand thème', 10, 300, 192, 14, size: 7, color: 'i', align: 1, tag: 'sous_titre'),
        _t('Thème :', 10, 318, 192, 12, font: 'GreatVibes', size: 8, color: 'a', align: 1, tag: 'theme_titre'),
        _t('ÉCRIVEZ ICI LE THÈME DE LA CONFÉRENCE', 10, 330, 192, 40, size: 8, bold: true, color: '#FF8E1B1B', align: 1, tag: 'theme'),
        _faded(_i(0, 370, 212.5, 110, tag: 'photo', hint: 'Photo du lieu'), 0.7),
        _b(0, 476, 212.5, 24, fill: 'p'),
        _t(_web(s), 10, 480, 192, 16, size: 6, bold: true, color: 'w', align: 1, valign: 0.5, tag: 'web'),
      ]),
    ],
  ),

  // ===== Étole de diplôme (2 bandes) =====
  CreationTemplate(
    id: 'etole_diplome',
    name: 'Étole de promotion',
    type: 'etole',
    format: 'etole',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(20, 0, 120, 850, fill: 'i'),
        _b(160, 0, 120, 850, fill: 'i'),
        _t('Promotion', 30, 120, 100, 40, font: 'DMSerifDisplay', size: 22, color: 's', align: 1, tag: 'promo'),
        _t('2\n0\n2\n6', 30, 170, 100, 400, font: 'Anton', size: 80, color: 's', align: 1, lineHeight: 1.05, tag: 'annee'),
        _i(40, 600, 80, 90, tag: 'logo', fit: 'contain', hint: 'Logo de l\'école'),
        _t(_org(s), 30, 694, 100, 30, size: 7, bold: true, color: 's', align: 1, tag: 'org'),
        _t(_name(s).toUpperCase(), -45, 335, 530, 90, font: 'Anton', size: 64, color: 's', align: 1, valign: 0.5, rot: 90, tag: 'name'),
        _c('sante', 185, 640, 70, color: 's', tag: 'symbole'),
        _t('Pliez au milieu : chaque bande pend d\'un côté du cou.', 20, 820, 260, 20, size: 6, color: '#FF9E9E9E', align: 1, tag: 'aide'),
      ]),
    ],
  ),

  // ===== Éventail =====
  CreationTemplate(
    id: 'eventail_anniversaire',
    name: 'Éventail anniversaire',
    type: 'eventail',
    format: 'eventail',
    palette: 'Violet',
    pageNames: ['Recto', 'Verso'],
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 240, 260, fill: '#FFE1BEE7', radius: 90, gradient: 's', gAngle: 90),
        _i(0, 30, 130, 230, tag: 'photo', fit: 'contain', hint: 'Photo (fond détouré)'),
        _t('60', 120, 20, 90, 70, font: 'Anton', size: 60, color: '#FFE0A100', align: 1, stroke: 'w', strokeWidth: 1, tag: 'age'),
        _t('ème', 200, 28, 30, 16, size: 8, bold: true, color: '#FFE0A100', tag: 'eme'),
        _t('Anniversaire & action de grâce', 120, 92, 112, 32, font: 'DMSerifDisplay', size: 9, color: 'p', align: 1, tag: 'occasion'),
        _t('Madame', 130, 128, 90, 12, font: 'GreatVibes', size: 8, color: 'p', align: 1, tag: 'civilite'),
        _t(_name(s), 124, 140, 104, 30, size: 9, bold: true, color: 'p', align: 1, tag: 'name'),
        _t('27 juin 2026', 140, 174, 76, 12, size: 5, bold: true, color: 'w', bg: '#FFC62828', radius: 4, align: 1, valign: 0.5, tag: 'date'),
      ]),
      StudioPage(background: 'w', layers: [
        _b(0, 0, 240, 260, fill: '#FFE1BEE7', radius: 90, gradient: 's', gAngle: 90),
        _t('MERCI', 14, 60, 110, 34, font: 'Anton', size: 26, color: 'p', align: 1, tag: 'merci1'),
        _t('D\'ÊTRE', 14, 94, 110, 26, font: 'Anton', size: 18, color: 'p', align: 1, tag: 'merci2'),
        _t('VENUS', 14, 120, 110, 34, font: 'Anton', size: 26, color: '#FFC62828', align: 1, tag: 'merci3'),
        _i(130, 40, 96, 120, radius: 6, stroke: 'w', strokeWidth: 3, tag: 'photo2'),
        _t('QUE DIEU VOUS BÉNISSE', 120, 166, 116, 14, size: 5.4, bold: true, color: 'w', align: 1, tag: 'benediction'),
      ]),
    ],
  ),

  // ===== Tableau photo =====
  CreationTemplate(
    id: 'tableau_photo',
    name: 'Tableau photo (toile)',
    type: 'tableau',
    format: 'a3',
    palette: 'Ciel',
    build: (s) => [
      StudioPage(background: 'p', layers: [
        _b(0, 0, 297, 420, fill: 'p', gradient: 's', gAngle: 45),
        _faded(_i(130, 10, 160, 250, tag: 'photo_fond1', fit: 'contain', hint: 'Photo 2 (en fond)'), 0.45),
        _faded(_i(150, 200, 140, 210, tag: 'photo_fond2', fit: 'contain', hint: 'Photo 3 (en fond)'), 0.4),
        _i(0, 20, 150, 300, tag: 'photo_gauche', fit: 'contain', hint: 'Photo 1'),
        _i(60, 140, 170, 280, tag: 'photo', fit: 'contain', hint: 'Photo principale'),
        _t(_name(s), 140, 340, 150, 60, font: 'GreatVibes', size: 34, color: 'w', align: 1, rot: -8, tag: 'name'),
      ]),
    ],
  ),

  // ===== Mugs (tour complet : la moitié gauche se voit d'un côté, la droite de l'autre) =====
  CreationTemplate(
    id: 'mug_photo',
    name: 'Mug photo et message',
    type: 'mug',
    format: 'mug',
    palette: 'Violet',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(8, 6, 84, 73, radius: 6, tag: 'photo', hint: 'Photo'),
        _c('coeur', 136, 6, 10, color: '#FFC62828', tag: 'coeur'),
        _t('Joyeux anniversaire', 104, 18, 88, 22, font: 'GreatVibes', size: 11, color: 'p', align: 1, tag: 'titre'),
        _t(_name(s), 104, 42, 88, 14, size: 6, bold: true, color: 'i', align: 1, tag: 'name'),
        _t('Avec tout notre amour', 104, 58, 88, 10, size: 3.6, italic: true, color: 's', align: 1, tag: 'message'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'mug_entreprise',
    name: 'Mug d\'entreprise',
    type: 'mug',
    format: 'mug',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _p('kente', 0, 0, 200, 9, size: 9, tag: 'bande_haut'),
        _p('kente', 0, 76, 200, 9, size: 9, tag: 'bande_bas'),
        _i(25, 16, 50, 34, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 6, 52, 88, 12, size: 5, bold: true, color: 'p', align: 1, tag: 'org'),
        _t(_slogan(s), 6, 63, 88, 9, size: 3.4, italic: true, color: 'i', align: 1, tag: 'slogan'),
        ..._contacts(s, 112, 24, 82, size: 3.4, step: 9, web: true),
      ]),
    ],
  ),

  // ===== Sacs (tote bag) =====
  CreationTemplate(
    id: 'sac_boutique',
    name: 'Sac de boutique',
    type: 'sac',
    format: 'tote',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: '#FFEFE6D2', layers: [
        _i(70, 30, 140, 110, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 10, 150, 260, 36, font: 'Anton', size: 20, color: 'p', align: 1, tag: 'org'),
        _t(_slogan(s), 10, 190, 260, 20, font: 'GreatVibes', size: 12, color: 's', align: 1, tag: 'slogan'),
        _p('bogolan', 0, 236, 280, 30, size: 15, tag: 'motif'),
        _t('${_phone(s)}  ·  ${_addr(s)}', 10, 280, 260, 14, size: 5, bold: true, color: 'i', align: 1, tag: 'contact'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'sac_fierte',
    name: 'Sac message',
    type: 'sac',
    format: 'tote',
    palette: 'Agence',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _t('FIÈRE', 10, 40, 260, 60, font: 'Anton', size: 40, color: 'p', align: 1, tag: 'mot1'),
        _t('d\'être', 10, 100, 260, 36, font: 'GreatVibes', size: 22, color: 's', align: 1, tag: 'mot2'),
        _t('AFRICAINE', 10, 136, 260, 60, font: 'Anton', size: 36, color: 'a', align: 1, tag: 'mot3'),
        _p('wax', 60, 210, 160, 60, size: 20, radius: 30, tag: 'motif'),
        _t(_org(s), 10, 286, 260, 14, size: 5, color: 'i', align: 1, tag: 'org'),
      ]),
    ],
  ),

  // ===== Casquettes (panneau avant) =====
  CreationTemplate(
    id: 'casquette_logo',
    name: 'Casquette logo',
    type: 'casquette',
    format: 'casquette',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _i(30, 6, 40, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
        _t(_org(s).toUpperCase(), 4, 38, 92, 12, size: 5.4, bold: true, color: 'p', align: 1, tag: 'org'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'casquette_texte',
    name: 'Casquette texte',
    type: 'casquette',
    format: 'casquette',
    palette: 'Faso',
    build: (s) => [
      StudioPage(background: 'p', layers: [
        _t('FASO', 4, 10, 92, 30, font: 'Anton', size: 22, color: 's', stroke: 'w', strokeWidth: 0.5, align: 1, tag: 'titre'),
        _t(_slogan(s), 4, 40, 92, 10, size: 3.6, bold: true, color: 'w', align: 1, tag: 'slogan'),
      ]),
    ],
  ),

  // ===== CV =====
  CreationTemplate(
    id: 'cv_lateral',
    name: 'CV avec photo (colonne)',
    type: 'cv',
    format: 'a4',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: '#FFF4F4F4', layers: [
        _b(0, 0, 72, 297, fill: '#FF3A3A3A'),
        _b(40, -40, 120, 110, fill: '#FFF4F4F4', oval: true),
        _i(12, 10, 48, 48, circle: true, tag: 'photo', stroke: 's', strokeWidth: 2, hint: 'Votre photo'),
        _t(_name(s), 80, 18, 124, 14, font: 'Poppins', size: 9, bold: true, color: 's', tag: 'name', upper: true),
        _t(_role(s), 80, 32, 124, 8, size: 4.4, spacing: 1.5, tag: 'role', upper: true),
        _b(80, 42, 120, 0.6, fill: 'i'),
        for (final (k, e) in [('Contact', 70.0), ('Compétences', 120.0), ('Langues', 186.0), ('Loisirs', 236.0)].indexed)
          _t(e.$1, 0, e.$2, 66, 9, size: 4.6, bold: true, color: 'w', bg: '#FF555555', radius: 4.5, valign: 0.5, tag: 'gauche${k + 1}_titre'),
        ..._contacts(s, 6, 82, 62, size: 2.8, step: 8, color: 'w', iconColor: 's', web: true),
        _t('Informatique  ★★★★☆\nGestion  ★★★★☆\nCommunication  ★★★★★\nComptabilité  ★★★☆☆\nTravail en équipe  ★★★★★', 6, 132, 62, 48,
            size: 3.2, color: 'w', lineHeight: 1.6, tag: 'competences'),
        _t('Français : courant\nAnglais : bon niveau\nMooré / Dioula : courant', 6, 198, 62, 30, size: 3.2, color: 'w', lineHeight: 1.6, tag: 'langues'),
        _t('Lecture · Sport · Voyages · Musique', 6, 248, 62, 20, size: 3.2, color: 'w', tag: 'loisirs'),
        for (final (k, e) in [('Profil', 50.0), ('Expérience professionnelle', 100.0), ('Formation', 200.0)].indexed) ...[
          _c(['travail', 'boutique', 'ecole'][k], 80, e.$2, 9, color: '#FF3A3A3A', tag: 'droite${k + 1}_ico'),
          _t(e.$1, 92, e.$2, 110, 9, size: 5.4, bold: true, valign: 0.5, tag: 'droite${k + 1}_titre'),
          _b(80, e.$2 + 10, 120, 0.4, fill: 'i'),
        ],
        _t('Décrivez en quelques lignes qui vous êtes, ce que vous savez faire et le poste que vous recherchez.', 80, 63, 122, 30, size: 3.4, lineHeight: 1.4, tag: 'profil'),
        _t('2022 – 2026 · NOM DE L\'ENTREPRISE\nIntitulé du poste\nMissions et résultats obtenus, en une ou deux lignes.\n\n'
            '2019 – 2022 · NOM DE L\'ENTREPRISE\nIntitulé du poste\nMissions et résultats obtenus, en une ou deux lignes.', 80, 113, 122, 80,
            size: 3.4, lineHeight: 1.4, tag: 'experience'),
        _t('2018 · Diplôme obtenu\nNom de l\'établissement, ville\n\n2015 · Baccalauréat\nNom du lycée, ville', 80, 213, 122, 60, size: 3.4, lineHeight: 1.4, tag: 'formation'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'cv_entete',
    name: 'CV avec photo (en-tête)',
    type: 'cv',
    format: 'a4',
    palette: 'Bleu pro',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 210, 58, fill: 'p'),
        _i(150, 8, 44, 44, circle: true, tag: 'photo', stroke: 'w', strokeWidth: 1.5, hint: 'Votre photo'),
        _t(_name(s), 14, 12, 132, 16, size: 11, bold: true, color: 'w', tag: 'name'),
        _t(_role(s), 14, 30, 132, 9, size: 5, color: 's', bold: true, tag: 'role'),
        _t('${_phone(s)}  ·  ${_email(s)}  ·  ${_addr(s)}', 14, 42, 132, 8, size: 3.2, color: 'w', tag: 'contacts'),
        for (final (k, e) in [('PROFIL', 66.0), ('EXPÉRIENCE', 100.0), ('FORMATION', 190.0), ('COMPÉTENCES', 240.0)].indexed) ...[
          _t(e.$1, 14, e.$2, 60, 8, size: 4.6, bold: true, color: 'p', spacing: 1, tag: 'titre${k + 1}'),
          _b(14, e.$2 + 9, 182, 0.6, fill: 's'),
        ],
        _t('Quelques lignes pour vous présenter et dire ce que vous apportez à l\'employeur.', 14, 78, 182, 18, size: 3.6, lineHeight: 1.4, tag: 'profil'),
        _t('2022 – 2026 · Poste occupé — Entreprise, ville\n• Mission ou réalisation importante\n• Autre réalisation\n\n'
            '2019 – 2022 · Poste occupé — Entreprise, ville\n• Mission ou réalisation importante\n• Autre réalisation', 14, 112, 182, 74,
            size: 3.6, lineHeight: 1.4, tag: 'experience'),
        _t('2018 · Diplôme — Établissement, ville\n2015 · Baccalauréat — Lycée, ville', 14, 202, 182, 30, size: 3.6, lineHeight: 1.5, tag: 'formation'),
        _t('Informatique (Word, Excel) · Gestion de caisse · Relation client · Permis B · Français, anglais', 14, 252, 182, 24, size: 3.6, lineHeight: 1.4, tag: 'competences'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'cv_simple',
    name: 'CV simple sans photo',
    type: 'cv',
    format: 'a4',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _t(_name(s), 14, 14, 182, 14, font: 'DMSerifDisplay', size: 11, align: 1, tag: 'name'),
        _t(_role(s), 14, 28, 182, 8, size: 4.4, color: 's', align: 1, spacing: 1.5, upper: true, tag: 'role'),
        _t('${_phone(s)}  |  ${_email(s)}  |  ${_addr(s)}', 14, 38, 182, 7, size: 3.2, align: 1, tag: 'contacts'),
        _b(14, 48, 182, 0.4, fill: 'i'),
        for (final (k, e) in [('PROFIL', 54.0), ('EXPÉRIENCE PROFESSIONNELLE', 86.0), ('FORMATION', 180.0), ('COMPÉTENCES ET LANGUES', 226.0)].indexed) ...[
          _t(e.$1, 14, e.$2, 182, 8, size: 4.2, bold: true, spacing: 1, tag: 'titre${k + 1}'),
          _b(14, e.$2 + 8.5, 182, 0.3, fill: 's'),
        ],
        _t('Présentez-vous en deux ou trois lignes : votre métier, vos points forts et le poste visé.', 14, 66, 182, 16, size: 3.6, lineHeight: 1.4, tag: 'profil'),
        _t('Janvier 2023 – aujourd\'hui · Poste — Entreprise, ville\nMissions principales et résultats.\n\n'
            'Mars 2020 – décembre 2022 · Poste — Entreprise, ville\nMissions principales et résultats.', 14, 98, 182, 76,
            size: 3.6, lineHeight: 1.45, tag: 'experience'),
        _t('2019 · Diplôme — Établissement, ville\n2016 · Baccalauréat — Lycée, ville', 14, 192, 182, 28, size: 3.6, lineHeight: 1.5, tag: 'formation'),
        _t('Compétences : …\nLangues : français (courant), anglais (bon niveau)\nLoisirs : …', 14, 238, 182, 34, size: 3.6, lineHeight: 1.5, tag: 'competences'),
      ]),
    ],
  ),

  // ===== Lettres et procurations =====
  CreationTemplate(
    id: 'lettre_motivation',
    name: 'Lettre de motivation (classique)',
    type: 'lettre',
    format: 'a4',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _t('${_name(s)}\n${_addr(s)}\nTél : ${_phone(s)}\n${_email(s)}', 20, 18, 90, 26, size: 3.6, lineHeight: 1.35, tag: 'expediteur'),
        _t('À l\'attention de\nMonsieur le Directeur\n${_or(s.org, 'Nom de l\'entreprise')}\nAdresse de l\'entreprise', 110, 50, 80, 26, size: 3.6, lineHeight: 1.35, tag: 'destinataire'),
        _t('Ouagadougou, le …', 110, 82, 80, 7, size: 3.6, tag: 'date'),
        _t('Objet : candidature au poste de ${_or(s.role, '…')}', 20, 96, 170, 8, size: 3.8, bold: true, tag: 'objet'),
        _t('Monsieur le Directeur,\n\n'
            'Actuellement à la recherche d\'un emploi, je me permets de vous adresser ma candidature au poste de ${_or(s.role, '…')} au sein de votre entreprise.\n\n'
            'Titulaire d\'un diplôme de …, j\'ai acquis une expérience de … ans dans le domaine de …, au cours de laquelle j\'ai notamment … '
            'Ces expériences m\'ont permis de développer le sens des responsabilités, la rigueur et l\'esprit d\'équipe.\n\n'
            'Rejoindre ${_or(s.org, 'votre entreprise')} serait pour moi l\'occasion de mettre mes compétences à votre service et de contribuer à votre développement.\n\n'
            'Je me tiens à votre disposition pour un entretien à votre convenance.\n\n'
            'Dans l\'attente d\'une suite favorable, je vous prie d\'agréer, Monsieur le Directeur, l\'expression de mes salutations distinguées.',
            20, 110, 170, 130, size: 3.7, lineHeight: 1.45, tag: 'corps'),
        _t(_name(s), 120, 250, 70, 8, size: 3.8, bold: true, align: 1, tag: 'signature'),
        _t('Signature', 120, 258, 70, 6, size: 3, italic: true, color: '#FF9E9E9E', align: 1, tag: 'signature_aide'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'lettre_motivation_moderne',
    name: 'Lettre de motivation (moderne)',
    type: 'lettre',
    format: 'a4',
    palette: 'Lagune',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _b(0, 0, 210, 40, fill: 'p'),
        _t(_name(s), 16, 8, 180, 14, size: 9, bold: true, color: 'w', tag: 'name'),
        _t('${_phone(s)}  ·  ${_email(s)}  ·  ${_addr(s)}', 16, 24, 180, 8, size: 3.4, color: 'w', tag: 'contacts'),
        _t('${_or(s.org, 'Nom de l\'entreprise')}\nService des ressources humaines\nAdresse', 120, 50, 74, 22, size: 3.6, lineHeight: 1.35, tag: 'destinataire'),
        _t('Le …', 120, 76, 74, 7, size: 3.6, tag: 'date'),
        _t('OBJET : CANDIDATURE — ${_or(s.role, 'POSTE VISÉ').toUpperCase()}', 16, 90, 178, 8, size: 3.8, bold: true, color: 'p', tag: 'objet'),
        _b(16, 99, 30, 0.8, fill: 's'),
        _t('Madame, Monsieur,\n\n'
            'Votre entreprise est reconnue pour … C\'est avec enthousiasme que je vous propose ma candidature.\n\n'
            'Ce que je vous apporte :\n• une expérience de … dans …\n• une bonne maîtrise de …\n• le sens du service et de l\'organisation.\n\n'
            'Motivé(e) et disponible immédiatement, je serais heureux(se) de vous exposer mes motivations lors d\'un entretien.\n\n'
            'Veuillez agréer, Madame, Monsieur, mes salutations distinguées.', 16, 106, 178, 130, size: 3.8, lineHeight: 1.45, tag: 'corps'),
        _t(_name(s), 120, 248, 74, 8, size: 3.8, bold: true, align: 1, tag: 'signature'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'lettre_demission',
    name: 'Lettre de démission',
    type: 'lettre',
    format: 'a4',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _t('${_name(s)}\n${_addr(s)}\nTél : ${_phone(s)}', 20, 18, 90, 22, size: 3.6, lineHeight: 1.35, tag: 'expediteur'),
        _t('${_or(s.org, 'Nom de l\'entreprise')}\nÀ l\'attention de Monsieur le Directeur\nAdresse', 110, 46, 80, 22, size: 3.6, lineHeight: 1.35, tag: 'destinataire'),
        _t('Fait à …, le …', 110, 74, 80, 7, size: 3.6, tag: 'date'),
        _t('Objet : lettre de démission\nLettre remise en main propre contre décharge', 20, 88, 170, 14, size: 3.8, bold: true, tag: 'objet'),
        _t('Monsieur le Directeur,\n\n'
            'Par la présente, je vous informe de ma décision de démissionner du poste de ${_or(s.role, '…')} que j\'occupe au sein de votre entreprise depuis le ….\n\n'
            'Conformément aux dispositions de mon contrat et du Code du travail, j\'effectuerai un préavis de … qui prendra fin le …, '
            'sauf accord de votre part pour m\'en dispenser.\n\n'
            'Je vous remercie pour la confiance que vous m\'avez accordée et pour l\'expérience acquise à vos côtés.\n\n'
            'Je vous saurais gré de bien vouloir me remettre, à la fin de mon préavis, mon certificat de travail et le solde de tout compte.\n\n'
            'Je vous prie d\'agréer, Monsieur le Directeur, l\'expression de mes salutations distinguées.', 20, 108, 170, 130, size: 3.7, lineHeight: 1.45, tag: 'corps'),
        _t(_name(s), 120, 250, 70, 8, size: 3.8, bold: true, align: 1, tag: 'signature'),
        _t('Signature', 120, 258, 70, 6, size: 3, italic: true, color: '#FF9E9E9E', align: 1, tag: 'signature_aide'),
      ]),
    ],
  ),
  CreationTemplate(
    id: 'procuration',
    name: 'Procuration',
    type: 'lettre',
    format: 'a4',
    palette: 'Nuit',
    build: (s) => [
      StudioPage(background: 'w', layers: [
        _t('PROCURATION', 20, 24, 170, 16, size: 9, bold: true, align: 1, spacing: 3, tag: 'titre'),
        _b(80, 42, 50, 0.6, fill: 'i'),
        _t('Je soussigné(e) ${_name(s)},\n'
            'né(e) le … à …,\n'
            'titulaire de la CNIB / du passeport n° … délivré(e) le … à …,\n'
            'demeurant à ${_addr(s)},\n'
            'téléphone : ${_phone(s)},\n\n'
            'donne par la présente procuration à :\n\n'
            'M. / Mme …,\n'
            'né(e) le … à …,\n'
            'titulaire de la CNIB / du passeport n° … délivré(e) le … à …,\n'
            'demeurant à …,\n\n'
            'pour effectuer en mon nom et pour mon compte les démarches suivantes :\n'
            '…………………………………………………………………………\n'
            '…………………………………………………………………………\n\n'
            'Cette procuration est valable du … au ….\n\n'
            'Pour servir et valoir ce que de droit.', 20, 52, 170, 170, size: 3.8, lineHeight: 1.5, tag: 'corps'),
        _t('Fait à …, le …', 20, 226, 170, 8, size: 3.8, tag: 'lieu_date'),
        _t('Le mandant\n(signature précédée de « Bon pour procuration »)', 20, 238, 80, 16, size: 3.2, bold: true, align: 1, tag: 'mandant'),
        _t('Le mandataire\n(signature précédée de « Bon pour acceptation »)', 110, 238, 80, 16, size: 3.2, bold: true, align: 1, tag: 'mandataire'),
        _t('Joindre une copie des pièces d\'identité du mandant et du mandataire.', 20, 280, 170, 7, size: 2.8, italic: true, color: '#FF757575', align: 1, tag: 'note'),
      ]),
    ],
  ),
];

CreationTemplate creationById(String id) => creationTemplates.firstWhere((t) => t.id == id, orElse: () => creationTemplates.first);
