import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:screenshot/screenshot.dart';

import '../card_kinds.dart';
import '../services/license.dart';
import '../widgets/common.dart';
import 'calendar_logic.dart';
import 'apparel_export.dart';
import 'apparel_templates.dart';
import 'calendar_templates.dart';
import 'garments.dart';
import 'studio_images.dart';
import 'studio_models.dart';
import 'product_mockup.dart';
import 'studio_pdf.dart';
import 'studio_render.dart';
import 'studio_store.dart';
import 'studio_widgets.dart';

/// Éditeur libre d'un document du Studio.
class StudioEditorScreen extends StatefulWidget {
  final StudioDoc doc;
  const StudioEditorScreen({super.key, required this.doc});

  @override
  State<StudioEditorScreen> createState() => _StudioEditorScreenState();
}

class _StudioEditorScreenState extends State<StudioEditorScreen> {
  late final StudioDoc doc = widget.doc;
  int _page = 0;
  String? _selected;
  double _zoom = 1;
  final _undo = <String>[];
  final _redo = <String>[];
  Timer? _saveTimer;
  bool _dirty = false;
  bool _snapX = false, _snapY = false;

  StudioPage get page => doc.pages[_page.clamp(0, doc.pages.length - 1)];

  StudioLayer? get sel {
    if (_selected == null) return null;
    for (final l in page.layers) {
      if (l.id == _selected) return l;
    }
    return null;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_dirty) _save();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Annuler / refaire, enregistrement.

  String _snapshot() => jsonEncode({
        'pages': [for (final p in doc.pages) p.toJson()],
        'palette': doc.palette.toJson(),
        'holidays': doc.holidays,
        'linked': doc.linked,
        'name': doc.name,
      });

  void _restore(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    doc.pages = [for (final p in j['pages'] as List) StudioPage.fromJson((p as Map).cast<String, dynamic>())];
    doc.palette = StudioPalette.fromJson((j['palette'] as Map).cast<String, dynamic>());
    doc.holidays = j['holidays'] as String;
    doc.linked = j['linked'] as bool;
    doc.name = j['name'] as String;
    if (_page >= doc.pages.length) _page = doc.pages.length - 1;
  }

  /// À appeler avant une modification (une seule fois par geste ou par fenêtre de réglage).
  void _checkpoint() {
    _undo.add(_snapshot());
    if (_undo.length > 40) _undo.removeAt(0);
    _redo.clear();
  }

  /// Applique une modification, la répercute sur les calques reliés et programme l'enregistrement.
  void _change(VoidCallback f, {bool checkpoint = false, StudioLayer? layer}) {
    if (checkpoint) _checkpoint();
    setState(() {
      f();
      final l = layer ?? sel;
      if (l != null) doc.propagate(l);
    });
    _scheduleSave();
  }

  void _scheduleSave() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1500), () async {
      _dirty = false;
      await _save();
    });
  }

  Future<void> _save() async {
    try {
      await StudioStore.save(doc);
    } catch (e) {
      debugPrint('Studio : enregistrement impossible : $e');
    }
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    setState(() => _restore(_undo.removeLast()));
    _scheduleSave();
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    setState(() => _restore(_redo.removeLast()));
    _scheduleSave();
  }

  // ---------------------------------------------------------------------------
  // Fenêtres de réglage.

  Future<void> _sheet(String title, Widget Function(StateSetter setSheet) body) async {
    _checkpoint();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      barrierColor: Colors.black12,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.6),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: Theme.of(c).textTheme.titleMedium),
                const SizedBox(height: 10),
                body(setSheet),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Modification en direct depuis une fenêtre de réglage.
  void _live(StateSetter setSheet, VoidCallback f) {
    _change(f);
    setSheet(() {});
  }

  Future<void> _pickColor(String title, String value, ValueChanged<String> apply, {bool allowNone = false}) =>
      _sheet(title, (setSheet) => ColorRefPicker(
            palette: doc.palette,
            value: value,
            allowNone: allowNone,
            onChanged: (v) => _live(setSheet, () => apply(v)),
          ));

  Future<void> _editText(StudioLayer l) async {
    if (l.props['auto'] != null) {
      toast(context, 'Ce texte est calculé automatiquement (nom du mois ou année). Changez sa police ou sa couleur.');
      return;
    }
    final r = await showDialog<String>(
      context: context,
      builder: (_) => TextDialog(
        title: switch (l.type) {
          LayerType.qr => 'Contenu du QR code (lien, numéro, texte)',
          LayerType.barcode => 'Code-barres : 12 ou 13 chiffres',
          _ => 'Texte',
        },
        value: l.text,
        lines: l.type == LayerType.barcode ? 1 : 2,
        helper: l.tag != null && doc.linked ? 'Modifié aussi sur les autres pages' : null,
      ),
    );
    if (r == null) return;
    _change(() => l.text = r, checkpoint: true, layer: l);
  }

  Future<Uint8List?> _pickImageBytes() async {
    final f = await pickOneFile(type: FileType.image);
    if (f == null) return null;
    try {
      return await prepareStudioImage(f.$2);
    } catch (e) {
      if (mounted) toast(context, 'Image illisible : $e', error: true);
      return null;
    }
  }

  Future<void> _replaceImage(StudioLayer l) async {
    final b = await _pickImageBytes();
    if (b == null) return;
    _change(() => l.image = doc.addImage(b), checkpoint: true, layer: l);
  }

  // ---------------------------------------------------------------------------
  // Ajout de calques.

  void _add(StudioLayer l) {
    _change(() {
      page.layers.add(l);
      _selected = l.id;
    }, checkpoint: true, layer: l);
  }

  double get _cx => doc.widthMm / 2;
  double get _cy => doc.heightMm / 2;

  Future<void> _addMenu() async {
    final w = doc.widthMm, h = doc.heightMm;
    final k = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          if (doc.kind == 'apparel') ...[
            ListTile(leading: const Icon(Icons.badge_outlined), title: const Text('Nom du joueur'), onTap: () => Navigator.pop(c, 'name')),
            ListTile(leading: const Icon(Icons.looks_one_outlined), title: const Text('Numéro'), onTap: () => Navigator.pop(c, 'number')),
          ],
          for (final e in const [
            ('text', Icons.title, 'Texte'),
            ('image', Icons.image_outlined, 'Image / photo'),
            ('rect', Icons.crop_square, 'Rectangle'),
            ('ellipse', Icons.circle_outlined, 'Cercle'),
            ('pattern', Icons.texture, 'Motif africain'),
            ('icon', Icons.emoji_symbols, 'Icône'),
            ('qr', Icons.qr_code_2, 'QR code (téléphone, WhatsApp, lien)'),
            ('barcode', Icons.view_week_outlined, 'Code-barres (EAN-13)'),
            ('month', Icons.calendar_view_month, 'Calendrier (un mois)'),
            ('year', Icons.calendar_month, 'Calendrier (année)'),
          ])
            ListTile(leading: Icon(e.$2), title: Text(e.$3), onTap: () => Navigator.pop(c, e.$1)),
        ]),
      ),
    );
    if (k == null) return;
    final year = _docYear();
    final k1 = w / 210; // échelle des tailles par défaut (un vêtement fait 90 cm de large)
    switch (k) {
      case 'name':
      case 'number':
        final number = k == 'number';
        _add(StudioLayer(
          type: LayerType.text,
          x: _cx - (number ? 150 : 220),
          y: number ? 260 : 160,
          w: number ? 300 : 440,
          h: number ? 260 : 80,
          text: number ? '10' : 'NOM',
          font: 'Graduate',
          fontSize: number ? 250 : 75,
          fill: 'w',
          stroke: 'i',
          strokeWidth: number ? 2.5 : 1.2,
          upper: true,
          align: 1,
          props: {'role': k},
        ));
      case 'text':
        final l = StudioLayer(type: LayerType.text, x: w * 0.15, y: _cy - 8 * k1, w: w * 0.7, h: 16 * k1, text: 'Votre texte', fontSize: 8 * k1, fill: 'i', align: 1);
        _add(l);
        await _editText(l);
      case 'image':
        final b = await _pickImageBytes();
        if (b == null) return;
        final key = doc.addImage(b);
        final s = math.min(w, h) * 0.5;
        _add(StudioLayer(type: LayerType.image, x: _cx - s / 2, y: _cy - s / 2, w: s, h: s, image: key));
      case 'rect':
        _add(StudioLayer(type: LayerType.rect, x: w * 0.2, y: _cy - 15, w: w * 0.6, h: 30, fill: 'p'));
      case 'ellipse':
        final d = math.min(w, h) * 0.3;
        _add(StudioLayer(type: LayerType.ellipse, x: _cx - d / 2, y: _cy - d / 2, w: d, h: d, fill: 's'));
      case 'pattern':
        _add(StudioLayer(type: LayerType.pattern, x: 0, y: 0, w: w, h: 20, props: {'kind': 'kente', 'size': 10.0}));
      case 'icon':
        _add(StudioLayer(type: LayerType.icon, x: _cx - 8 * k1, y: _cy - 8 * k1, w: 16 * k1, h: 16 * k1, fill: 'p', props: {'icon': 'telephone'}));
        await _iconSheet(sel!);
      case 'qr':
        final q = math.min(w, h) * 0.3;
        final l = StudioLayer(type: LayerType.qr, x: _cx - q / 2, y: _cy - q / 2, w: q, h: q, text: 'https://wa.me/226', fill: 'i', props: {'bg': 'w'});
        _add(l);
        await _editText(l);
      case 'barcode':
        final bw = math.min(w * 0.4, 60.0);
        final l = StudioLayer(type: LayerType.barcode, x: _cx - bw / 2, y: _cy - bw * 0.3, w: bw, h: bw * 0.6, text: '6190000000001', fill: 'i', props: {'bg': 'w'});
        _add(l);
        await _editText(l);
      case 'month':
        _add(StudioLayer(type: LayerType.calendar, x: w * 0.06, y: h * 0.4, w: w * 0.88, h: h * 0.5, props: {
          'year': year,
          'month': (_page).clamp(1, 12),
          'title': true,
          'style': 'grid',
        }));
      case 'year':
        _add(StudioLayer(type: LayerType.calendar, x: w * 0.05, y: h * 0.2, w: w * 0.9, h: h * 0.7, props: {
          'year': year,
          'mode': 'year',
          'cols': w > h ? 4 : 3,
          'title': true,
          'style': 'clean',
          'headFill': 'none',
          'headText': 'p',
        }));
    }
  }

  int _docYear() {
    for (final p in doc.pages) {
      for (final l in p.layers) {
        final y = (l.props['year'] as num?)?.toInt();
        if (y != null) return y;
      }
    }
    return DateTime.now().year + (DateTime.now().month >= 10 ? 1 : 0);
  }

  // ---------------------------------------------------------------------------
  // Actions sur le calque sélectionné.

  void _delete(StudioLayer l) => _change(() {
        page.layers.remove(l);
        _selected = null;
      }, checkpoint: true, layer: StudioLayer(type: l.type, x: 0, y: 0, w: 0, h: 0));

  void _duplicate(StudioLayer l) {
    final c = l.clone()
      ..x = l.x + 4
      ..y = l.y + 4
      ..tag = null;
    _add(c);
  }

  void _order(StudioLayer l, int dir) => _change(() {
        final i = page.layers.indexOf(l);
        page.layers.removeAt(i);
        final j = dir > 1 ? page.layers.length : (dir < -1 ? 0 : (i + dir).clamp(0, page.layers.length));
        page.layers.insert(j, l);
      }, checkpoint: true);

  Future<void> _fontSheet(StudioLayer l, {bool title = false}) => _sheet('Police', (setSheet) {
        final current = title ? (l.props['titleFont'] as String? ?? l.font) : l.font;
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in availableFonts.entries)
            ListTile(
              dense: true,
              selected: e.key == current,
              title: Text(e.value, style: TextStyle(fontFamily: fontFamily(e.key), fontSize: 20)),
              trailing: e.key == current ? const Icon(Icons.check) : null,
              onTap: () => _live(setSheet, () {
                if (title) {
                  l.props['titleFont'] = e.key;
                } else {
                  l.font = e.key;
                }
              }),
            ),
        ]);
      });

  Future<void> _textSizeSheet(StudioLayer l) => _sheet('Taille et espacement', (setSheet) => Column(children: [
        LabeledSlider(
          label: 'Taille',
          value: l.fontSize,
          min: 1.5,
          max: 60,
          format: (v) => '${v.toStringAsFixed(1)} mm',
          onChanged: (v) => _live(setSheet, () => l.fontSize = v),
        ),
        LabeledSlider(
          label: 'Espacement',
          value: l.letterSpacing,
          min: -0.5,
          max: 5,
          onChanged: (v) => _live(setSheet, () => l.letterSpacing = v),
        ),
        LabeledSlider(
          label: 'Interligne',
          value: l.lineHeight,
          min: 0.8,
          max: 2.2,
          onChanged: (v) => _live(setSheet, () => l.lineHeight = v),
        ),
      ]));

  Future<void> _outlineSheet(StudioLayer l) => _sheet('Contour', (setSheet) => Column(children: [
        LabeledSlider(
          label: 'Épaisseur',
          value: l.strokeWidth,
          min: 0,
          max: l.isText ? 2 : 6,
          format: (v) => '${v.toStringAsFixed(1)} mm',
          onChanged: (v) => _live(setSheet, () {
            l.strokeWidth = v;
            if (l.stroke == 'none' && v > 0) l.stroke = l.isText ? 'w' : 'i';
          }),
        ),
        const SizedBox(height: 8),
        ColorRefPicker(
          palette: doc.palette,
          value: l.stroke,
          allowNone: true,
          onChanged: (v) => _live(setSheet, () => l.stroke = v),
        ),
      ]));

  Future<void> _transformSheet(StudioLayer l) => _sheet('Position et taille', (setSheet) => Column(children: [
        LabeledSlider(label: 'Rotation', value: l.rotation, min: -180, max: 180, format: (v) => '${v.round()}°', onChanged: (v) => _live(setSheet, () => l.rotation = v.roundToDouble())),
        LabeledSlider(label: 'Opacité', value: l.opacity, min: 0.05, max: 1, format: (v) => '${(v * 100).round()} %', onChanged: (v) => _live(setSheet, () => l.opacity = v)),
        LabeledSlider(label: 'Largeur', value: l.w, min: 2, max: doc.widthMm * 1.5, format: (v) => '${v.round()} mm', onChanged: (v) => _live(setSheet, () => l.w = v)),
        LabeledSlider(label: 'Hauteur', value: l.h, min: 2, max: doc.heightMm * 1.5, format: (v) => '${v.round()} mm', onChanged: (v) => _live(setSheet, () => l.h = v)),
        if (l.type != LayerType.text && l.type != LayerType.icon && l.type != LayerType.calendar)
          LabeledSlider(label: 'Coins', value: l.radius, min: 0, max: math.min(l.w, l.h) / 2, format: (v) => '${v.round()} mm', onChanged: (v) => _live(setSheet, () => l.radius = v)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.align_horizontal_center),
            label: const Text('Centrer horizontalement'),
            onPressed: () => _live(setSheet, () => l.x = (doc.widthMm - l.w) / 2),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.align_vertical_center),
            label: const Text('Centrer verticalement'),
            onPressed: () => _live(setSheet, () => l.y = (doc.heightMm - l.h) / 2),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.fit_screen),
            label: const Text('Toute la page'),
            onPressed: () => _live(setSheet, () {
              l.x = 0;
              l.y = 0;
              l.w = doc.widthMm;
              l.h = doc.heightMm;
              l.rotation = 0;
            }),
          ),
        ]),
      ]));

  Future<void> _patternSheet(StudioLayer l) => _sheet('Motif', (setSheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in patternKinds.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: l.props['kind'] == e.key,
              onSelected: (_) => _live(setSheet, () => l.props['kind'] = e.key),
            ),
        ]),
        const SizedBox(height: 8),
        LabeledSlider(
          label: 'Taille',
          value: (l.props['size'] as num?)?.toDouble() ?? 12,
          min: 3,
          max: 60,
          format: (v) => '${v.round()} mm',
          onChanged: (v) => _live(setSheet, () => l.props['size'] = v),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final e in const [('c1', 'Couleur 1', 'p'), ('c2', 'Couleur 2', 's'), ('c3', 'Couleur 3', 'a'), ('bg', 'Fond', 'none')])
            ActionChip(
              avatar: CircleAvatar(
                backgroundColor: resolveColor(e.$1 == 'bg' ? l.fill : (l.props[e.$1] as String? ?? e.$3), doc.palette) ?? Colors.transparent,
              ),
              label: Text(e.$2),
              onPressed: () {
                Navigator.pop(context);
                _pickColor(e.$2, e.$1 == 'bg' ? l.fill : (l.props[e.$1] as String? ?? e.$3), (v) {
                  if (e.$1 == 'bg') {
                    l.fill = v;
                  } else {
                    l.props[e.$1] = v;
                  }
                }, allowNone: e.$1 == 'bg');
              },
            ),
        ]),
      ]));

  Future<void> _iconSheet(StudioLayer l) => _sheet('Icône', (setSheet) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in studioIcons.entries)
          IconButton.filledTonal(
            isSelected: l.props['icon'] == e.key,
            tooltip: e.key,
            icon: Icon(e.value),
            onPressed: () => _live(setSheet, () => l.props['icon'] = e.key),
          ),
      ]));

  Future<void> _calendarSheet(StudioLayer l) => _sheet('Calendrier', (setSheet) {
        final p = l.props;
        final year = p['mode'] == 'year';
        Widget colorChip(String key, String label, String def, {bool none = true}) => ActionChip(
              avatar: CircleAvatar(backgroundColor: resolveColor(p[key] as String? ?? def, doc.palette) ?? Colors.transparent),
              label: Text(label),
              onPressed: () {
                Navigator.pop(context);
                _pickColor(label, p[key] as String? ?? def, (v) => p[key] = v, allowNone: none);
              },
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Style des cases', style: Theme.of(context).textTheme.labelLarge),
          Wrap(spacing: 8, children: [
            for (final e in const [('grid', 'Grille'), ('clean', 'Épuré'), ('rounded', 'Arrondi'), ('circles', 'Ronds')])
              ChoiceChip(
                label: Text(e.$2),
                selected: (p['style'] ?? 'grid') == e.$1,
                onSelected: (_) => _live(setSheet, () => p['style'] = e.$1),
              ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(year ? 'Nom des mois' : 'Nom du mois dans la grille'),
            value: p['title'] as bool? ?? true,
            onChanged: (v) => _live(setSheet, () => p['title'] = v),
          ),
          if (!year)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Liste des jours fériés sous la grille'),
              value: p['legend'] as bool? ?? true,
              onChanged: (v) => _live(setSheet, () => p['legend'] = v),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('La semaine commence le lundi'),
            value: p['mondayFirst'] as bool? ?? true,
            onChanged: (v) => _live(setSheet, () => p['mondayFirst'] = v),
          ),
          if (year) ...[
            Text('Disposition des mois', style: Theme.of(context).textTheme.labelLarge),
            Wrap(spacing: 8, children: [
              for (final e in const [('grid', 'Petits mois'), ('columns', 'Colonnes (un jour par ligne)')])
                ChoiceChip(
                  label: Text(e.$2),
                  selected: (p['layout'] ?? 'grid') == e.$1,
                  onSelected: (_) => _live(setSheet, () => p['layout'] = e.$1),
                ),
            ]),
            LabeledSlider(
              label: 'Premier mois',
              value: ((p['from'] as num?) ?? 1).toDouble(),
              min: 1,
              max: 12,
              format: (v) => monthNamesFr[v.round() - 1],
              onChanged: (v) => _live(setSheet, () => p['from'] = v.round()),
            ),
            LabeledSlider(
              label: 'Nombre de mois',
              value: ((p['count'] as num?) ?? 12).toDouble(),
              min: 1,
              max: 12,
              format: (v) => '${v.round()}',
              onChanged: (v) => _live(setSheet, () => p['count'] = v.round()),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Numéro devant le mois (01, 02…)'),
              value: p['numbered'] as bool? ?? false,
              onChanged: (v) => _live(setSheet, () => p['numbered'] = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Année après le nom du mois'),
              value: p['titleYear'] as bool? ?? false,
              onChanged: (v) => _live(setSheet, () => p['titleYear'] = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Une couleur différente par mois'),
              value: p['rainbow'] as bool? ?? false,
              onChanged: (v) => _live(setSheet, () => p['rainbow'] = v),
            ),
          ],
          if (year && p['layout'] != 'columns')
            LabeledSlider(
              label: 'Colonnes',
              value: ((p['cols'] as num?) ?? 3).toDouble(),
              min: 1,
              max: 6,
              format: (v) => '${v.round()}',
              onChanged: (v) => _live(setSheet, () => p['cols'] = v.round()),
            ),
          if (!year)
            LabeledSlider(
              label: 'Mois',
              value: ((p['month'] as num?) ?? 1).toDouble(),
              min: 1,
              max: 12,
              format: (v) => monthNamesFr[v.round() - 1],
              onChanged: (v) => _live(setSheet, () => p['month'] = v.round()),
            ),
          const SizedBox(height: 8),
          Text('Couleurs', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 6, children: [
            colorChip('headFill', 'Bandeau des jours', year ? 'none' : 'p'),
            colorChip('headText', 'Texte du bandeau', year ? 'p' : 'w', none: false),
            colorChip('titleColor', 'Titre', 'p', none: false),
            colorChip('ink', 'Chiffres', 'i', none: false),
            colorChip('sunday', 'Dimanches et fériés', 'a', none: false),
            colorChip('cellFill', 'Fond des cases', 'none'),
            colorChip('lines', 'Lignes', '#33000000'),
            colorChip('holidayFill', 'Pastille des fériés', 'none'),
            if (year) ...[
              colorChip('titleFill', 'Bande du nom du mois', p['layout'] == 'columns' ? 'p' : 'none'),
              colorChip('titleFill2', 'Bande un mois sur deux', 'none'),
            ],
            if (year && p['layout'] == 'columns') ...[
              colorChip('weekendFill', 'Fond des dimanches', 'none'),
              colorChip('satFill', 'Fond des samedis', 'none'),
            ],
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.font_download_outlined),
              label: const Text('Police des chiffres'),
              onPressed: () {
                Navigator.pop(context);
                _fontSheet(l);
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.title),
              label: const Text('Police du titre'),
              onPressed: () {
                Navigator.pop(context);
                _fontSheet(l, title: true);
              },
            ),
          ]),
        ]);
      });

  Future<void> _garmentKindSheet(StudioLayer l) => _sheet('Type de vêtement', (setSheet) => Column(children: [
        for (final e in garmentKinds.entries)
          ListTile(
            dense: true,
            leading: Icon(e.key.startsWith('maillot') || e.key == 'basket' ? Icons.sports_soccer : Icons.checkroom),
            title: Text(e.value),
            selected: l.props['kind'] == e.key,
            trailing: l.props['kind'] == e.key ? const Icon(Icons.check) : null,
            onTap: () => _live(setSheet, () => l.props['kind'] = e.key),
          ),
      ]));

  Future<void> _garmentColorsSheet(StudioLayer l) => _sheet('Couleurs du vêtement', (setSheet) {
        Widget chip(String key, String label, String def) => ActionChip(
              avatar: CircleAvatar(backgroundColor: resolveColor(l.props[key] as String? ?? def, doc.palette) ?? Colors.white),
              label: Text(label),
              onPressed: () {
                Navigator.pop(context);
                _pickColor(label, l.props[key] as String? ?? def, (v) => l.props[key] = v);
              },
            );
        final body = l.props['body'] as String? ?? 'w';
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Touchez une partie pour changer sa couleur. Les couleurs « du document » suivent la palette.'),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            chip('body', 'Corps', 'w'),
            if (shapeOfLayer(l).hasSleeves) chip('sleeves', 'Manches', body),
            chip('collar', 'Col', 's'),
            chip('trim', 'Bords de manches', l.props['collar'] as String? ?? 's'),
          ]),
        ]);
      });

  Future<void> _garmentDesignSheet(StudioLayer l) => _sheet('Design du vêtement', (setSheet) {
        Widget chip(String key, String label, String def) => ActionChip(
              avatar: CircleAvatar(backgroundColor: resolveColor(l.props[key] as String? ?? def, doc.palette) ?? Colors.white),
              label: Text(label),
              onPressed: () {
                Navigator.pop(context);
                _pickColor(label, l.props[key] as String? ?? def, (v) => l.props[key] = v);
              },
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in garmentDesigns.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: (l.props['design'] ?? 'uni') == e.key,
                onSelected: (_) => _live(setSheet, () => l.props['design'] = e.key),
              ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            chip('d1', 'Couleur du design', 'p'),
            chip('d2', 'Deuxième couleur', 'a'),
          ]),
          if (shapeOfLayer(l).hasSleeves)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Design aussi sur les manches'),
              value: l.props['designSleeves'] as bool? ?? false,
              onChanged: (v) => _live(setSheet, () => l.props['designSleeves'] = v),
            ),
        ]);
      });

  StudioLayer? get _garment {
    for (final l in page.layers) {
      if (l.type == LayerType.garment) return l;
    }
    return null;
  }

  Future<void> _playersDialog() async {
    final r = await _ask('Joueurs (noms et numéros)', doc.meta['players'] as String? ?? '',
        lines: 8,
        helper: 'Un joueur par ligne : NOM ; NUMÉRO ; TAILLE\n'
            'Exemple : KABORÉ ; 10 ; L\n'
            'À l\'impression, chaque joueur a son dos (nom et numéro) dans sa taille.');
    if (r == null) return;
    _change(() => doc.meta['players'] = r, checkpoint: true);
    final n = parsePlayers(r).length;
    if (mounted) toast(context, n == 0 ? 'Aucun joueur : un seul exemplaire sera imprimé.' : '$n joueur(s) enregistré(s).');
  }

  Future<void> _exportApparel() async {
    final o = ApparelExportOptions(
      size: doc.meta['size'] as String? ?? 'M',
      watermark: LicenseScope.watermarkOf(context, studioModule),
    );
    final players = parsePlayers(doc.meta['players'] as String? ?? '');
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Imprimer le vêtement'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final e in const [
                (ApparelOutput.mockup, 'Maquette (aperçu pour le client)', 'Devant et dos sur une page A4.'),
                (ApparelOutput.zones, 'Logos et textes (transfert)', 'Seulement ce qui est posé sur le vêtement, en taille réelle.'),
                (ApparelOutput.pieces, 'Pièces complètes (sublimation)', 'Devant, dos et manches entiers à découper, design compris.'),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(o.output == e.$1 ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                  title: Text(e.$2),
                  subtitle: Text(e.$3),
                  onTap: () => set(() => o.output = e.$1),
                ),
              if (o.output != ApparelOutput.mockup) ...[
                const Divider(),
                const Text('Papier'),
                Wrap(spacing: 6, children: [
                  for (final e in const [(ApparelPaper.a4, 'A4'), (ApparelPaper.a3, 'A3'), (ApparelPaper.roll, 'Rouleau (taille réelle)')])
                    ChoiceChip(label: Text(e.$2), selected: o.paper == e.$1, onSelected: (_) => set(() => o.paper = e.$1)),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Impression en miroir'),
                  subtitle: const Text('Obligatoire pour le papier de sublimation ou de transfert.'),
                  value: o.mirror,
                  onChanged: (v) => set(() => o.mirror = v),
                ),
                if (players.isNotEmpty)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Un exemplaire par joueur (${players.length})'),
                    value: o.perPlayer,
                    onChanged: (v) => set(() => o.perPlayer = v),
                  ),
                if (o.output == ApparelOutput.pieces && !(o.perPlayer && players.isNotEmpty)) ...[
                  const Text('Taille'),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final s in garmentSizes.keys)
                      ChoiceChip(label: Text(s), selected: o.size == s, onSelected: (_) => set(() => o.size = s)),
                  ]),
                ],
                if (o.output == ApparelOutput.pieces)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Les pièces sont des gabarits standard : vérifiez-les sur un vêtement de la taille voulue avant une grande série.',
                        style: TextStyle(fontSize: 12)),
                  ),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Créer le PDF')),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    doc.meta['size'] = o.size;
    final step = ValueNotifier<String>('Préparation…');
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        content: ValueListenableBuilder<String>(
          valueListenable: step,
          builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(v),
          ]),
        ),
      ),
    );
    Uint8List? bytes;
    String? error;
    try {
      bytes = await buildApparelPdf(doc, o, onProgress: (s) => step.value = s);
    } catch (e) {
      error = e is ArgumentError ? e.message.toString() : e.toString();
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (error != null || bytes == null) {
      toast(context, 'Échec : $error', error: true);
      return;
    }
    await _showPdf(bytes, '${doc.name}_${o.output.name}');
  }

  Future<void> _showPdf(Uint8List bytes, String base) {
    final name = '${base.replaceAll(RegExp(r'[^\w\- ]+'), '').trim().replaceAll(' ', '_')}.pdf';
    return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(doc.name)),
        body: PdfPreview(
          build: (_) async => bytes,
          pdfFileName: name,
          canChangeOrientation: false,
          canChangePageFormat: false,
          canDebug: false,
          allowSharing: true,
          allowPrinting: true,
        ),
      ),
    ));
  }

  Future<void> _layersSheet() => _sheet('Calques de la page', (setSheet) => Column(children: [
        for (final l in page.layers.reversed)
          ListTile(
            dense: true,
            selected: l.id == _selected,
            leading: Icon(_typeIcon(l.type)),
            title: Text(
              l.isText ? (autoText(l).isEmpty ? 'Texte vide' : autoText(l)) : layerTypeNames[l.type] ?? l.type,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: l.tag != null && doc.linked ? const Text('Relié aux autres pages') : null,
            trailing: l.locked ? const Icon(Icons.lock, size: 18) : null,
            onTap: () {
              Navigator.pop(context);
              setState(() => _selected = l.id);
            },
          ),
      ]));

  IconData _typeIcon(String t) => switch (t) {
        LayerType.text => Icons.title,
        LayerType.image => Icons.image_outlined,
        LayerType.rect => Icons.crop_square,
        LayerType.ellipse => Icons.circle_outlined,
        LayerType.pattern => Icons.texture,
        LayerType.calendar => Icons.calendar_month,
        LayerType.icon => Icons.emoji_symbols,
        _ => Icons.layers,
      };

  // ---------------------------------------------------------------------------
  // Document : palette, pages, jours fériés, année, export.

  Future<void> _paletteSheet() => _sheet('Couleurs du document', (setSheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Choisissez une palette : tout le document change de couleur.'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in studioPalettes)
            InkWell(
              onTap: () => _live(setSheet, () => doc.palette = p.copy()),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final c in [p.primary, p.secondary, p.accent]) Container(width: 18, height: 28, color: c),
                ]),
                Text(p.name, style: const TextStyle(fontSize: 11)),
              ]),
            ),
        ]),
        const Divider(height: 24),
        const Text('Ou réglez chaque couleur :'),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final s in colorSlots)
            ActionChip(
              avatar: CircleAvatar(backgroundColor: resolveColor(s, doc.palette)),
              label: Text(colorSlotNames[s]!),
              onPressed: () {
                Navigator.pop(context);
                _pickColor(colorSlotNames[s]!, colorToHex(resolveColor(s, doc.palette)!), (v) {
                  final c = hexToColor(v);
                  if (c == null) return;
                  switch (s) {
                    case 'p':
                      doc.palette.primary = c;
                    case 's':
                      doc.palette.secondary = c;
                    case 'a':
                      doc.palette.accent = c;
                    case 'i':
                      doc.palette.ink = c;
                    case 'w':
                      doc.palette.paper = c;
                  }
                });
              },
            ),
        ]),
      ]));

  Future<void> _pageBackground() async {
    final k = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.palette_outlined), title: const Text('Couleur de fond'), onTap: () => Navigator.pop(c, 'color')),
          ListTile(leading: const Icon(Icons.wallpaper), title: const Text('Image de fond'), onTap: () => Navigator.pop(c, 'image')),
          if (page.backgroundImage != null)
            ListTile(leading: const Icon(Icons.hide_image_outlined), title: const Text('Retirer l\'image de fond'), onTap: () => Navigator.pop(c, 'noimage')),
        ]),
      ),
    );
    switch (k) {
      case 'color':
        await _pickColor('Couleur de fond', page.background, (v) => page.background = v);
      case 'image':
        final b = await _pickImageBytes();
        if (b != null) _change(() => page.backgroundImage = doc.addImage(b), checkpoint: true);
      case 'noimage':
        _change(() => page.backgroundImage = null, checkpoint: true);
    }
  }

  Future<void> _pageMenu(int i) async {
    final k = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.copy), title: const Text('Dupliquer la page'), onTap: () => Navigator.pop(c, 'dup')),
          ListTile(leading: const Icon(Icons.note_add_outlined), title: const Text('Ajouter une page vide après'), onTap: () => Navigator.pop(c, 'new')),
          if (i > 0) ListTile(leading: const Icon(Icons.arrow_back), title: const Text('Déplacer avant'), onTap: () => Navigator.pop(c, 'left')),
          if (i < doc.pages.length - 1)
            ListTile(leading: const Icon(Icons.arrow_forward), title: const Text('Déplacer après'), onTap: () => Navigator.pop(c, 'right')),
          ListTile(leading: const Icon(Icons.drive_file_rename_outline), title: const Text('Renommer la page'), onTap: () => Navigator.pop(c, 'rename')),
          if (doc.pages.length > 1)
            ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Supprimer la page'), onTap: () => Navigator.pop(c, 'del')),
        ]),
      ),
    );
    switch (k) {
      case 'dup':
        _change(() {
          doc.pages.insert(i + 1, doc.pages[i].clone()..name = '${doc.pages[i].name} (copie)');
          _page = i + 1;
          _selected = null;
        }, checkpoint: true);
      case 'new':
        _change(() {
          doc.pages.insert(i + 1, StudioPage(name: 'Page ${i + 2}'));
          _page = i + 1;
          _selected = null;
        }, checkpoint: true);
      case 'left':
      case 'right':
        final j = k == 'left' ? i - 1 : i + 1;
        _change(() {
          final p = doc.pages.removeAt(i);
          doc.pages.insert(j, p);
          _page = j;
        }, checkpoint: true);
      case 'rename':
        final name = await _ask('Nom de la page', doc.pages[i].name);
        if (name != null) _change(() => doc.pages[i].name = name, checkpoint: true);
      case 'del':
        if (!mounted) return;
        if (!await confirm(context, 'Supprimer la page ?', 'La page « ${doc.pages[i].name} » sera supprimée.', ok: 'Supprimer')) return;
        _change(() {
          doc.pages.removeAt(i);
          _page = _page.clamp(0, doc.pages.length - 1);
          _selected = null;
        }, checkpoint: true);
    }
  }

  Future<String?> _ask(String title, String value, {int lines = 1, String? helper}) => showDialog<String>(
        context: context,
        builder: (_) => TextDialog(title: title, value: value, lines: lines, helper: helper),
      );

  Future<void> _docMenu(String k) async {
    switch (k) {
      case 'rename':
        final n = await _ask('Nom du document', doc.name);
        if (n != null && n.trim().isNotEmpty) _change(() => doc.name = n.trim(), checkpoint: true);
      case 'holidays':
        final h = await _ask('Jours fériés et événements', doc.holidays,
            lines: 8,
            helper: 'Un par ligne : « JJ/MM Libellé ». Exemple : 16/06 Tabaski. '
                'Les fêtes musulmanes changent chaque année : ajoutez-les quand les dates sont annoncées.');
        if (h != null) _change(() => doc.holidays = h, checkpoint: true);
      case 'year':
        final y = await _ask('Année du calendrier', '${_docYear()}');
        final v = int.tryParse(y?.trim() ?? '');
        if (v == null || v < 1900 || v > 2200) return;
        if (!mounted) return;
        final reset = await confirm(context, 'Passer en $v ?',
            'Les grilles, les titres et les jours fériés seront mis à jour pour $v. '
            'Vos jours fériés ajoutés à la main seront remplacés par ceux de $v.',
            ok: 'Changer');
        if (reset) _change(() => setDocumentYear(doc, v), checkpoint: true);
      case 'linked':
        _change(() => doc.linked = !doc.linked, checkpoint: true);
        if (mounted) {
          toast(context, doc.linked
              ? 'Pages reliées : un texte ou une couleur modifié sur une page change sur toutes.'
              : 'Pages indépendantes : chaque page se modifie séparément.');
        }
      case 'layers':
        await _layersSheet();
    }
  }

  Future<void> _export() async {
    if (doc.kind == 'apparel') return _exportApparel();
    final perSheet = copiesPerA4(doc.widthMm, doc.heightMm);
    final small = perSheet >= 3;
    final chevalet = !small && doc.widthMm <= 210 && doc.heightMm * 2 <= 297;
    var all = true;
    var two = chevalet;
    var sheet = small;
    final numberable = perSheet >= 1 && hasNumbering(doc);
    if (numberable) sheet = true;
    var numbered = numberable;
    final canMock = hasProductMockup(doc.format);
    var mockup = canMock;
    final startCtl = TextEditingController(text: '1');
    final countCtl = TextEditingController(text: '${perSheet * 10}');
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Créer le PDF'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${formatById(doc.format).name} · ${doc.pages.length} page(s)'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: !all,
              onChanged: (v) => set(() => all = !v),
              title: Text('Seulement « ${page.name.isEmpty ? 'page ${_page + 1}' : page.name} »'),
            ),
            if (canMock)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: mockup,
                onChanged: (v) => set(() => mockup = v ?? false),
                title: Text('Maquette pour le client (${mockupProducts[doc.format]} en aperçu)'),
                subtitle: const Text('Décochez pour le fichier à imprimer (sublimation, transfert).'),
              ),
            if (chevalet)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: two,
                onChanged: (v) => set(() => two = v ?? false),
                title: const Text('2 pages par feuille A4 (à découper)'),
              ),
            if (small || numberable)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: sheet,
                onChanged: (v) => set(() => sheet = v ?? false),
                title: Text('Remplir des feuilles A4 ($perSheet exemplaire${perSheet > 1 ? 's' : ''} par feuille, traits de coupe)'),
                subtitle: doc.pages.length > 1 ? const Text('Une feuille par face : imprimez le verso au dos du recto.') : null,
              ),
            if (numberable && sheet) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: numbered,
                onChanged: (v) => set(() => numbered = v ?? false),
                title: const Text('Numéroter les exemplaires (N° 0001, 0002…)'),
              ),
              if (numbered)
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: startCtl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Premier numéro', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: countCtl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Nombre', isDense: true),
                    ),
                  ),
                ]),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Créer')),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    final watermark = LicenseScope.watermarkOf(context, studioModule);
    if (mockup) return _exportMockup(watermark);
    final progress = ValueNotifier<(int, int)>((0, all ? doc.pages.length : 1));
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        content: ValueListenableBuilder<(int, int)>(
          valueListenable: progress,
          builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
            const SizedBox(height: 12),
            Text('Préparation… ${v.$1} sur ${v.$2}'),
          ]),
        ),
      ),
    );
    Uint8List? bytes;
    String? error;
    try {
      bytes = await buildStudioPdf(
        doc,
        watermark: watermark,
        imposition: sheet ? StudioImposition.sheetA4 : (two ? StudioImposition.twoPerA4 : StudioImposition.pages),
        onlyPages: all ? null : [_page],
        onProgress: (a, b) => progress.value = (a, b),
        numbering: sheet && numbered
            ? StudioNumbering(int.tryParse(startCtl.text.trim()) ?? 1, int.tryParse(countCtl.text.trim()) ?? perSheet)
            : null,
      );
    } catch (e) {
      error = e.toString();
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (error != null || bytes == null) {
      toast(context, 'Échec de la création du PDF : $error', error: true);
      return;
    }
    await _showPdf(bytes, doc.name);
  }

  Future<void> _exportMockup(bool watermark) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (d) => const AlertDialog(
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          LinearProgressIndicator(),
          SizedBox(height: 12),
          Text('Préparation de la maquette…'),
        ]),
      ),
    );
    Uint8List? bytes;
    String? error;
    try {
      final design = await renderStudioPage(ScreenshotController(), doc, page, watermark: watermark, maxPixels: 2400);
      final png = await renderProductMockup(doc.format, design, background: resolveColor(page.background, doc.palette));
      bytes = await buildMockupPdf(doc.name, png, trial: watermark);
    } catch (e) {
      error = e.toString();
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (error != null || bytes == null) {
      toast(context, 'Échec de la maquette : $error', error: true);
      return;
    }
    await _showPdf(bytes, '${doc.name} – maquette');
  }

  // ---------------------------------------------------------------------------
  // Interface.

  @override
  Widget build(BuildContext context) {
    final l = sel;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _dirty) {
          _saveTimer?.cancel();
          _dirty = false;
          _save();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFE6E8EB),
        appBar: AppBar(
          title: Text(doc.name, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(tooltip: 'Annuler', onPressed: _undo.isEmpty ? null : _doUndo, icon: const Icon(Icons.undo)),
            IconButton(tooltip: 'Refaire', onPressed: _redo.isEmpty ? null : _doRedo, icon: const Icon(Icons.redo)),
            IconButton(tooltip: 'Créer le PDF', onPressed: _export, icon: const Icon(Icons.picture_as_pdf)),
            PopupMenuButton<String>(
              onSelected: _docMenu,
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('Renommer')),
                const PopupMenuItem(value: 'layers', child: Text('Liste des calques')),
                if (doc.kind == 'calendar') const PopupMenuItem(value: 'year', child: Text('Changer l\'année')),
                if (doc.kind == 'calendar') const PopupMenuItem(value: 'holidays', child: Text('Jours fériés et événements')),
                CheckedPopupMenuItem(value: 'linked', checked: doc.linked, child: const Text('Relier les pages')),
              ],
            ),
          ],
        ),
        body: Column(children: [
          _pageStrip(),
          Expanded(child: _canvas()),
          const Divider(height: 1),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: SafeArea(top: false, child: SizedBox(height: 66, child: l == null ? _docTools() : _layerTools(l))),
          ),
        ]),
      ),
    );
  }

  Widget _pageStrip() => SizedBox(
        height: 46,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          itemCount: doc.pages.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) => GestureDetector(
            onLongPress: () => _pageMenu(i),
            child: ChoiceChip(
              label: Text(doc.pages[i].name.isEmpty ? 'Page ${i + 1}' : doc.pages[i].name),
              selected: i == _page,
              onSelected: (_) {
                if (_page == i) {
                  _pageMenu(i);
                  return;
                }
                setState(() {
                  _page = i;
                  _selected = null;
                });
              },
            ),
          ),
        ),
      );

  Widget _canvas() => LayoutBuilder(builder: (context, c) {
        const margin = 24.0;
        final fit = math.min((c.maxWidth - 2 * margin) / doc.widthMm, (c.maxHeight - 2 * margin) / doc.heightMm);
        final u = math.max(0.3, fit * _zoom);
        final pageW = doc.widthMm * u, pageH = doc.heightMm * u;
        final areaW = math.max(c.maxWidth, pageW + 2 * margin);
        final areaH = math.max(c.maxHeight, pageH + 2 * margin);
        final ox = (areaW - pageW) / 2, oy = (areaH - pageH) / 2;
        final s = sel;
        Widget view = SizedBox(
          width: areaW,
          height: areaH,
          child: Stack(children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _selected = null),
              ),
            ),
            Positioned(
              left: ox,
              top: oy,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2))],
                ),
                child: StudioPageView(
                  doc: doc,
                  page: page,
                  u: u,
                  editing: true,
                  wrap: (l, child) => _wrapLayer(l, child, u),
                ),
              ),
            ),
            if (_snapX) Positioned(left: ox + pageW / 2 - 0.5, top: oy, height: pageH, child: Container(width: 1, color: Colors.pinkAccent)),
            if (_snapY) Positioned(top: oy + pageH / 2 - 0.5, left: ox, width: pageW, child: Container(height: 1, color: Colors.pinkAccent)),
            if (s != null) _selectionBox(s, u, ox, oy),
          ]),
        );
        if (_zoom > 1) {
          view = SingleChildScrollView(
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: view),
          );
        }
        return Stack(children: [
          Positioned.fill(child: view),
          Positioned(
            right: 8,
            bottom: 8,
            child: Column(children: [
              FloatingActionButton.small(
                heroTag: 'zin',
                onPressed: () => setState(() => _zoom = math.min(4, _zoom * 1.4)),
                child: const Icon(Icons.zoom_in),
              ),
              const SizedBox(height: 6),
              FloatingActionButton.small(
                heroTag: 'zout',
                onPressed: () => setState(() => _zoom = math.max(1, _zoom / 1.4)),
                child: const Icon(Icons.zoom_out),
              ),
            ]),
          ),
        ]);
      });

  bool _moving = false;

  Widget _wrapLayer(StudioLayer l, Widget child, double u) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_selected == l.id) {
            if (l.isText || l.type == LayerType.qr || l.type == LayerType.barcode) _editText(l);
            if (l.type == LayerType.image && l.image == null) _replaceImage(l);
            return;
          }
          setState(() => _selected = l.id);
          if (l.type == LayerType.image && l.image == null) _replaceImage(l);
        },
        onDoubleTap: () {
          setState(() => _selected = l.id);
          if (l.isText || l.type == LayerType.qr || l.type == LayerType.barcode) _editText(l);
          if (l.type == LayerType.image) _replaceImage(l);
          if (l.type == LayerType.calendar) _calendarSheet(l);
        },
        // Calque verrouillé (le vêtement) : pas de glisser, pour laisser défiler la page zoomée.
        onPanStart: l.locked ? null : (_) {
          _checkpoint();
          _moving = true;
          setState(() => _selected = l.id);
        },
        onPanUpdate: l.locked ? null : (d) {
          if (!_moving) return;
          setState(() {
            l.x += d.delta.dx / u;
            l.y += d.delta.dy / u;
            // Aimantation au centre de la page.
            final cx = l.x + l.w / 2, cy = l.y + l.h / 2;
            _snapX = (cx - _cx).abs() < 1.5;
            _snapY = (cy - _cy).abs() < 1.5;
          });
        },
        onPanEnd: l.locked ? null : (_) {
          if (!_moving) return;
          _moving = false;
          _change(() {
            if (_snapX) l.x = _cx - l.w / 2;
            if (_snapY) l.y = _cy - l.h / 2;
            _snapX = _snapY = false;
          }, layer: l);
        },
        child: child,
      );

  /// Cadre de sélection avec poignées (agrandir, tourner).
  Widget _selectionBox(StudioLayer l, double u, double ox, double oy) {
    const handle = 26.0;
    final keepRatio = l.type == LayerType.image || l.type == LayerType.icon || l.type == LayerType.ellipse && (l.w - l.h).abs() < 0.5;
    Widget dot(IconData icon) => Container(
          width: handle,
          height: handle,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.blueAccent, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3)],
          ),
          child: Icon(icon, size: 15, color: Colors.blueAccent),
        );
    return Positioned(
      left: ox + l.x * u,
      top: oy + l.y * u,
      width: math.max(1, l.w * u),
      height: math.max(1, l.h * u),
      child: Transform.rotate(
        angle: l.rotation * math.pi / 180,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: l.locked ? Colors.orange : Colors.blueAccent, width: 1.5),
                ),
              ),
            ),
          ),
          if (!l.locked) ...[
            // Agrandir / réduire.
            Positioned(
              right: -handle / 2,
              bottom: -handle / 2,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => _checkpoint(),
                onPanUpdate: (d) => setState(() {
                  final dw = d.delta.dx / u, dh = d.delta.dy / u;
                  if (keepRatio) {
                    final k = math.max(0.05, (l.w + (dw + dh) / 2) / l.w);
                    l.w = math.max(2, l.w * k);
                    l.h = math.max(2, l.h * k);
                  } else {
                    l.w = math.max(2, l.w + dw);
                    l.h = math.max(2, l.h + dh);
                  }
                  if (l.isText && l.props['autoSize'] == true) l.fontSize = l.h * 0.7;
                }),
                onPanEnd: (_) => _change(() {}, layer: l),
                child: dot(Icons.open_in_full),
              ),
            ),
            // Tourner (glisser à gauche ou à droite).
            Positioned(
              left: l.w * u / 2 - handle / 2,
              top: -handle - 10,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => _checkpoint(),
                onPanUpdate: (d) => setState(() {
                  var r = l.rotation + d.delta.dx * 0.6;
                  if (r > 180) r -= 360;
                  if (r < -180) r += 360;
                  l.rotation = r;
                }),
                onPanEnd: (_) => _change(() {
                  // Aimantation aux angles droits.
                  for (final a in [-180.0, -90.0, 0.0, 90.0, 180.0]) {
                    if ((l.rotation - a).abs() < 4) l.rotation = a;
                  }
                }, layer: l),
                child: dot(Icons.rotate_right),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _toolbar(List<Widget> children) => ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        children: children,
      );

  Widget _docTools() => _toolbar([
        ToolButton(icon: Icons.add_circle_outline, label: 'Ajouter', onTap: _addMenu),
        if (_garment != null)
          ToolButton(icon: Icons.checkroom, label: 'Vêtement', onTap: () => setState(() => _selected = _garment!.id)),
        if (doc.kind == 'apparel') ToolButton(icon: Icons.groups_outlined, label: 'Joueurs', onTap: _playersDialog),
        ToolButton(icon: Icons.palette_outlined, label: 'Couleurs', onTap: _paletteSheet),
        ToolButton(icon: Icons.format_color_fill, label: 'Fond', onTap: _pageBackground),
        ToolButton(icon: Icons.layers_outlined, label: 'Calques', onTap: _layersSheet),
        ToolButton(icon: Icons.auto_stories_outlined, label: 'Page', onTap: () => _pageMenu(_page)),
        if (doc.kind == 'calendar') ToolButton(icon: Icons.event_outlined, label: 'Fériés', onTap: () => _docMenu('holidays')),
        if (doc.kind == 'calendar') ToolButton(icon: Icons.today_outlined, label: 'Année', onTap: () => _docMenu('year')),
        ToolButton(icon: Icons.picture_as_pdf_outlined, label: 'PDF', onTap: _export),
      ]);

  Widget _layerTools(StudioLayer l) {
    final common = [
      ToolButton(icon: Icons.tune, label: 'Position', onTap: () => _transformSheet(l)),
      ToolButton(icon: Icons.flip_to_front, label: 'Devant', onTap: () => _order(l, 2)),
      ToolButton(icon: Icons.flip_to_back, label: 'Derrière', onTap: () => _order(l, -2)),
      ToolButton(icon: Icons.copy_all_outlined, label: 'Dupliquer', onTap: () => _duplicate(l)),
      ToolButton(
        icon: l.locked ? Icons.lock : Icons.lock_open,
        label: l.locked ? 'Verrouillé' : 'Verrouiller',
        active: l.locked,
        onTap: () => _change(() => l.locked = !l.locked, checkpoint: true),
      ),
      ToolButton(icon: Icons.delete_outline, label: 'Supprimer', onTap: () => _delete(l)),
      ToolButton(icon: Icons.close, label: 'Terminé', onTap: () => setState(() => _selected = null)),
    ];
    final specific = switch (l.type) {
      LayerType.text => [
          ToolButton(icon: Icons.edit, label: 'Modifier', onTap: () => _editText(l)),
          ToolButton(icon: Icons.font_download_outlined, label: 'Police', onTap: () => _fontSheet(l)),
          ToolButton(icon: Icons.format_size, label: 'Taille', onTap: () => _textSizeSheet(l)),
          ToolButton(icon: Icons.format_color_text, label: 'Couleur', onTap: () => _pickColor('Couleur du texte', l.fill, (v) => l.fill = v)),
          ToolButton(icon: Icons.format_bold, label: 'Gras', active: l.bold, onTap: () => _change(() => l.bold = !l.bold, checkpoint: true)),
          ToolButton(icon: Icons.format_italic, label: 'Italique', active: l.italic, onTap: () => _change(() => l.italic = !l.italic, checkpoint: true)),
          ToolButton(
            icon: [Icons.format_align_left, Icons.format_align_center, Icons.format_align_right][l.align.clamp(0, 2)],
            label: 'Aligner',
            onTap: () => _change(() => l.align = (l.align + 1) % 3, checkpoint: true),
          ),
          ToolButton(icon: Icons.text_fields, label: 'MAJUSCULES', active: l.upper, onTap: () => _change(() => l.upper = !l.upper, checkpoint: true)),
          ToolButton(icon: Icons.border_color_outlined, label: 'Contour', onTap: () => _outlineSheet(l)),
          ToolButton(icon: Icons.blur_on, label: 'Ombre', active: l.shadow, onTap: () => _change(() => l.shadow = !l.shadow, checkpoint: true)),
          ToolButton(
            icon: Icons.rectangle_outlined,
            label: 'Fond',
            onTap: () => _pickColor('Fond du texte', l.props['bg'] as String? ?? 'none', (v) {
              l.props['bg'] = v;
              l.props['pad'] = v == 'none' ? 0.0 : 2.0;
            }, allowNone: true),
          ),
        ],
      LayerType.image => [
          ToolButton(icon: Icons.photo_library_outlined, label: 'Remplacer', onTap: () => _replaceImage(l)),
          ToolButton(
            icon: l.props['shape'] == 'circle' ? Icons.crop_square : Icons.circle_outlined,
            label: l.props['shape'] == 'circle' ? 'Carré' : 'Rond',
            onTap: () => _change(() => l.props['shape'] = l.props['shape'] == 'circle' ? 'rect' : 'circle', checkpoint: true),
          ),
          ToolButton(
            icon: l.fit == 'contain' ? Icons.crop : Icons.fit_screen,
            label: l.fit == 'contain' ? 'Remplir' : 'Entière',
            onTap: () => _change(() => l.fit = l.fit == 'contain' ? 'cover' : 'contain', checkpoint: true),
          ),
          ToolButton(icon: Icons.border_style, label: 'Bordure', onTap: () => _outlineSheet(l)),
        ],
      LayerType.rect || LayerType.ellipse => [
          ToolButton(icon: Icons.format_color_fill, label: 'Couleur', onTap: () => _pickColor('Couleur', l.fill, (v) => l.fill = v, allowNone: true)),
          ToolButton(
            icon: Icons.gradient,
            label: 'Dégradé',
            onTap: () => _pickColor('Deuxième couleur du dégradé', l.props['gradient'] as String? ?? 'none', (v) {
              if (v == 'none') {
                l.props.remove('gradient');
              } else {
                l.props['gradient'] = v;
              }
            }, allowNone: true),
          ),
          if (l.props['gradient'] != null)
            ToolButton(
              icon: Icons.rotate_90_degrees_ccw,
              label: 'Sens',
              onTap: () => _change(() => l.props['gAngle'] = (((l.props['gAngle'] as num?) ?? 90) + 45) % 360, checkpoint: true),
            ),
          ToolButton(icon: Icons.border_style, label: 'Bordure', onTap: () => _outlineSheet(l)),
        ],
      LayerType.pattern => [
          ToolButton(icon: Icons.texture, label: 'Motif', onTap: () => _patternSheet(l)),
        ],
      LayerType.qr || LayerType.barcode => [
          ToolButton(icon: Icons.edit, label: 'Modifier', onTap: () => _editText(l)),
          ToolButton(icon: Icons.format_color_fill, label: 'Couleur', onTap: () => _pickColor('Couleur', l.fill, (v) => l.fill = v)),
          ToolButton(
            icon: Icons.rectangle_outlined,
            label: 'Fond',
            onTap: () => _pickColor('Fond', l.props['bg'] as String? ?? 'w', (v) => l.props['bg'] = v, allowNone: true),
          ),
        ],
      LayerType.calendar => [
          ToolButton(icon: Icons.calendar_month, label: 'Réglages', onTap: () => _calendarSheet(l)),
          ToolButton(icon: Icons.font_download_outlined, label: 'Police', onTap: () => _fontSheet(l)),
        ],
      LayerType.icon => [
          ToolButton(icon: Icons.emoji_symbols, label: 'Icône', onTap: () => _iconSheet(l)),
          ToolButton(icon: Icons.format_color_fill, label: 'Couleur', onTap: () => _pickColor('Couleur', l.fill, (v) => l.fill = v)),
          ToolButton(
            icon: Icons.circle,
            label: 'Fond',
            onTap: () => _pickColor('Fond de l\'icône', l.props['bg'] as String? ?? 'none', (v) {
              if (v == 'none') {
                l.props.remove('bg');
              } else {
                l.props['bg'] = v;
              }
            }, allowNone: true),
          ),
        ],
      LayerType.garment => [
          ToolButton(icon: Icons.checkroom, label: 'Type', onTap: () => _garmentKindSheet(l)),
          ToolButton(icon: Icons.format_color_fill, label: 'Couleurs', onTap: () => _garmentColorsSheet(l)),
          ToolButton(icon: Icons.style_outlined, label: 'Design', onTap: () => _garmentDesignSheet(l)),
          ToolButton(icon: Icons.palette_outlined, label: 'Palette', onTap: _paletteSheet),
          ToolButton(icon: Icons.add_circle_outline, label: 'Ajouter', onTap: _addMenu),
          ToolButton(icon: Icons.close, label: 'Terminé', onTap: () => setState(() => _selected = null)),
        ],
      _ => <Widget>[],
    };
    if (l.type == LayerType.garment) return _toolbar(specific);
    return _toolbar([...specific, ...common]);
  }
}

/// Fenêtre de saisie d'un texte. Le contrôleur vit avec la fenêtre
/// (et n'est libéré qu'après son animation de fermeture).
class TextDialog extends StatefulWidget {
  final String title;
  final String value;
  final int lines;
  final String? helper;
  const TextDialog({super.key, required this.title, required this.value, this.lines = 1, this.helper});

  @override
  State<TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<TextDialog> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _c,
          autofocus: true,
          minLines: widget.lines,
          maxLines: widget.lines == 1 ? 1 : widget.lines + 6,
          decoration: InputDecoration(helperText: widget.helper, helperMaxLines: 4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text('OK')),
        ],
      );
}
