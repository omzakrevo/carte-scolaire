import 'dart:typed_data';

import 'calendar_logic.dart';
import 'studio_models.dart';

// Modèles de calendriers : chaque modèle fabrique un document complet
// (couverture + 12 mois, ou une seule page annuelle), entièrement modifiable ensuite.

/// Informations saisies avant de créer le calendrier.
class CalendarSeed {
  int year;
  String org;
  String slogan;
  String phone;
  String address;
  String website;
  Uint8List? logo;
  Uint8List? photo;
  StudioPalette? palette;

  CalendarSeed({
    required this.year,
    this.org = '',
    this.slogan = '',
    this.phone = '',
    this.address = '',
    this.website = '',
    this.logo,
    this.photo,
    this.palette,
  });
}

class CalendarTemplate {
  final String id;
  final String name;
  final String category; // restaurant, transport, boutique, entreprise, ecole, eglise, tous
  final String format;
  final String palette;
  final bool yearly;
  final int pageCount; // pages d'un calendrier annuel (2 = un semestre par page)
  final StudioDoc Function(CalendarSeed seed, CalendarTemplate t) build;

  const CalendarTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.format,
    required this.palette,
    required this.build,
    this.yearly = false,
    this.pageCount = 1,
  });

  String get formatName => formatById(format).name;
}

const calendarCategories = {
  'tous': 'Tous',
  'restaurant': 'Restaurants',
  'transport': 'Transport',
  'boutique': 'Boutiques',
  'entreprise': 'Entreprises',
  'ecole': 'Écoles',
  'eglise': 'Églises / associations',
  'famille': 'Anniversaires / famille',
};

// ---------------------------------------------------------------------------
// Petites fabriques de calques.

StudioLayer _t(String text, double x, double y, double w, double h,
        {String font = 'Poppins',
        double size = 6,
        String color = 'i',
        bool bold = false,
        int align = 0,
        String? tag,
        String? auto,
        int? month,
        int? year,
        bool upper = false,
        double spacing = 0,
        String? bg,
        double radius = 0,
        double valign = 0,
        bool shadow = false}) =>
    StudioLayer(
      type: LayerType.text,
      x: x,
      y: y,
      w: w,
      h: h,
      text: text,
      font: font,
      fontSize: size,
      fill: color,
      bold: bold,
      align: align,
      tag: tag,
      upper: upper,
      letterSpacing: spacing,
      radius: radius,
      shadow: shadow,
      props: {
        if (auto != null) 'auto': auto,
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        if (bg != null) 'bg': bg,
        if (bg != null) 'pad': 2.0,
        if (valign != 0) 'valign': valign,
      },
    );

StudioLayer _box(double x, double y, double w, double h,
        {String fill = 'p', double radius = 0, String? tag, double rot = 0, double opacity = 1, String? gradient, double gAngle = 90, bool oval = false, String stroke = 'none', double strokeWidth = 0}) =>
    StudioLayer(
      type: oval ? LayerType.ellipse : LayerType.rect,
      x: x,
      y: y,
      w: w,
      h: h,
      fill: fill,
      radius: radius,
      tag: tag,
      rotation: rot,
      opacity: opacity,
      stroke: stroke,
      strokeWidth: strokeWidth,
      props: {if (gradient != null) 'gradient': gradient, if (gradient != null) 'gAngle': gAngle},
    );

StudioLayer _pat(String kind, double x, double y, double w, double h,
        {double size = 12, String bg = 'none', String c1 = 'p', String c2 = 's', String c3 = 'a', String? tag, double radius = 0, double opacity = 1}) =>
    StudioLayer(
      type: LayerType.pattern,
      x: x,
      y: y,
      w: w,
      h: h,
      fill: bg,
      tag: tag,
      radius: radius,
      opacity: opacity,
      props: {'kind': kind, 'size': size, 'c1': c1, 'c2': c2, 'c3': c3},
    );

StudioLayer _img(double x, double y, double w, double h,
        {String tag = 'photo', double radius = 0, bool circle = false, String hint = 'Touchez pour ajouter une photo', String fit = 'cover', String stroke = 'none', double strokeWidth = 0}) =>
    StudioLayer(
      type: LayerType.image,
      x: x,
      y: y,
      w: w,
      h: h,
      tag: tag,
      radius: radius,
      fit: fit,
      stroke: stroke,
      strokeWidth: strokeWidth,
      props: {'hint': hint, if (circle) 'shape': 'circle'},
    );

StudioLayer _ico(String icon, double x, double y, double size, {String color = 'p', String? bg, String? tag}) => StudioLayer(
      type: LayerType.icon,
      x: x,
      y: y,
      w: size,
      h: size,
      fill: color,
      tag: tag,
      props: {'icon': icon, if (bg != null) 'bg': bg},
    );

StudioLayer _cal(double x, double y, double w, double h,
        {required int year,
        int month = 1,
        bool yearMode = false,
        String style = 'grid',
        String font = 'Poppins',
        String? titleFont,
        bool title = false,
        String headFill = 'p',
        String headText = 'w',
        String titleColor = 'p',
        String ink = 'i',
        String sunday = 'a',
        String? cellFill,
        String lines = '#33000000',
        int cols = 3,
        double gap = 3,
        bool legend = true,
        String? holidayFill,
        bool titleUpper = false,
        String? layout,
        int? from,
        int? count,
        bool numbered = false,
        bool rainbow = false,
        String? titleFill,
        String? titleFill2,
        String? weekendFill,
        String? satFill,
        bool titleYear = false,
        bool miniLegend = false}) =>
    StudioLayer(
      type: LayerType.calendar,
      x: x,
      y: y,
      w: w,
      h: h,
      font: font,
      tag: 'cal',
      props: {
        'year': year,
        if (!yearMode) 'month': month,
        if (yearMode) 'mode': 'year',
        'cols': cols,
        'gap': gap,
        'style': style,
        'title': title,
        if (titleFont != null) 'titleFont': titleFont,
        'headFill': headFill,
        'headText': headText,
        'titleColor': titleColor,
        'ink': ink,
        'sunday': sunday,
        if (cellFill != null) 'cellFill': cellFill,
        'lines': lines,
        'legend': legend,
        if (holidayFill != null) 'holidayFill': holidayFill,
        'titleUpper': titleUpper,
        if (layout != null) 'layout': layout,
        if (from != null) 'from': from,
        if (count != null) 'count': count,
        if (numbered) 'numbered': true,
        if (rainbow) 'rainbow': true,
        if (titleFill != null) 'titleFill': titleFill,
        if (titleFill2 != null) 'titleFill2': titleFill2,
        if (weekendFill != null) 'weekendFill': weekendFill,
        if (satFill != null) 'satFill': satFill,
        if (titleYear) 'titleYear': true,
        if (miniLegend) 'miniLegend': true,
      },
    );

/// Ligne de coordonnées (téléphone, adresse, site) avec icônes, sur une largeur donnée.
List<StudioLayer> _contacts(CalendarSeed s, double x, double y, double w,
    {double size = 3.6, String color = 'w', String iconColor = 's', String font = 'Poppins', String prefix = ''}) {
  final items = <(String, String, String)>[
    if (s.phone.isNotEmpty) ('telephone', s.phone, '${prefix}phone'),
    if (s.address.isNotEmpty) ('adresse', s.address, '${prefix}addr'),
    if (s.website.isNotEmpty) ('web', s.website, '${prefix}web'),
  ];
  if (items.isEmpty) return [];
  final col = w / items.length;
  return [
    for (var i = 0; i < items.length; i++) ...[
      _ico(items[i].$1, x + i * col, y, size * 1.3, color: iconColor, tag: '${items[i].$3}_ico'),
      _t(items[i].$2, x + i * col + size * 1.6, y, col - size * 1.8, size * 1.3,
          size: size, color: color, font: font, tag: items[i].$3, valign: 0),
    ],
  ];
}

String _org(CalendarSeed s) => s.org.isEmpty ? 'Nom de votre structure' : s.org;
String _slogan(CalendarSeed s) => s.slogan.isEmpty ? 'Votre slogan ici' : s.slogan;

/// Assemble un document : couverture facultative + 12 pages de mois.
StudioDoc _monthly(CalendarSeed s, CalendarTemplate t,
    {StudioPage Function()? cover, required StudioPage Function(int month) page}) {
  final f = formatById(t.format);
  final pal = (s.palette ?? studioPalettes.firstWhere((p) => p.name == t.palette, orElse: () => studioPalettes.first)).copy();
  final doc = StudioDoc(
    id: newLayerId(),
    name: '${t.name} ${s.year}${s.org.isEmpty ? '' : ' – ${s.org}'}',
    kind: 'calendar',
    template: t.id,
    format: f.id,
    widthMm: f.widthMm,
    heightMm: f.heightMm,
    palette: pal,
    holidays: defaultHolidaysBF(s.year),
  );
  if (cover != null) doc.pages.add(cover()..name = 'Couverture');
  for (var m = 1; m <= 12; m++) {
    doc.pages.add(page(m)..name = monthNamesFr[m - 1]);
  }
  _applyImages(doc, s);
  return doc;
}

StudioDoc _single(CalendarSeed s, CalendarTemplate t, StudioPage Function() page) {
  final f = formatById(t.format);
  final pal = (s.palette ?? studioPalettes.firstWhere((p) => p.name == t.palette, orElse: () => studioPalettes.first)).copy();
  final doc = StudioDoc(
    id: newLayerId(),
    name: '${t.name} ${s.year}${s.org.isEmpty ? '' : ' – ${s.org}'}',
    kind: 'calendar',
    template: t.id,
    format: f.id,
    widthMm: f.widthMm,
    heightMm: f.heightMm,
    palette: pal,
    holidays: defaultHolidaysBF(s.year),
    pages: [page()..name = 'Calendrier ${s.year}'],
  );
  _applyImages(doc, s);
  return doc;
}

/// Calendrier annuel en plusieurs pages (ex. un semestre par page).
StudioDoc _multi(CalendarSeed s, CalendarTemplate t, List<(String, StudioPage Function())> pages) {
  final doc = _single(s, t, pages.first.$2);
  doc.pages
    ..clear()
    ..addAll([for (final (name, build) in pages) build()..name = name]);
  _applyImages(doc, s);
  return doc;
}

/// Coordonnées l'une sous l'autre (téléphone, adresse, site).
List<StudioLayer> _contactsCol(CalendarSeed s, double x, double y, double w,
    {double size = 3.6, String color = 'i', String iconColor = 'p', double step = 7}) {
  final items = <(String, String, String)>[
    if (s.phone.isNotEmpty) ('telephone', s.phone, 'phone'),
    if (s.address.isNotEmpty) ('adresse', s.address, 'addr'),
    if (s.website.isNotEmpty) ('web', s.website, 'web'),
  ];
  return [
    for (var i = 0; i < items.length; i++) ...[
      _ico(items[i].$1, x, y + i * step, size * 1.3, color: iconColor, tag: '${items[i].$3}_ico'),
      _t(items[i].$2, x + size * 1.7, y + i * step, w - size * 1.7, size * 1.3, size: size, color: color, tag: items[i].$3),
    ],
  ];
}

/// Liste de services avec icônes rondes.
List<StudioLayer> _services(List<(String, String)> items, double x, double y, double w,
    {double step = 12, double icon = 8, double size = 3.4, String color = 'p', String iconBg = 'p'}) => [
      for (var i = 0; i < items.length; i++) ...[
        _ico(items[i].$1, x, y + i * step, icon, color: 'w', bg: iconBg, tag: 'service${i + 1}_ico'),
        _t(items[i].$2, x + icon + 2, y + i * step, w - icon - 2, icon, size: size, color: color, bold: true, valign: 0.5, tag: 'service${i + 1}'),
      ],
    ];

StudioLayer _faded(StudioLayer l, double opacity) => l..opacity = opacity;

/// Place le logo et la photo fournis dans les emplacements prévus.
void _applyImages(StudioDoc doc, CalendarSeed s) {
  final logo = s.logo == null ? null : doc.addImage(s.logo!);
  final photo = s.photo == null ? null : doc.addImage(s.photo!);
  for (final p in doc.pages) {
    for (final l in p.layers) {
      if (l.type != LayerType.image) continue;
      if (l.tag != null && l.tag!.contains('logo') && logo != null) l.image = logo;
      if (l.tag != null && l.tag!.contains('photo') && photo != null) l.image = photo;
    }
  }
  // Sans logo : on retire les emplacements de logo vides pour ne pas laisser de trou.
  if (logo == null) {
    for (final p in doc.pages) {
      p.layers.removeWhere((l) => l.type == LayerType.image && (l.tag ?? '').contains('logo'));
    }
  }
}

// ---------------------------------------------------------------------------
// Les modèles.

final calendarTemplates = <CalendarTemplate>[
  // 1. Restaurant — photo du plat, bande wax, nom du mois manuscrit.
  CalendarTemplate(
    id: 'resto_saveurs',
    name: 'Saveurs du jour',
    category: 'restaurant',
    format: 'a4',
    palette: 'Saveurs',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'w', layers: [
              _img(0, 0, 210, 190, hint: 'Photo de vos plats'),
              _box(0, 140, 210, 50, fill: '#00000000', gradient: '#CC000000', gAngle: 90),
              _pat('wax', 0, 190, 210, 14, size: 14, c1: 'p', c2: 's', c3: 'a', tag: 'band'),
              _t(_org(s), 12, 150, 186, 22, font: 'Pacifico', size: 14, color: 'w', align: 0, tag: 'cover_org', shadow: true),
              _t('${s.year}', 12, 210, 186, 40, font: 'Anton', size: 34, color: 'p', align: 1),
              _t(_slogan(s), 12, 252, 186, 10, size: 5, color: 'i', align: 1, tag: 'slogan'),
              _box(0, 272, 210, 25, fill: 'p'),
              ..._contacts(s, prefix: 'cover_', 12, 280, 186, size: 3.8),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _img(0, 0, 210, 105, hint: 'Photo du mois (plat, salle…)'),
              _pat('wax', 0, 105, 210, 9, size: 9, tag: 'band'),
              _t('', 12, 118, 120, 22, font: 'Pacifico', size: 16, color: 'p', auto: 'month', month: m, tag: 'month'),
              _t('${s.year}', 140, 122, 58, 16, font: 'Anton', size: 12, color: 's', align: 2, tag: 'year'),
              _cal(12, 142, 186, 118, year: s.year, month: m, style: 'rounded', font: 'Poppins', headFill: 'p', cellFill: '#14D84315'),
              _box(0, 268, 210, 29, fill: 'p', tag: 'footer'),
              _t(_org(s), 12, 271, 186, 9, font: 'Pacifico', size: 6, color: 'w', align: 1, tag: 'org'),
              ..._contacts(s, 12, 283, 186, size: 3.4),
            ])),
  ),

  // 2. Transport — bandeau photo avec dégradé, titres en capitales.
  CalendarTemplate(
    id: 'transport_express',
    name: 'Transport Express',
    category: 'transport',
    format: 'a4',
    palette: 'Bleu pro',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'p', layers: [
              _img(0, 0, 210, 200, hint: 'Photo de vos cars / camions'),
              _box(0, 0, 210, 200, fill: '#000D3B66', gradient: '#F00D3B66', gAngle: 90),
              _box(-20, 182, 260, 26, fill: 's', rot: -6),
              _t(_org(s), 14, 140, 182, 30, font: 'Anton', size: 18, color: 'w', upper: true, tag: 'cover_org'),
              _t('CALENDRIER ${s.year}', 14, 214, 182, 26, font: 'BebasNeue', size: 20, color: 'w', spacing: 1.5),
              _t(_slogan(s), 14, 242, 182, 10, size: 5, color: 'w', tag: 'slogan'),
              _ico('bus', 160, 18, 34, color: 'w'),
              ..._contacts(s, prefix: 'cover_', 14, 275, 182, size: 4, color: 'w', iconColor: 'a'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _img(0, 0, 210, 95, hint: 'Photo du mois'),
              _box(0, 0, 210, 95, fill: '#000D3B66', gradient: '#E60D3B66', gAngle: 90),
              _t('', 12, 62, 140, 26, font: 'BebasNeue', size: 22, color: 'w', auto: 'month', month: m, upper: true, spacing: 1.2, tag: 'month'),
              _t('${s.year}', 150, 66, 48, 20, font: 'BebasNeue', size: 16, color: 's', align: 2, tag: 'year'),
              _box(0, 95, 210, 5, fill: 's', tag: 'stripe'),
              _cal(12, 108, 186, 152, year: s.year, month: m, style: 'grid', font: 'Poppins', headFill: 'p'),
              _box(0, 268, 210, 29, fill: 'p', tag: 'footer'),
              _ico('bus', 12, 273, 9, color: 's', tag: 'footer_ico'),
              _t(_org(s), 25, 272, 173, 10, font: 'Anton', size: 6, color: 'w', upper: true, tag: 'org'),
              ..._contacts(s, 12, 285, 186, size: 3.4, color: 'w', iconColor: 's'),
            ])),
  ),

  // 3. Boutique — bande kente verticale, chiffres dans des cercles.
  CalendarTemplate(
    id: 'boutique_kente',
    name: 'Boutique Kente',
    category: 'boutique',
    format: 'a4',
    palette: 'Kente',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'w', layers: [
              _pat('kente', 0, 0, 30, 297, size: 15, tag: 'side'),
              _img(42, 20, 156, 170, radius: 6, hint: 'Photo de vos articles'),
              _img(140, 200, 50, 50, tag: 'logo', fit: 'contain', hint: 'Logo'),
              _t(_org(s), 42, 200, 95, 34, font: 'AbrilFatface', size: 13, color: 'i', tag: 'cover_org'),
              _t(_slogan(s), 42, 236, 95, 12, size: 4.6, color: 's', tag: 'slogan'),
              _t('${s.year}', 42, 252, 156, 30, font: 'AbrilFatface', size: 24, color: 'p'),
              ..._contacts(s, prefix: 'cover_', 42, 285, 156, size: 3.4, color: 'i', iconColor: 'p'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _pat('kente', 0, 0, 22, 297, size: 11, tag: 'side'),
              _img(32, 12, 166, 100, radius: 5, hint: 'Photo d\'un article'),
              _t('', 32, 118, 120, 22, font: 'AbrilFatface', size: 15, color: 'i', auto: 'month', month: m, tag: 'month'),
              _t('${s.year}', 150, 120, 48, 18, font: 'AbrilFatface', size: 11, color: 'p', align: 2, tag: 'year'),
              _box(32, 142, 166, 1.2, fill: 'p', tag: 'rule'),
              _cal(32, 147, 166, 118, year: s.year, month: m, style: 'circles', font: 'Poppins', headFill: 'none', headText: 'p'),
              _t(_org(s), 32, 270, 166, 9, font: 'AbrilFatface', size: 6, color: 'p', align: 1, tag: 'org'),
              ..._contacts(s, 32, 283, 166, size: 3.2, color: 'i', iconColor: 's'),
            ])),
  ),

  // 4. Entreprise — sobre et élégant, filets dorés.
  CalendarTemplate(
    id: 'entreprise_prestige',
    name: 'Prestige',
    category: 'entreprise',
    format: 'a4',
    palette: 'Nuit',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'p', layers: [
              _box(14, 14, 182, 269, fill: 'none', stroke: 's', strokeWidth: 0.8),
              _img(80, 40, 50, 50, tag: 'logo', fit: 'contain', hint: 'Logo'),
              _t(_org(s), 24, 100, 162, 26, font: 'DMSerifDisplay', size: 13, color: 'w', align: 1, tag: 'cover_org'),
              _box(85, 130, 40, 0.8, fill: 's'),
              _t('${s.year}', 24, 140, 162, 60, font: 'DMSerifDisplay', size: 46, color: 's', align: 1),
              _t(_slogan(s), 24, 205, 162, 12, size: 4.6, color: 'w', align: 1, tag: 'slogan'),
              ..._contacts(s, prefix: 'cover_', 24, 262, 162, size: 3.4, color: 'w', iconColor: 's'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _box(0, 0, 210, 70, fill: 'p', tag: 'head'),
              _img(14, 14, 28, 28, tag: 'logo', fit: 'contain', hint: 'Logo'),
              _t(_org(s), 48, 18, 148, 12, font: 'DMSerifDisplay', size: 6, color: 's', tag: 'org'),
              _t('', 14, 42, 120, 22, font: 'DMSerifDisplay', size: 16, color: 'w', auto: 'month', month: m, tag: 'month'),
              _t('', 140, 30, 56, 36, font: 'DMSerifDisplay', size: 26, color: 's', align: 2, auto: 'monthNum', month: m, tag: 'num'),
              _box(14, 76, 182, 0.6, fill: 's', tag: 'rule'),
              _cal(14, 84, 182, 180, year: s.year, month: m, style: 'clean', font: 'Poppins', headFill: 'none', headText: 's'),
              _box(14, 270, 182, 0.6, fill: 's', tag: 'rule2'),
              ..._contacts(s, 14, 277, 182, size: 3.3, color: 'i', iconColor: 's'),
            ])),
  ),

  // 5. Bogolan — tons terre, motif traditionnel.
  CalendarTemplate(
    id: 'bogolan_terre',
    name: 'Bogolan',
    category: 'tous',
    format: 'a4',
    palette: 'Terre',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'w', layers: [
              _pat('bogolan', 0, 0, 210, 297, size: 16, bg: 'p', c1: 'w', c2: 's'),
              _box(25, 70, 160, 157, fill: 'w', radius: 4),
              _img(80, 80, 50, 40, tag: 'logo', fit: 'contain', hint: 'Logo'),
              _t(_org(s), 35, 124, 140, 24, font: 'DMSerifDisplay', size: 11, color: 'p', align: 1, tag: 'cover_org'),
              _t('${s.year}', 35, 150, 140, 46, font: 'DMSerifDisplay', size: 36, color: 'a', align: 1),
              _t(_slogan(s), 35, 200, 140, 12, size: 4.4, color: 'i', align: 1, tag: 'slogan'),
              _box(0, 268, 210, 29, fill: 'a'),
              ..._contacts(s, prefix: 'cover_', 14, 278, 182, size: 3.6, color: 'w', iconColor: 's'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _pat('bogolan', 0, 0, 210, 72, size: 12, bg: 'p', c1: 'w', c2: 's', tag: 'band'),
              _box(45, 18, 120, 38, fill: 'w', radius: 3, tag: 'card'),
              _t('', 45, 20, 120, 24, font: 'DMSerifDisplay', size: 15, color: 'p', align: 1, auto: 'month', month: m, tag: 'month'),
              _t('${s.year}', 45, 43, 120, 11, size: 5, color: 'a', align: 1, spacing: 2, tag: 'year'),
              _cal(12, 82, 186, 178, year: s.year, month: m, style: 'grid', font: 'Poppins', headFill: 'a', lines: '#558D4A24', sunday: 'p'),
              _t(_org(s), 12, 266, 186, 9, font: 'DMSerifDisplay', size: 6, color: 'p', align: 1, tag: 'org'),
              ..._contacts(s, 12, 280, 186, size: 3.3, color: 'i', iconColor: 'p'),
            ])),
  ),

  // 6. Wax festif — fond wax, grand panneau blanc, photo ronde.
  CalendarTemplate(
    id: 'wax_festif',
    name: 'Wax festif',
    category: 'boutique',
    format: 'a4',
    palette: 'Wax rose',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'w', layers: [
              _pat('wax', 0, 0, 210, 297, size: 22, bg: 'w'),
              _img(45, 30, 120, 120, circle: true, stroke: 'w', strokeWidth: 3, hint: 'Votre photo'),
              _box(20, 165, 170, 100, fill: 'w', radius: 8),
              _t(_org(s), 28, 172, 154, 26, font: 'Lobster', size: 14, color: 'p', align: 1, tag: 'cover_org'),
              _t('${s.year}', 28, 198, 154, 36, font: 'Lobster', size: 28, color: 's', align: 1),
              _t(_slogan(s), 28, 236, 154, 10, size: 4.4, color: 'i', align: 1, tag: 'slogan'),
              ..._contacts(s, prefix: 'cover_', 28, 251, 154, size: 3.2, color: 'i', iconColor: 'p'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _pat('wax', 0, 0, 210, 297, size: 18, bg: 'w', tag: 'bgpat'),
              _img(12, 12, 66, 66, circle: true, stroke: 'w', strokeWidth: 2.5, hint: 'Photo'),
              _box(84, 22, 114, 46, fill: 'w', radius: 6, tag: 'titlecard'),
              _t('', 88, 24, 106, 28, font: 'Lobster', size: 16, color: 'p', align: 1, auto: 'month', month: m, tag: 'month'),
              _t('${s.year}', 88, 52, 106, 12, size: 5.5, color: 's', align: 1, bold: true, tag: 'year'),
              _box(12, 86, 186, 184, fill: 'w', radius: 6, tag: 'panel'),
              _cal(18, 92, 174, 172, year: s.year, month: m, style: 'rounded', font: 'Poppins', headFill: 'p'),
              _box(12, 276, 186, 14, fill: 'p', radius: 7, tag: 'footer'),
              _t(_org(s), 16, 277, 178, 12, font: 'Lobster', size: 5.5, color: 'w', align: 1, tag: 'org', valign: 0),
            ])),
  ),

  // 7. École — blocs colorés et police ronde.
  CalendarTemplate(
    id: 'ecole_couleurs',
    name: 'École en couleurs',
    category: 'ecole',
    format: 'a4',
    palette: 'Faso',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'w', layers: [
              _box(0, 0, 70, 120, fill: 'p'),
              _box(70, 0, 70, 120, fill: 's'),
              _box(140, 0, 70, 120, fill: 'a'),
              _img(55, 60, 100, 100, circle: true, tag: 'logo', fit: 'contain', stroke: 'w', strokeWidth: 3, hint: 'Logo de l\'école'),
              _t(_org(s), 14, 170, 182, 30, font: 'Bungee', size: 11, color: 'p', align: 1, tag: 'cover_org'),
              _t('CALENDRIER ${s.year}', 14, 204, 182, 22, font: 'Bungee', size: 12, color: 'a', align: 1),
              _t(_slogan(s), 14, 230, 182, 12, size: 4.6, color: 'i', align: 1, tag: 'slogan'),
              _pat('points', 0, 255, 210, 42, size: 10, bg: 'w'),
              ..._contacts(s, prefix: 'cover_', 14, 286, 182, size: 3.4, color: 'i', iconColor: 'p'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _box(0, 0, 210, 40, fill: 'p', tag: 'head'),
              _box(0, 40, 210, 4, fill: 's', tag: 'head2'),
              _box(0, 44, 210, 4, fill: 'a', tag: 'head3'),
              _t('', 14, 8, 130, 26, font: 'Bungee', size: 13, color: 'w', auto: 'month', month: m, upper: true, tag: 'month'),
              _t('${s.year}', 140, 10, 56, 22, font: 'Bungee', size: 11, color: 's', align: 2, tag: 'year'),
              _img(14, 56, 182, 70, radius: 6, hint: 'Photo d\'élèves, d\'une activité…'),
              _cal(14, 134, 182, 132, year: s.year, month: m, style: 'rounded', font: 'Poppins', headFill: 's', headText: 'i'),
              _t(_org(s), 14, 271, 182, 10, font: 'Bungee', size: 5, color: 'p', align: 1, tag: 'org'),
              ..._contacts(s, 14, 284, 182, size: 3.2, color: 'i', iconColor: 'a'),
            ])),
  ),

  // 8. Église / association — calligraphie et verset du mois.
  CalendarTemplate(
    id: 'eglise_paix',
    name: 'Paix et Grâce',
    category: 'eglise',
    format: 'a4',
    palette: 'Violet',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'p', layers: [
              _img(0, 0, 210, 297, hint: 'Photo de fond'),
              _box(0, 0, 210, 297, fill: '#664A148C', gradient: '#F24A148C', gAngle: 90),
              _t(_org(s), 14, 150, 182, 30, font: 'GreatVibes', size: 18, color: 'w', align: 1, tag: 'cover_org'),
              _t('${s.year}', 14, 185, 182, 40, font: 'DMSerifDisplay', size: 32, color: 's', align: 1),
              _t(_slogan(s), 24, 230, 162, 20, size: 4.6, color: 'w', align: 1, tag: 'slogan'),
              ..._contacts(s, prefix: 'cover_', 14, 278, 182, size: 3.4, color: 'w', iconColor: 's'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _img(0, 0, 210, 110, hint: 'Photo du mois'),
              _box(0, 70, 210, 40, fill: '#004A148C', gradient: '#DD4A148C', gAngle: 90),
              _t('', 14, 78, 182, 30, font: 'GreatVibes', size: 20, color: 'w', align: 1, auto: 'month', month: m, tag: 'month'),
              _t('« Écrivez ici le verset ou la pensée du mois »', 20, 114, 170, 14, font: 'DMSerifDisplay', size: 4.4, color: 'p', align: 1),
              _cal(14, 132, 182, 132, year: s.year, month: m, style: 'grid', font: 'Poppins', headFill: 'p', lines: '#334A148C'),
              _box(0, 270, 210, 27, fill: 'p', tag: 'footer'),
              _t(_org(s), 14, 272, 182, 11, font: 'GreatVibes', size: 7, color: 'w', align: 1, tag: 'org'),
              ..._contacts(s, 14, 285, 182, size: 3.2, color: 'w', iconColor: 's'),
            ])),
  ),

  // 9. Annuel A3 portrait — affiche murale.
  CalendarTemplate(
    id: 'annuel_a3_affiche',
    name: 'Affiche annuelle',
    category: 'entreprise',
    format: 'a3',
    palette: 'Faso',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _img(0, 0, 297, 110, hint: 'Photo (bâtiment, équipe, produits…)'),
          _box(0, 60, 297, 50, fill: '#000B6B3A', gradient: '#EE0B6B3A', gAngle: 90),
          _img(14, 66, 38, 38, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 58, 70, 170, 20, font: 'Anton', size: 12, color: 'w', upper: true, tag: 'org'),
          _t(_slogan(s), 58, 91, 170, 10, size: 5, color: 'w', tag: 'slogan'),
          _t('${s.year}', 220, 64, 63, 40, font: 'Anton', size: 30, color: 's', align: 2),
          _pat('kente', 0, 110, 297, 8, size: 8),
          _cal(14, 126, 269, 262, year: s.year, yearMode: true, cols: 3, gap: 7, style: 'clean', font: 'Poppins', title: true, titleFont: 'Anton', headFill: 'none', headText: 'p', titleColor: 'p', titleUpper: true),
          _box(0, 396, 297, 24, fill: 'p'),
          ..._contacts(s, 14, 403, 269, size: 4.4, color: 'w', iconColor: 's'),
        ])),
  ),

  // 10. Annuel A3 paysage — panneau latéral.
  CalendarTemplate(
    id: 'annuel_a3_paysage',
    name: 'Panorama annuel',
    category: 'transport',
    format: 'a3l',
    palette: 'Bleu pro',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _box(0, 0, 120, 297, fill: 'p'),
          _img(0, 0, 120, 150, hint: 'Photo'),
          _img(14, 160, 40, 40, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 14, 204, 96, 26, font: 'BebasNeue', size: 14, color: 'w', upper: true, tag: 'org'),
          _t(_slogan(s), 14, 232, 96, 14, size: 4.6, color: 'w', tag: 'slogan'),
          _t('${s.year}', 14, 248, 96, 30, font: 'BebasNeue', size: 26, color: 's'),
          _box(120, 0, 4, 297, fill: 's'),
          _cal(136, 14, 270, 250, year: s.year, yearMode: true, cols: 4, gap: 6, style: 'rounded', font: 'Poppins', title: true, titleFont: 'BebasNeue', headFill: 'none', headText: 'p', titleColor: 'p', titleUpper: true, cellFill: '#0F0D3B66'),
          ..._contacts(s, 136, 276, 270, size: 4.2, color: 'i', iconColor: 'p'),
        ])),
  ),

  // 11. Annuel A4 — compact pour le bureau.
  CalendarTemplate(
    id: 'annuel_a4',
    name: 'Année en un coup d\'œil',
    category: 'restaurant',
    format: 'a4',
    palette: 'Saveurs',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _box(0, 0, 210, 46, fill: 'p'),
          _img(10, 8, 30, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 46, 9, 120, 16, font: 'Pacifico', size: 8, color: 'w', tag: 'org'),
          _t(_slogan(s), 46, 27, 120, 10, size: 3.8, color: 'w', tag: 'slogan'),
          _t('${s.year}', 150, 8, 50, 30, font: 'Anton', size: 20, color: 's', align: 2),
          _pat('wax', 0, 46, 210, 6, size: 6),
          _cal(10, 60, 190, 206, year: s.year, yearMode: true, cols: 3, gap: 5, style: 'clean', font: 'Poppins', title: true, titleFont: 'Pacifico', headFill: 'none', headText: 'p', titleColor: 'p'),
          _box(0, 274, 210, 23, fill: 'p'),
          ..._contacts(s, 10, 281, 190, size: 3.4, color: 'w', iconColor: 's'),
        ])),
  ),

  // 12. Annuel A3 wax — cadre en tissu.
  CalendarTemplate(
    id: 'annuel_wax',
    name: 'Cadre wax',
    category: 'boutique',
    format: 'a3',
    palette: 'Wax rose',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _pat('wax', 0, 0, 297, 420, size: 26, bg: 'w'),
          _box(16, 16, 265, 388, fill: 'w', radius: 10),
          _img(28, 28, 60, 60, circle: true, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 96, 30, 175, 30, font: 'Lobster', size: 15, color: 'p', tag: 'org'),
          _t(_slogan(s), 96, 62, 175, 12, size: 5, color: 'i', tag: 'slogan'),
          _t('${s.year}', 28, 94, 241, 36, font: 'Lobster', size: 28, color: 's', align: 1),
          _cal(28, 134, 241, 238, year: s.year, yearMode: true, cols: 3, gap: 7, style: 'circles', font: 'Poppins', title: true, titleFont: 'Lobster', headFill: 'none', headText: 'p', titleColor: 'p'),
          ..._contacts(s, 28, 384, 241, size: 4, color: 'i', iconColor: 'p'),
        ])),
  ),

  // 13. Chevalet de bureau — photo à gauche, mois à droite.
  CalendarTemplate(
    id: 'chevalet_pro',
    name: 'Chevalet Pro',
    category: 'entreprise',
    format: 'chevalet',
    palette: 'Bleu pro',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'p', layers: [
              _img(0, 0, 105, 148, hint: 'Photo'),
              _img(120, 16, 30, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
              _t(_org(s), 120, 50, 80, 24, font: 'BebasNeue', size: 10, color: 'w', upper: true, tag: 'cover_org'),
              _t('${s.year}', 120, 76, 80, 30, font: 'BebasNeue', size: 24, color: 's'),
              _t(_slogan(s), 120, 108, 80, 12, size: 3.6, color: 'w', tag: 'slogan'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _box(0, 0, 68, 148, fill: 'p', tag: 'side'),
              _img(0, 0, 68, 70, hint: 'Photo'),
              _t('', 6, 76, 58, 18, font: 'BebasNeue', size: 12, color: 'w', auto: 'month', month: m, upper: true, tag: 'month'),
              _t('${s.year}', 6, 94, 58, 10, font: 'BebasNeue', size: 7, color: 's', tag: 'year'),
              _t(_org(s), 6, 110, 58, 10, font: 'BebasNeue', size: 4.6, color: 'w', upper: true, tag: 'org'),
              _t(s.phone, 6, 122, 58, 8, size: 3, color: 'w', tag: 'phone'),
              _t(s.website.isEmpty ? s.address : s.website, 6, 131, 58, 8, size: 2.8, color: 's', tag: 'web'),
              _cal(76, 8, 126, 132, year: s.year, month: m, style: 'grid', font: 'Poppins', headFill: 'p', legend: true),
            ])),
  ),

  // 14. Chevalet kente — bande colorée en haut.
  CalendarTemplate(
    id: 'chevalet_kente',
    name: 'Chevalet Kente',
    category: 'restaurant',
    format: 'chevalet',
    palette: 'Kente',
    build: (s, t) => _monthly(s, t,
        cover: () => StudioPage(background: 'w', layers: [
              _pat('kente', 0, 0, 210, 40, size: 13),
              _img(14, 50, 50, 50, tag: 'logo', fit: 'contain', hint: 'Logo'),
              _t(_org(s), 70, 52, 126, 24, font: 'AlfaSlabOne', size: 9, color: 'i', tag: 'cover_org'),
              _t('${s.year}', 70, 76, 126, 30, font: 'AlfaSlabOne', size: 22, color: 'p'),
              _t(_slogan(s), 14, 112, 182, 10, size: 3.8, color: 's', align: 1, tag: 'slogan'),
              ..._contacts(s, prefix: 'cover_', 14, 132, 182, size: 3.2, color: 'i', iconColor: 'a'),
            ]),
        page: (m) => StudioPage(background: 'w', layers: [
              _pat('kente', 0, 0, 210, 14, size: 7, tag: 'band'),
              _t('', 10, 17, 110, 16, font: 'AlfaSlabOne', size: 10, color: 'i', auto: 'month', month: m, tag: 'month'),
              _t('${s.year}', 150, 18, 50, 14, font: 'AlfaSlabOne', size: 8, color: 'p', align: 2, tag: 'year'),
              _cal(10, 35, 190, 96, year: s.year, month: m, style: 'rounded', font: 'Poppins', headFill: 's', legend: false),
              _box(0, 135, 210, 13, fill: 'i', tag: 'footer'),
              _t(_org(s), 10, 136, 90, 11, font: 'AlfaSlabOne', size: 4, color: 'p', tag: 'org'),
              _t([s.phone, s.address].where((e) => e.isNotEmpty).join('  ·  '), 100, 136, 100, 11, size: 3, color: 'w', align: 2, tag: 'phone'),
            ])),
  ),
  // 15. Mural en colonnes — un jour par ligne, 12 mois côte à côte.
  CalendarTemplate(
    id: 'mural_colonnes',
    name: 'Mural en colonnes',
    category: 'entreprise',
    format: 'a3l',
    palette: 'Vert pharma',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _box(0, 0, 420, 60, fill: 'p', gradient: '#FF0B5D2A', gAngle: 0),
          _box(-20, 50, 290, 12, fill: 'w', rot: -3),
          _img(10, 8, 40, 40, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 55, 6, 240, 36, font: 'Lobster', size: 24, color: 'w', tag: 'org', shadow: true),
          _t('${s.year}', 300, 2, 110, 42, font: 'Anton', size: 34, color: 'w', align: 2, shadow: true),
          _t('', 340, 44, 70, 9, size: 4, color: 'w', bg: 'a', auto: 'hijri', year: s.year, align: 1, bold: true, radius: 2, tag: 'hijri'),
          _t(_slogan(s), 10, 64, 300, 13, size: 9, color: 'a', bold: true, upper: true, tag: 'slogan'),
          _t('Bonne année', 320, 64, 90, 13, font: 'KaushanScript', size: 9, color: 'p', align: 2, tag: 'voeux'),
          _box(0, 79, 420, 12, fill: 'p'),
          _t('Vos produits · vos services · votre activité', 10, 80, 400, 10, size: 6, color: 'w', bold: true, upper: true, align: 1, tag: 'activites'),
          _cal(8, 96, 404, 174, year: s.year, yearMode: true, layout: 'columns', gap: 3, font: 'Poppins', titleFill: 'p', titleColor: 'w', weekendFill: '#40E65100', satFill: '#1A138A3D', sunday: 's'),
          _box(0, 275, 420, 22, fill: 'p'),
          ..._contacts(s, 14, 282, 392, size: 4.4, color: 'w', iconColor: 's'),
        ])),
  ),

  // 16. Chevalet 12 mois — services à gauche, toute l'année d'un coup d'œil.
  CalendarTemplate(
    id: 'chevalet_12mois',
    name: 'Chevalet 12 mois',
    category: 'entreprise',
    format: 'chevalet',
    palette: 'Santé',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: '#FFF1F6FC', layers: [
          _img(6, 5, 50, 22, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 6, 28, 52, 10, font: 'RussoOne', size: 5, color: 'p', tag: 'org'),
          _t(_slogan(s), 6, 38, 52, 8, size: 2.8, color: 's', tag: 'slogan'),
          ..._services([('labo', 'Équipements'), ('pharmacie', 'Consommables'), ('diagnostic', 'Diagnostic'), ('outils', 'Maintenance')], 6, 52, 52,
              step: 18, icon: 10, size: 3.2),
          _img(62, 5, 100, 22, radius: 3, hint: 'Photo (bandeau)'),
          _t('${s.year}', 162, 1, 44, 27, font: 'RussoOne', size: 20, color: 'p', align: 2, shadow: true),
          _t('Votre activité principale', 62, 29, 142, 6, size: 3, color: 'w', bg: 'p', bold: true, align: 1, radius: 2, tag: 'activites'),
          _cal(62, 38, 142, 92, year: s.year, yearMode: true, cols: 4, gap: 2.5, style: 'clean', title: true, titleFill: 'p', titleFill2: 's', titleColor: 'w', titleUpper: true, headFill: 'none', headText: 'p', font: 'Poppins'),
          _box(0, 133, 210, 15, fill: 'p'),
          ..._contacts(s, 8, 137, 194, size: 3, color: 'w', iconColor: 's'),
        ])),
  ),

  // 17. Année scolaire — de septembre à août, photos et résultats.
  CalendarTemplate(
    id: 'ecole_annee_scolaire',
    name: 'Année scolaire',
    category: 'ecole',
    format: 'a3l',
    palette: 'Ciel',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: '#FFDDF0FB', layers: [
          _box(0, 0, 420, 6, fill: 'p'),
          _img(10, 12, 38, 38, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t('GROUPE SCOLAIRE', 52, 12, 200, 9, font: 'RussoOne', size: 6, color: 'a', tag: 'kicker'),
          _t(_org(s), 52, 21, 230, 18, font: 'RussoOne', size: 13, color: 'p', upper: true, tag: 'org'),
          _t(s.slogan.isEmpty ? 'Maternelle · Primaire · Secondaire' : s.slogan, 52, 41, 230, 8, size: 4.2, color: 'w', bg: 'a', bold: true, upper: true, tag: 'slogan'),
          for (var i = 0; i < 3; i++) ...[
            _img(12 + i * 92.0, 54, 86, 52, tag: 'galerie${i + 1}', radius: 2, stroke: 'w', strokeWidth: 1.5),
            _t('Activité ${i + 1}', 12 + i * 92.0, 107, 86, 6, size: 3, color: 'w', bg: 'a', align: 1, tag: 'legende${i + 1}'),
          ],
          _img(300, 12, 100, 100, circle: true, stroke: 'w', strokeWidth: 3, hint: 'Photo de l\'école'),
          _box(332, 4, 36, 18, fill: 'p', radius: 4),
          _t('${s.year}', 332, 5, 36, 16, font: 'RussoOne', size: 9, color: 'w', align: 1),
          _t('ANNÉE SCOLAIRE', 12, 116, 70, 8, font: 'RussoOne', size: 5, color: 'p', valign: 0.5),
          _t('', 82, 116, 70, 8, font: 'RussoOne', size: 5, color: 'a', auto: 'schoolYear', year: s.year, valign: 0.5),
          _cal(12, 126, 292, 140, year: s.year, yearMode: true, layout: 'columns', from: 9, gap: 2, font: 'Poppins', titleFill: 'p', titleColor: 'w'),
          _box(310, 116, 100, 150, fill: 'w', radius: 3),
          _t('RÉSULTATS AUX EXAMENS', 310, 116, 100, 10, size: 4.2, color: 'w', bg: '#FF2E9E48', bold: true, align: 1, valign: 0.5, tag: 'resultats'),
          for (final (i, e) in ['CEP', 'BEPC', 'BAC', 'CAP', 'CONCOURS'].indexed) ...[
            _t(e, 314, 130 + i * 27.0, 30, 12, size: 3.6, color: 'w', bg: 'a', bold: true, align: 1, valign: 0.5, tag: 'examen${i + 1}'),
            _t('Taux de réussite : … %', 347, 130 + i * 27.0, 60, 12, size: 3.4, color: 'i', valign: 0.5, tag: 'taux${i + 1}'),
          ],
          _box(0, 270, 420, 27, fill: 'p'),
          ..._contacts(s, 14, 279, 392, size: 4.4, color: 'w', iconColor: 's'),
        ])),
  ),

  // 18. Anniversaire — grande photo, cadres, année verticale.
  CalendarTemplate(
    id: 'anniversaire_photos',
    name: 'Anniversaire en photos',
    category: 'famille',
    format: 'a3',
    palette: 'Bleu pro',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: '#FFD6E9FB', layers: [
          _t('JOYEUX ANNIVERSAIRE', 10, 8, 200, 14, size: 9, color: 'i', bg: 'w', spacing: 2.5, bold: true, tag: 'titre'),
          _img(70, 30, 140, 212, hint: 'Photo principale'),
          _t('Reine', 22, 58, 40, 13, size: 7, color: 'i', bg: '#FFF9C623', align: 1, bold: true, tag: 'surnom'),
          _t(s.org.isEmpty ? 'Prénom' : s.org, 10, 74, 110, 26, size: 18, color: 'p', bg: 'w', upper: true, tag: 'org'),
          _t('En ce jour unique, je célèbre ta vie et tout l\'amour que nous partageons. Joyeux anniversaire !', 10, 106, 64, 40, size: 3.8, color: 'i', tag: 'message'),
          _img(10, 152, 58, 70, tag: 'galerie1', stroke: 'w', strokeWidth: 3),
          for (var i = 0; i < 3; i++) _img(222, 10 + i * 80.0, 66, 74, tag: 'galerie${i + 2}', stroke: 'w', strokeWidth: 3),
          _box(-20, 238, 340, 10, fill: 'a', rot: -4),
          _box(0, 248, 297, 172, fill: 'p'),
          _box(10, 262, 66, 148, fill: 'w', radius: 3),
          _t('VŒUX POUR LA NOUVELLE ANNÉE', 14, 266, 58, 32, font: 'Anton', size: 9, color: 'p', tag: 'voeux_titre'),
          _t('■ Santé, bonheur et réussite pour toi et les tiens.\n\n■ Que chaque jour soit une fête.', 14, 302, 58, 100, size: 3.6, color: 'i', tag: 'voeux'),
          _t('', 80, 260, 22, 152, font: 'Anton', size: 30, color: 'a', align: 1, auto: 'yearVertical', year: s.year),
          _box(104, 258, 186, 156, fill: 'w', radius: 3),
          _cal(107, 262, 180, 148, year: s.year, yearMode: true, cols: 4, gap: 3, style: 'clean', title: true, numbered: true, titleFill: 'p', titleColor: 'w', headFill: 'none', headText: 'p', font: 'Poppins'),
        ])),
  ),

  // 19. Agence — onglets de couleur numérotés.
  CalendarTemplate(
    id: 'agence_couleurs',
    name: 'Agence couleurs',
    category: 'entreprise',
    format: 'a4l',
    palette: 'Agence',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _img(10, 6, 60, 24, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _box(8, 34, 106, 104, fill: '#FFF5F5F7', radius: 3),
          _t('NOTRE FORCE', 12, 38, 98, 7, size: 4.4, color: 's', bold: true, tag: 'bloc1_titre'),
          _t('Une équipe jeune et créative, à votre écoute pour réussir vos projets.', 12, 46, 98, 30, size: 3.2, color: 'i', tag: 'bloc1'),
          _t('NOS DOMAINES D\'EXPERTISE', 12, 80, 98, 7, size: 4.4, color: 's', bold: true, tag: 'bloc2_titre'),
          _t('Communication, impression, création graphique, événementiel, marketing digital…', 12, 88, 98, 46, size: 3.2, color: 'i', tag: 'bloc2'),
          _t('${s.year}', 10, 142, 104, 32, font: 'RussoOne', size: 26, color: 'i'),
          _t(_org(s), 120, 6, 168, 14, font: 'BebasNeue', size: 12, color: 's', align: 2, upper: true, tag: 'org'),
          _t(_slogan(s), 120, 20, 168, 10, font: 'BebasNeue', size: 6, color: 'p', align: 2, upper: true, tag: 'slogan'),
          _faded(_img(122, 34, 168, 138, hint: 'Photo de fond'), 0.45),
          _cal(124, 36, 164, 134, year: s.year, yearMode: true, cols: 4, gap: 3, style: 'rounded', title: true, rainbow: true, numbered: true, titleColor: 'w', headFill: 'none', headText: 'i', cellFill: '#D9FFFFFF', font: 'Poppins'),
          _box(-10, 176, 320, 6, fill: 's', rot: -1.5),
          _box(0, 180, 297, 30, fill: 'p'),
          ..._contacts(s, 12, 190, 273, size: 3.6, color: 'w', iconColor: 's'),
        ])),
  ),

  // 20. Mural services — un semestre par page, recto et verso.
  CalendarTemplate(
    id: 'mural_semestres',
    name: 'Mural 2 semestres',
    category: 'boutique',
    format: 'a3l',
    palette: 'Ciel',
    yearly: true,
    pageCount: 2,
    build: (s, t) => _multi(s, t, [
      for (final half in [0, 1])
        (
          half == 0 ? 'Janvier – Juin' : 'Juillet – Décembre',
          () => StudioPage(background: '#FFEAF4FD', layers: [
                _img(12, 8, 70, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
                _t(_org(s), 12, 38, 90, 10, font: 'RussoOne', size: 6, color: 'p', tag: 'org'),
                _t('• Service 1     • Service 2\n• Service 3     • Service 4', 110, 8, 200, 34, size: 5, bold: true, color: 'p', upper: true, tag: 'services'),
                _img(318, 6, 94, 44, radius: 3, hint: 'Vos produits'),
                _cal(12, 54, 330, 210, year: s.year, yearMode: true, layout: 'columns', from: half == 0 ? 1 : 7, count: 6, gap: 2, font: 'Poppins', titleFill: 'p', titleColor: 'w', weekendFill: '#261565C0', satFill: '#12000000'),
                _t('${s.year}', 348, 56, 66, 42, font: 'Lobster', size: 28, color: 'p', align: 1, shadow: true),
                _t(half == 0 ? '1er semestre' : '2e semestre', 348, 98, 66, 8, size: 4, color: 's', align: 1, bold: true, tag: 'semestre${half + 1}'),
                _img(350, 110, 62, 72, tag: 'produit${half * 2 + 1}', radius: 3),
                _img(350, 188, 62, 72, tag: 'produit${half * 2 + 2}', radius: 3),
                _t(_slogan(s), 60, 267, 300, 9, size: 4.6, color: 'a', bg: 'w', align: 1, bold: true, radius: 4, tag: 'slogan'),
                _box(0, 280, 420, 17, fill: 'p'),
                ..._contacts(s, 14, 284, 392, size: 4, color: 'w', iconColor: 's'),
              ]),
        ),
    ]),
  ),

  // 21. Grande photo et cartes arrondies.
  CalendarTemplate(
    id: 'photo_cartes',
    name: 'Photo et cartes',
    category: 'entreprise',
    format: 'a3l',
    palette: 'Faso',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _img(130, 0, 290, 270, hint: 'Grande photo de fond'),
          _box(130, 0, 290, 270, fill: 'w', opacity: 0.35),
          _img(10, 8, 30, 30, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _t(_org(s), 42, 8, 120, 18, font: 'BebasNeue', size: 14, color: 'p', tag: 'org'),
          _t(_slogan(s), 42, 26, 120, 8, size: 4, color: 'i', tag: 'slogan'),
          _img(10, 62, 76, 76, circle: true, stroke: 'p', strokeWidth: 2, tag: 'rond1'),
          _img(80, 48, 56, 56, circle: true, stroke: 'p', strokeWidth: 2, tag: 'rond2'),
          _img(72, 110, 48, 48, circle: true, stroke: 'p', strokeWidth: 2, tag: 'rond3'),
          _t('Faites confiance à', 10, 166, 120, 10, size: 6, color: 'i', tag: 'accroche1'),
          _t('Votre slogan fort', 10, 176, 120, 22, font: 'Anton', size: 16, color: 'p', tag: 'accroche2'),
          for (var i = 0; i < 3; i++) _t('Service ${i + 1}', 10 + i * 40.0, 202, 36, 8, size: 3.6, color: 'w', bg: 'p', align: 1, tag: 'pill${i + 1}'),
          ..._contactsCol(s, 10, 218, 118, size: 3.8),
          _t('Bonne et heureuse année', 160, 12, 170, 12, size: 8, color: 'p', tag: 'voeux'),
          _t('${s.year}', 160, 24, 160, 42, font: 'Anton', size: 34, color: 'p'),
          _cal(160, 72, 250, 180, year: s.year, yearMode: true, cols: 4, gap: 5, style: 'rounded', title: true, titleColor: 'p', titleFont: 'Poppins', headFill: 'none', headText: 'p', cellFill: '#E6FFFFFF', font: 'Poppins'),
          _t('Nos partenaires : …', 160, 258, 250, 8, size: 3.6, color: 'i', align: 2, tag: 'partenaires'),
          _pat('chevrons', 0, 272, 420, 25, size: 8, bg: 'w', c1: 'p', c2: 'p', c3: 'p', opacity: 0.6),
        ])),
  ),

  // 22. Boutique services — onglets alternés et fêtes sous chaque mois.
  CalendarTemplate(
    id: 'boutique_services',
    name: 'Boutique et services',
    category: 'boutique',
    format: 'a3',
    palette: 'Wax rose',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: 'w', layers: [
          _box(170, -40, 180, 120, fill: 'p', oval: true, opacity: 0.85),
          _img(20, 6, 70, 34, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _img(120, 20, 170, 150, hint: 'Photo (vous ou vos produits)'),
          _t('Services', 18, 46, 60, 14, size: 8, color: 'w', bg: '#FF2E7D32', bold: true, align: 1, radius: 4, tag: 'services_titre', shadow: true),
          _box(10, 62, 110, 92, fill: 'p', radius: 6),
          _t('• Service 1\n• Service 2\n• Service 3\n• Service 4\n• Service 5\n• Etc…', 16, 66, 100, 84, size: 6, color: 'w', bold: true, tag: 'services'),
          _t('${s.year}', 14, 156, 100, 30, font: 'AbrilFatface', size: 24, color: '#FF2E7D32'),
          _t('Anniversaire · Mariage · Fêtes · Cadeaux…', 130, 172, 160, 16, size: 4.2, color: 'i', tag: 'occasions'),
          _box(10, 192, 277, 12, fill: 'p'),
          _t('BONNE ET HEUREUSE ANNÉE ${s.year}', 10, 193, 277, 10, size: 5.4, color: 'w', bold: true, align: 1, valign: 0.5, tag: 'voeux'),
          _cal(10, 210, 277, 178, year: s.year, yearMode: true, cols: 4, gap: 5, style: 'clean', title: true, titleFont: 'AbrilFatface', titleFill: 'p', titleFill2: '#FF2E7D32', titleColor: 'w', headFill: 'p', headText: 'w', holidayFill: 'p', miniLegend: true, font: 'Poppins'),
          ..._contacts(s, 14, 398, 270, size: 4.4, color: 'i', iconColor: 'p'),
        ])),
  ),

  // 23. Félicitations — portrait, année verticale, mois en 3 colonnes.
  CalendarTemplate(
    id: 'felicitations',
    name: 'Félicitations',
    category: 'famille',
    format: 'a3',
    palette: 'Terre',
    yearly: true,
    build: (s, t) => _single(s, t, () => StudioPage(background: '#FFFBF5EC', layers: [
          _img(0, 0, 160, 230, hint: 'Portrait'),
          _img(190, 12, 40, 40, tag: 'logo', fit: 'contain', hint: 'Logo'),
          _img(240, 12, 40, 40, tag: 'logo2', fit: 'contain', hint: 'Logo 2'),
          _t('Félicitations', 168, 60, 124, 22, font: 'GreatVibes', size: 16, color: 'p', align: 1, tag: 'titre'),
          _t('pour votre diplôme', 168, 82, 124, 10, size: 5, color: 'p', bold: true, upper: true, align: 1, tag: 'occasion'),
          _box(166, 100, 126, 44, fill: 'p', radius: 22),
          _t(s.org.isEmpty ? 'Prénom NOM' : s.org, 172, 104, 114, 22, font: 'DMSerifDisplay', size: 10, color: 'w', align: 1, valign: 0.5, tag: 'org'),
          _t(s.slogan.isEmpty ? 'Titre · date' : s.slogan, 172, 126, 114, 12, size: 3.6, color: 's', align: 1, tag: 'slogan'),
          _cal(20, 238, 232, 166, year: s.year, yearMode: true, cols: 3, gap: 5, style: 'clean', title: true, titleFill: 'p', titleColor: 'w', titleFont: 'DMSerifDisplay', headFill: 'none', headText: 'p', font: 'Poppins'),
          _t('', 258, 236, 30, 170, font: 'RussoOne', size: 30, color: 'p', align: 1, auto: 'yearVertical', year: s.year),
          _t('Avec l\'amour de la famille', 20, 408, 257, 8, size: 3.6, color: 'p', align: 1, tag: 'signature'),
        ])),
  ),
];

CalendarTemplate templateById(String id) =>
    calendarTemplates.firstWhere((t) => t.id == id, orElse: () => calendarTemplates.first);

/// Change l'année de tout le document (calendriers, titres, jours fériés).
void setDocumentYear(StudioDoc doc, int year) {
  final old = doc.pages
      .expand((p) => p.layers)
      .map((l) => (l.props['year'] as num?)?.toInt())
      .whereType<int>()
      .firstOrNull;
  for (final p in doc.pages) {
    for (final l in p.layers) {
      if (l.props.containsKey('year')) l.props['year'] = year;
      if (old != null && l.type == LayerType.text && l.props['auto'] == null && l.text.contains('$old')) {
        l.text = l.text.replaceAll('$old', '$year');
      }
    }
  }
  if (old != null) doc.name = doc.name.replaceAll('$old', '$year');
  doc.holidays = defaultHolidaysBF(year);
}
