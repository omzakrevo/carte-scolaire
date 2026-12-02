import '../services/io.dart';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';

import '../card_kinds.dart';
import '../services/license.dart';
import '../services/ocr_engine.dart';
import '../services/photo_utils.dart';
import '../services/sheet_reader.dart';
import '../widgets/common.dart';
import 'pdf_tools.dart';
import 'scan_tools.dart';

/// Outils PDF : assembler des fichiers, scanner des documents photographiés.
class PdfToolsScreen extends StatelessWidget {
  const PdfToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, String sub, Widget screen) => Card(
          child: ListTile(
            leading: Icon(icon, size: 36),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Outils PDF')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        tile(Icons.document_scanner_outlined, 'Photo → PDF scanné',
            'Redressez la feuille, rendu net (couleur, gris, noir et blanc) et texte reconnu, sélectionnable.', const ScanScreen()),
        const SizedBox(height: 8),
        tile(Icons.merge_type, 'Assembler des PDF',
            'Plusieurs PDF et images en un seul fichier, dans l\'ordre que vous choisissez.', const PdfMergeScreen()),
      ]),
    );
  }
}

Future<void> showPdfResult(BuildContext context, Uint8List bytes, String name, {String text = ''}) =>
    Navigator.of(context).push(MaterialPageRoute(
      builder: (c) => Scaffold(
        appBar: AppBar(title: Text(name), actions: [
          if (text.trim().isNotEmpty)
            IconButton(
              tooltip: 'Texte reconnu',
              icon: const Icon(Icons.text_snippet_outlined),
              onPressed: () => showDialog<void>(
                context: c,
                builder: (d) => AlertDialog(
                  title: const Text('Texte reconnu'),
                  content: SizedBox(width: 480, child: SingleChildScrollView(child: SelectableText(text))),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: text));
                        Navigator.pop(d);
                        toast(c, 'Texte copié.');
                      },
                      child: const Text('Copier'),
                    ),
                    TextButton(onPressed: () => Navigator.pop(d), child: const Text('Fermer')),
                  ],
                ),
              ),
            ),
        ]),
        body: PdfPreview(
          build: (_) async => bytes,
          pdfFileName: '${name.replaceAll(RegExp(r'[^\w\- ]+'), '').trim().replaceAll(' ', '_')}.pdf',
          canChangeOrientation: false,
          canChangePageFormat: false,
          canDebug: false,
        ),
      ),
    ));

/// Fenêtre d'attente pendant un long travail.
Future<T?> _busy<T>(BuildContext context, ValueNotifier<String> step, Future<T> Function() job) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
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
  try {
    return await job();
  } catch (e) {
    if (context.mounted) toast(context, 'Échec : $e', error: true);
    return null;
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}

// ---------------------------------------------------------------------------
// Assembler des PDF.

class PdfMergeScreen extends StatefulWidget {
  const PdfMergeScreen({super.key});

  @override
  State<PdfMergeScreen> createState() => _PdfMergeScreenState();
}

class _PdfMergeScreenState extends State<PdfMergeScreen> {
  final _items = <MergeItem>[];

  Future<void> _add() async {
    List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        dialogTitle: 'Fichiers à assembler',
      );
    } catch (e) {
      if (mounted) toast(context, 'Impossible d\'ouvrir le sélecteur : $e', error: true);
      return;
    }
    for (final f in files) {
      _items.add(MergeItem(f.name, await f.readAsBytes()));
    }
    if (mounted) setState(() {});
  }

  Future<void> _merge() async {
    final trial = LicenseScope.watermarkOf(context, studioModule);
    final step = ValueNotifier('Préparation…');
    final bytes = await _busy(context, step, () => mergeToPdf(List.of(_items), trial: trial, onStep: (n) => step.value = 'Ajout de « $n »…'));
    if (bytes != null && mounted) await showPdfResult(context, bytes, 'Documents assemblés');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assembler des PDF')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Ajouter')),
      body: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('Ajoutez des PDF ou des images, puis faites-les glisser (poignée à droite) pour choisir l\'ordre.'),
        ),
        Expanded(
          child: _items.isEmpty
              ? const Center(child: Text('Aucun fichier pour le moment.'))
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: _items.length,
                  onReorder: (a, b) => setState(() {
                    if (b > a) b--;
                    _items.insert(b, _items.removeAt(a));
                  }),
                  itemBuilder: (_, i) {
                    final it = _items[i];
                    return ListTile(
                      key: ObjectKey(it),
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${it.isPdf ? 'PDF' : 'Image'} · ${(it.bytes.length / 1024).round()} Ko'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _items.removeAt(i))),
                        ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                      ]),
                    );
                  },
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _items.isEmpty ? null : _merge,
                icon: const Icon(Icons.picture_as_pdf),
                label: Text('Assembler ${_items.length} fichier(s) en un PDF'),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Scanner des documents.

class _ScanItem {
  Uint8List original;
  ScanCorners corners;
  String filter;
  Uint8List? result;
  _ScanItem(this.original, {ScanCorners? corners, this.filter = 'couleur'}) : corners = corners ?? List.of(defaultCorners);
}

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _pages = <_ScanItem>[];
  bool _ocr = OcrEngine.offlineSupported;
  bool _working = false;

  Future<void> _render(_ScanItem it) async {
    it.result = await processScan(it.original, it.corners, it.filter);
    if (mounted) setState(() {});
  }

  /// Nouvelle page : photo préparée et coins de la feuille cherchés automatiquement.
  Future<_ScanItem> _newItem(Uint8List bytes) async {
    final photo = await loadScanPhoto(bytes);
    ScanCorners? c;
    try {
      c = await detectCorners(photo);
    } catch (_) {}
    return _ScanItem(photo, corners: c);
  }

  Future<void> _addCamera() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 3200, imageQuality: 92);
    if (x == null) return;
    final it = await _newItem(await x.readAsBytes());
    if (!mounted) return;
    if (await _edit(it, isNew: true)) {
      _pages.add(it);
      await _render(it);
    }
  }

  Future<void> _addFiles() async {
    List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(type: FileType.image, dialogTitle: 'Photos des pages');
    } catch (e) {
      if (mounted) toast(context, 'Impossible d\'ouvrir le sélecteur : $e', error: true);
      return;
    }
    if (files.isEmpty) return;
    setState(() => _working = true);
    try {
      for (final f in files) {
        final it = await _newItem(await f.readAsBytes());
        _pages.add(it);
        await _render(it);
      }
    } catch (e) {
      if (mounted) toast(context, 'Image illisible : $e', error: true);
    }
    if (mounted) setState(() => _working = false);
    if (files.length == 1 && _pages.isNotEmpty && mounted) await _editAt(_pages.length - 1);
  }

  /// Ouvre le réglage d'une page. Renvoie vrai si validé.
  Future<bool> _edit(_ScanItem it, {bool isNew = false}) async {
    final r = await Navigator.of(context).push<_ScanItem>(
      MaterialPageRoute(builder: (_) => ScanEditScreen(item: it), fullscreenDialog: true),
    );
    return r != null;
  }

  Future<void> _editAt(int i) async {
    if (await _edit(_pages[i])) await _render(_pages[i]);
  }

  Future<void> _build() async {
    final trial = LicenseScope.watermarkOf(context, studioModule);
    final step = ValueNotifier('Préparation…');
    final pages = <ScanPage>[];
    final texts = <String>[];
    final bytes = await _busy(context, step, () async {
      for (var i = 0; i < _pages.length; i++) {
        final it = _pages[i];
        final jpg = it.result ?? await processScan(it.original, it.corners, it.filter);
        final (w, h) = imageSize(jpg);
        var words = <OcrWord>[];
        if (_ocr) {
          step.value = 'Lecture du texte, page ${i + 1} sur ${_pages.length}…';
          try {
            words = await OcrEngine.recognize(jpg);
          } catch (_) {}
        }
        texts.add(wordsToText(words));
        pages.add(ScanPage(jpg, w, h, words));
      }
      step.value = 'Création du PDF…';
      return scansToPdf(pages, trial: trial);
    });
    if (bytes != null && mounted) {
      await showPdfResult(context, bytes, 'Document scanné', text: texts.where((t) => t.isNotEmpty).join('\n\n— — —\n\n'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = !Platform.isWindows && !Platform.isLinux && !Platform.isMacOS;
    return Scaffold(
      appBar: AppBar(title: const Text('Photo → PDF scanné')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            if (camera) FilledButton.icon(onPressed: _working ? null : _addCamera, icon: const Icon(Icons.photo_camera), label: const Text('Photographier')),
            OutlinedButton.icon(onPressed: _working ? null : _addFiles, icon: const Icon(Icons.photo_library_outlined), label: const Text('Choisir des photos')),
          ]),
        ),
        if (OcrEngine.offlineSupported)
          SwitchListTile(
            value: _ocr,
            onChanged: (v) => setState(() => _ocr = v),
            title: const Text('Reconnaître le texte (OCR)'),
            subtitle: const Text('Le texte du PDF devient sélectionnable et copiable. Sans Internet.'),
          ),
        if (_working) const LinearProgressIndicator(),
        Expanded(
          child: _pages.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Photographiez vos pages (une par une) ou choisissez des photos.', textAlign: TextAlign.center),
                  ),
                )
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: _pages.length,
                  onReorder: (a, b) => setState(() {
                    if (b > a) b--;
                    _pages.insert(b, _pages.removeAt(a));
                  }),
                  itemBuilder: (_, i) {
                    final it = _pages[i];
                    return ListTile(
                      key: ObjectKey(it),
                      onTap: () => _editAt(i),
                      leading: SizedBox(
                        width: 54,
                        height: 70,
                        child: it.result == null
                            ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                            : Image.memory(it.result!, fit: BoxFit.contain, gaplessPlayback: true),
                      ),
                      title: Text('Page ${i + 1}'),
                      subtitle: Text('${scanFilters[it.filter]} · touchez pour ajuster'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _pages.removeAt(i))),
                        ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                      ]),
                    );
                  },
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _pages.isEmpty || _working ? null : _build,
                icon: const Icon(Icons.picture_as_pdf),
                label: Text('Créer le PDF (${_pages.length} page${_pages.length > 1 ? 's' : ''})'),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Réglage d'une page : les 4 coins de la feuille, la rotation et le rendu.
class ScanEditScreen extends StatefulWidget {
  final dynamic item;
  const ScanEditScreen({super.key, required this.item});

  @override
  State<ScanEditScreen> createState() => _ScanEditScreenState();
}

class _ScanEditScreenState extends State<ScanEditScreen> {
  late _ScanItem it = widget.item as _ScanItem;
  late List<Offset> _c = [for (final p in it.corners) Offset(p.$1, p.$2)];
  late String _filter = it.filter;
  Uint8List? _preview;
  bool _busy = false;
  Size? _imgSize;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    final codec = await instantiateImageCodecFromBytes(it.original);
    if (mounted) setState(() => _imgSize = codec);
  }

  Future<void> _rotate(bool cw) async {
    setState(() => _busy = true);
    it.original = await rotatePhoto(it.original, cw);
    _c = [for (final p in (await detectCorners(it.original).catchError((_) => null)) ?? defaultCorners) Offset(p.$1, p.$2)];
    _preview = null;
    await _measure();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _detect() async {
    setState(() => _busy = true);
    ScanCorners? c;
    try {
      c = await detectCorners(it.original);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      _preview = null;
      if (c != null) _c = [for (final p in c) Offset(p.$1, p.$2)];
    });
    if (c == null) toast(context, 'Feuille non trouvée : placez les coins à la main (fond plus sombre que la feuille, de préférence).');
  }

  Future<void> _showPreview() async {
    setState(() => _busy = true);
    _preview = await processScan(it.original, [for (final o in _c) (o.dx, o.dy)], _filter, maxSide: 1200);
    if (mounted) setState(() => _busy = false);
  }

  void _done() {
    it.corners = [for (final o in _c) (o.dx, o.dy)];
    it.filter = _filter;
    Navigator.pop(context, it);
  }

  @override
  Widget build(BuildContext context) {
    final size = _imgSize;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajuster la page'),
        actions: [
          IconButton(tooltip: 'Tourner à gauche', onPressed: _busy ? null : () => _rotate(false), icon: const Icon(Icons.rotate_left)),
          IconButton(tooltip: 'Tourner à droite', onPressed: _busy ? null : () => _rotate(true), icon: const Icon(Icons.rotate_right)),
          TextButton(onPressed: _busy ? null : _done, child: const Text('Valider')),
        ],
      ),
      body: Column(children: [
        if (_busy) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text(_preview == null ? 'Coins trouvés automatiquement : ajustez les 4 ronds si besoin.' : 'Aperçu du résultat. Touchez « Coins » pour revenir.',
              style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _preview != null
                ? Image.memory(_preview!, fit: BoxFit.contain)
                : size == null
                    ? const Center(child: CircularProgressIndicator())
                    : LayoutBuilder(builder: (context, c) {
                        final k = [c.maxWidth / size.width, c.maxHeight / size.height].reduce((a, b) => a < b ? a : b);
                        final w = size.width * k, h = size.height * k;
                        return Center(
                          child: SizedBox(
                            width: w,
                            height: h,
                            child: Stack(clipBehavior: Clip.none, children: [
                              Positioned.fill(child: Image.memory(it.original, fit: BoxFit.fill, gaplessPlayback: true)),
                              Positioned.fill(child: CustomPaint(painter: _QuadPainter([for (final o in _c) Offset(o.dx * w, o.dy * h)]))),
                              for (var i = 0; i < 4; i++)
                                Positioned(
                                  left: _c[i].dx * w - 22,
                                  top: _c[i].dy * h - 22,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanUpdate: (d) => setState(() {
                                      _c[i] = Offset(
                                        (_c[i].dx + d.delta.dx / w).clamp(0.0, 1.0),
                                        (_c[i].dy + d.delta.dy / h).clamp(0.0, 1.0),
                                      );
                                    }),
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      alignment: Alignment.center,
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.6),
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.blue, width: 3),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ]),
                          ),
                        );
                      }),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(spacing: 6, runSpacing: 4, alignment: WrapAlignment.center, children: [
                for (final e in scanFilters.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _filter == e.key,
                    onSelected: (_) {
                      setState(() => _filter = e.key);
                      if (_preview != null) _showPreview();
                    },
                  ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => setState(() => _c = [for (final p in defaultCorners) Offset(p.$1, p.$2)]),
                    icon: const Icon(Icons.crop_free),
                    label: const Text('Entière'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _detect,
                    icon: const Icon(Icons.auto_fix_high),
                    label: const Text('Auto'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _busy ? null : (_preview == null ? _showPreview : () => setState(() => _preview = null)),
                    icon: Icon(_preview == null ? Icons.visibility : Icons.crop),
                    label: Text(_preview == null ? 'Aperçu' : 'Coins'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Taille en pixels d'une image (sans tout décoder dans l'interface).
Future<Size> instantiateImageCodecFromBytes(Uint8List bytes) async {
  final (w, h) = await compute(imageSize, bytes);
  return Size(w.toDouble(), h.toDouble());
}

class _QuadPainter extends CustomPainter {
  final List<Offset> p;
  _QuadPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addPolygon(p, true);
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), path),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.blue);
  }

  @override
  bool shouldRepaint(_QuadPainter old) => true;
}
