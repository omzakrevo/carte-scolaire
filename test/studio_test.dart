import 'dart:convert';

import 'package:carte_scolaire/studio/apparel_export.dart';
import 'package:carte_scolaire/studio/apparel_templates.dart';
import 'package:carte_scolaire/studio/calendar_logic.dart';
import 'package:carte_scolaire/studio/garments.dart';
import 'package:carte_scolaire/studio/calendar_templates.dart';
import 'package:carte_scolaire/studio/creation_templates.dart';
import 'package:carte_scolaire/studio/studio_pdf.dart';
import 'package:carte_scolaire/studio/product_mockup.dart';
import 'package:carte_scolaire/studio/scan_tools.dart';
import 'package:carte_scolaire/studio/pdf_tools.dart';
import 'package:carte_scolaire/services/sheet_reader.dart';
import 'package:image/image.dart' as img;
import 'package:carte_scolaire/studio/studio_editor.dart';
import 'package:carte_scolaire/studio/studio_models.dart';
import 'package:carte_scolaire/studio/studio_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('calcul du calendrier', () {
    test('grille de novembre 2026 (commence un dimanche)', () {
      final g = monthGrid(2026, 11);
      expect(g.first, [0, 0, 0, 0, 0, 0, 1]);
      expect(g.expand((w) => w).where((d) => d > 0), hasLength(30));
      expect(g.every((w) => w.length == 7), isTrue);
    });

    test('février bissextile et semaine commençant le dimanche', () {
      expect(daysInMonth(2028, 2), 29);
      expect(daysInMonth(2027, 2), 28);
      expect(monthGrid(2026, 11, mondayFirst: false).first.first, 1);
    });

    test('Pâques et jours fériés', () {
      expect(easterSunday(2026), DateTime.utc(2026, 4, 5));
      expect(easterSunday(2027), DateTime.utc(2027, 3, 28));
      final h = parseHolidays(defaultHolidaysBF(2026));
      expect(h[(8, 5)], 'Indépendance');
      expect(h[(4, 6)], 'Lundi de Pâques');
      expect(h[(5, 14)], 'Ascension');
      expect(parseHolidays('16/06 Tabaski\nligne invalide\n32/01 x'), {(6, 16): 'Tabaski'});
    });
  });

  group('modèles', () {
    final seed = CalendarSeed(year: 2027, org: 'Maquis Le Baobab', phone: '+226 70 00 00 00', address: 'Ouagadougou');

    test('chaque modèle fabrique un document complet', () {
      expect(calendarTemplates.length, greaterThanOrEqualTo(23));
      expect(calendarTemplates.map((t) => t.id).toSet(), hasLength(calendarTemplates.length));
      for (final t in calendarTemplates) {
        final d = t.build(seed, t);
        expect(d.pages, hasLength(t.yearly ? t.pageCount : 13), reason: t.id);
        expect(d.widthMm, formatById(t.format).widthMm);
        final cals = d.pages.expand((p) => p.layers).where((l) => l.type == LayerType.calendar).toList();
        expect(cals, isNotEmpty, reason: t.id);
        expect(cals.every((l) => l.props['year'] == 2027), isTrue, reason: t.id);
        if (!t.yearly) {
          expect([for (final l in cals) l.props['month']], [for (var m = 1; m <= 12; m++) m], reason: t.id);
        }
      }
    });

    test('enregistrement JSON sans perte', () {
      final t = calendarTemplates.first;
      final d = t.build(seed, t);
      final back = StudioDoc.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
    });

    test('calques reliés : le texte change partout, le mois reste propre à chaque page', () {
      final t = templateById('transport_express');
      final d = t.build(seed, t);
      final org = d.pages[1].layers.firstWhere((l) => l.tag == 'org');
      org.text = 'Rakieta';
      org.fontSize = 9;
      d.propagate(org);
      final others = d.pages.skip(2).map((p) => p.layers.firstWhere((l) => l.tag == 'org'));
      expect(others.every((l) => l.text == 'Rakieta' && l.fontSize == 9), isTrue);
      final cal = d.pages[1].layers.firstWhere((l) => l.type == LayerType.calendar);
      cal.props['style'] = 'circles';
      d.propagate(cal);
      final march = d.pages[3].layers.firstWhere((l) => l.type == LayerType.calendar);
      expect(march.props['style'], 'circles');
      expect(march.props['month'], 3);
      final title = d.pages[3].layers.firstWhere((l) => l.tag == 'month');
      expect(autoText(title), 'Mars');
    });

    test('changer l\'année met tout à jour', () {
      final t = templateById('annuel_a4');
      final d = t.build(seed, t);
      setDocumentYear(d, 2028);
      final cal = d.pages.first.layers.firstWhere((l) => l.type == LayerType.calendar);
      expect(cal.props['year'], 2028);
      expect(d.pages.first.layers.any((l) => l.text == '2028'), isTrue);
      expect(d.holidays, contains('Lundi de Pâques'));
    });

    test('mois en colonnes, année scolaire et semestres', () {
      final school = templateById('ecole_annee_scolaire').build(seed, templateById('ecole_annee_scolaire'));
      final cal = school.pages.first.layers.firstWhere((l) => l.type == LayerType.calendar);
      expect(cal.props['layout'], 'columns');
      expect(cal.props['from'], 9);
      final sy = school.pages.first.layers.firstWhere((l) => l.props['auto'] == 'schoolYear');
      expect(autoText(sy), '2027-2028');
      expect(hijriYears(2026), '1447-1448');
      final t = templateById('mural_semestres');
      final d = t.build(seed, t);
      final c1 = d.pages[0].layers.firstWhere((l) => l.type == LayerType.calendar);
      final c2 = d.pages[1].layers.firstWhere((l) => l.type == LayerType.calendar);
      c1.props['style'] = 'x';
      d.propagate(c1);
      expect(c2.props['from'], 7);
      expect(c2.props['style'], 'x');
    });

    test('palette : les couleurs du document suivent', () {
      final pal = studioPalettes.first.copy();
      expect(resolveColor('p', pal), pal.primary);
      expect(resolveColor('none', pal), isNull);
      expect(resolveColor('#FF112233', pal), const Color(0xFF112233));
      expect(hexToColor(colorToHex(const Color(0x80ABCDEF))), const Color(0x80ABCDEF));
    });
  });

  testWidgets('rendu de toutes les pages de chaque modèle', (tester) async {
    final seed = CalendarSeed(year: 2027, org: 'Boutique Wend-Panga', phone: '70 00 00 00');
    for (final t in calendarTemplates) {
      final d = t.build(seed, t);
      for (final p in d.pages.take(3)) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: Center(child: FittedBox(child: StudioPageView(doc: d, page: p, u: 2, editing: true)))),
        ));
        expect(tester.takeException(), isNull, reason: '${t.id} / ${p.name}');
      }
    }
  });

  testWidgets('éditeur : ajouter un texte, le déplacer, annuler', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final t = templateById('entreprise_prestige');
    final d = t.build(CalendarSeed(year: 2027, org: 'Test'), t);
    await tester.pumpWidget(MaterialApp(home: StudioEditorScreen(doc: d)));
    await tester.pumpAndSettle();
    expect(find.text('Couverture'), findsOneWidget);

    final before = d.pages.first.layers.length;
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Texte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Bonne année');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(d.pages.first.layers, hasLength(before + 1));
    final added = d.pages.first.layers.last;
    expect(added.text, 'Bonne année');

    final x0 = added.x;
    await tester.drag(find.text('Bonne année'), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(added.x, greaterThan(x0));

    // Barre d'outils du texte sélectionné.
    expect(find.text('Police'), findsOneWidget);
    await tester.tap(find.byTooltip('Annuler'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Changer de page.
    await tester.tap(find.text('Janvier'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  group('vêtements', () {
    test('formes : toutes les sortes ont un corps, des pièces et une silhouette', () {
      for (final k in garmentKinds.keys) {
        for (final back in [false, true]) {
          final s = garmentShape(k, back);
          final b = s.outline.getBounds();
          expect(b.width, greaterThan(400), reason: k);
          expect(b.right, lessThanOrEqualTo(garmentPageW), reason: k);
          expect(b.bottom, lessThanOrEqualTo(garmentPageH), reason: k);
          expect(s.pieces.length, s.hasSleeves ? 3 : 1, reason: k);
        }
      }
    });

    test('chaque modèle a un devant et un dos avec le vêtement', () {
      expect(apparelTemplates.length, greaterThanOrEqualTo(12));
      expect(apparelTemplates.map((t) => t.id).toSet(), hasLength(apparelTemplates.length));
      for (final t in apparelTemplates) {
        final d = t.build(ApparelSeed(org: 'AS Koudougou'));
        expect(d.pages, hasLength(2), reason: t.id);
        expect(d.kind, 'apparel');
        for (final (i, p) in d.pages.indexed) {
          final g = p.layers.where((l) => l.type == LayerType.garment).toList();
          expect(g, hasLength(1), reason: t.id);
          expect(g.first.props['side'], i == 0 ? 'front' : 'back');
          expect(artworkBounds(p), isNotNull, reason: '${t.id} ${p.name}');
        }
      }
    });

    test('changer le type sur le devant change aussi le dos, chacun garde son côté', () {
      final d = apparelTemplateById('foot_etalons').build(ApparelSeed());
      final front = d.pages[0].layers.firstWhere((l) => l.type == LayerType.garment);
      front.props['kind'] = 'polo';
      front.props['body'] = '#FF112233';
      d.propagate(front);
      final back = d.pages[1].layers.firstWhere((l) => l.type == LayerType.garment);
      expect(back.props['kind'], 'polo');
      expect(back.props['body'], '#FF112233');
      expect(back.props['side'], 'back');
      expect(front.props['side'], 'front');
    });

    test('joueurs : lecture de la liste et dos personnalisé', () {
      final p = parsePlayers('KABORÉ ; 10 ; L\nOuédraogo,7,xxl\n\nSawadogo;9');
      expect(p, hasLength(3));
      expect(p[0].size, 'L');
      expect(p[1].size, '2XL');
      expect(p[2].size, 'M');
      final d = apparelTemplateById('foot_rayures').build(ApparelSeed());
      final back = pageForPlayer(d.pages[1], p[1]);
      expect(back.layers.firstWhere((l) => l.props['role'] == 'name').text, 'Ouédraogo');
      expect(back.layers.firstWhere((l) => l.props['role'] == 'number').text, '7');
      // La page d'origine n'est pas touchée.
      expect(d.pages[1].layers.firstWhere((l) => l.props['role'] == 'number').text, '10');
      expect(garmentScale('XL'), greaterThan(garmentScale('M')));
    });
  });

  testWidgets('rendu des vêtements (devant et dos)', (tester) async {
    for (final t in apparelTemplates) {
      final d = t.build(ApparelSeed(org: 'Test'));
      for (final p in d.pages) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: Center(child: FittedBox(child: StudioPageView(doc: d, page: p, u: 0.5, editing: true)))),
        ));
        expect(tester.takeException(), isNull, reason: '${t.id} / ${p.name}');
      }
    }
  });

  testWidgets('éditeur vêtement : outils du vêtement et joueurs', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final d = apparelTemplateById('polo_pro').build(ApparelSeed(org: 'Test'));
    await tester.pumpWidget(MaterialApp(home: StudioEditorScreen(doc: d)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vêtement'));
    await tester.pumpAndSettle();
    expect(find.text('Design'), findsOneWidget);
    await tester.tap(find.text('Design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rayures verticales'));
    await tester.pumpAndSettle();
    expect(d.pages[0].layers.first.props['design'], 'rayures_v');
    expect(d.pages[1].layers.first.props['design'], 'rayures_v');
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  group('créations', () {
    test('chaque modèle fabrique un document libre', () {
      expect(creationTemplates.length, greaterThanOrEqualTo(45));
      expect(creationTemplates.map((t) => t.id).toSet(), hasLength(creationTemplates.length));
      for (final t in creationTemplates) {
        expect(creationTypes.containsKey(t.type), isTrue, reason: t.id);
        final d = t.create(CreationSeed(org: 'Boutique Wend-Panga', services: 'Tresses ; Pédicure\nMassage'));
        expect(d.pages, isNotEmpty, reason: t.id);
        expect(d.kind, 'free');
        expect(d.linked, isFalse);
        expect(d.widthMm, formatById(t.format).widthMm, reason: t.id);
        final back = StudioDoc.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
        expect(back.pages.length, d.pages.length);
      }
      for (final type in creationTypes.keys) {
        expect(creationTemplates.any((t) => t.type == type), isTrue, reason: type);
      }
    });

    test('code-barres EAN-13 et feuilles A4', () {
      expect(ean13Check('400638133393'), 1);
      expect(ean13Digits('4006381333931'), '4006381333931');
      expect(ean13Digits('400638133393'), '4006381333931');
      expect(ean13Digits('12ab'), isNull);
      expect(ean13Modules('4006381333931'), hasLength(95));
      expect(copiesPerA4(85, 55), 10);
      expect(copiesPerA4(35, 45), 30);
      expect(copiesPerA4(210, 297), 0);
      // Tickets et étiquettes de 20 cm : marge réduite, ils tiennent sur A4.
      expect(copiesPerA4(200, 70), 4);
      expect(copiesPerA4(200, 80), 3);
    });

    test('numérotation des tickets', () {
      expect(numberedText('N° 0001', 42), 'N° 0042');
      expect(numberedText('Ticket n°7', 12), 'Ticket n°12');
      expect(numberedText('Numéro', 3), 'Numéro 3');
      final t = creationTemplates.firstWhere((t) => t.id == 'ticket_evenement').create(CreationSeed());
      expect(hasNumbering(t), isTrue);
      expect(t.pages.first.layers.where(isNumberLayer), hasLength(1));
    });

    test('formats des maquettes produits', () {
      for (final f in mockupProducts.keys) {
        expect(formatById(f).id, f);
        expect(creationTemplates.any((t) => t.format == f), isTrue, reason: f);
      }
    });
  });

  testWidgets('rendu de toutes les créations', (tester) async {
    for (final t in creationTemplates) {
      final d = t.create(CreationSeed(org: 'Test'));
      final f = formatById(t.format);
      final u = 300 / (f.widthMm > f.heightMm ? f.widthMm : f.heightMm);
      for (final p in d.pages) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: Center(child: FittedBox(child: StudioPageView(doc: d, page: p, u: u, editing: true)))),
        ));
        expect(tester.takeException(), isNull, reason: '${t.id} / ${p.name}');
      }
    }
  });

  group('outils PDF', () {
    test('redressement et rendus d\'une photo de feuille', () {
      // Feuille grise un peu sombre en bas, avec un trait noir.
      final src = img.Image(width: 400, height: 300, numChannels: 3);
      for (var y = 0; y < 300; y++) {
        for (var x = 0; x < 400; x++) {
          final v = 200 - y ~/ 6;
          src.setPixelRgb(x, y, v, v, v - 10);
        }
      }
      for (var x = 100; x < 300; x++) {
        for (var y = 140; y < 161; y++) {
          src.setPixelRgb(x, y, 10, 10, 10);
        }
      }
      for (final f in scanFilters.keys) {
        final out = processScanImage(src, const [(0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9)], f, maxSide: 300);
        expect(out.width, greaterThan(100), reason: f);
        expect(out.height, greaterThan(100), reason: f);
        if (f != 'original') {
          // Le papier devient (presque) blanc, le trait reste foncé.
          expect(out.getPixel(10, 10).r, greaterThan(200), reason: f);
          expect(out.getPixel(out.width ~/ 2, out.height ~/ 2).r, lessThan(120), reason: f);
        }
      }
    });

    test('détection automatique de la feuille', () {
      // Fond sombre, feuille blanche légèrement de travers.
      final src = img.Image(width: 400, height: 300, numChannels: 3);
      img.fill(src, color: img.ColorRgb8(60, 50, 40));
      bool inside(double x, double y) {
        // Quadrilatère (90,50) (330,70) (310,260) (70,240).
        double side(double ax, double ay, double bx, double by) => (bx - ax) * (y - ay) - (by - ay) * (x - ax);
        return side(90, 50, 330, 70) >= 0 && side(330, 70, 310, 260) >= 0 && side(310, 260, 70, 240) >= 0 && side(70, 240, 90, 50) >= 0;
      }

      for (var y = 0; y < 300; y++) {
        for (var x = 0; x < 400; x++) {
          if (inside(x.toDouble(), y.toDouble())) src.setPixelRgb(x, y, 235, 235, 230);
        }
      }
      final c = detectCornersImage(src);
      expect(c, isNotNull);
      const want = [(90 / 399, 50 / 299), (330 / 399, 70 / 299), (310 / 399, 260 / 299), (70 / 399, 240 / 299)];
      for (var i = 0; i < 4; i++) {
        expect((c![i].$1 - want[i].$1).abs(), lessThan(0.04), reason: 'coin $i x');
        expect((c[i].$2 - want[i].$2).abs(), lessThan(0.04), reason: 'coin $i y');
      }
      // Photo uniforme : rien à trouver.
      final flat = img.Image(width: 200, height: 150, numChannels: 3);
      img.fill(flat, color: img.ColorRgb8(128, 128, 128));
      expect(detectCornersImage(flat), isNull);
    });

    test('texte reconnu remis en lignes', () {
      final t = wordsToText(const [
        OcrWord('monde', 60, 10, 40, 12),
        OcrWord('Bonjour', 10, 11, 45, 12),
        OcrWord('Ligne', 10, 40, 30, 12),
        OcrWord('deux', 45, 41, 30, 12),
      ]);
      expect(t, 'Bonjour monde\nLigne deux');
    });

    test('PDF à partir de pages scannées', () async {
      final im = img.Image(width: 200, height: 280, numChannels: 3);
      img.fill(im, color: img.ColorRgb8(255, 255, 255));
      final jpg = img.encodeJpg(im);
      final pdf = await scansToPdf([ScanPage(jpg, 200, 280), ScanPage(jpg, 200, 280)]);
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    });
  });

  testWidgets('maquettes mug, sac et casquette', (tester) async {
    final im = img.Image(width: 400, height: 170, numChannels: 3);
    img.fill(im, color: img.ColorRgb8(200, 30, 30));
    final jpg = img.encodeJpg(im);
    await tester.runAsync(() async {
      for (final f in mockupProducts.keys) {
        final png = await renderProductMockup(f, jpg);
        expect(png.length, greaterThan(1000), reason: f);
        final pdf = await buildMockupPdf('Test', png);
        expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      }
    });
  });
}
