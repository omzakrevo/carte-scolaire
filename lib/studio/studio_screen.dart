import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/common.dart';
import 'apparel_screen.dart';
import 'apparel_templates.dart';
import 'calendar_templates.dart';
import 'creation_screen.dart';
import 'creation_templates.dart';
import 'pdf_tools_screen.dart';
import 'studio_editor.dart';
import 'studio_images.dart';
import 'studio_models.dart';
import 'studio_render.dart';
import 'studio_store.dart';

/// Accueil du Studio : mes créations + nouveaux calendriers et pages libres.
class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  List<StudioDoc>? _docs;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    List<StudioDoc> d;
    try {
      d = await StudioStore.list();
    } catch (_) {
      d = []; // stockage indisponible (tests) : liste vide
    }
    if (mounted) setState(() => _docs = d);
  }

  Future<void> _open(StudioDoc doc) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudioEditorScreen(doc: doc)));
    await _reload();
  }

  Future<void> _newCalendar() async {
    final doc = await Navigator.of(context).push<StudioDoc>(
      MaterialPageRoute(builder: (_) => const CalendarTemplatesScreen()),
    );
    if (doc == null) return;
    await StudioStore.save(doc);
    if (mounted) await _open(doc);
  }

  Future<void> _newApparel() async {
    final doc = await Navigator.of(context).push<StudioDoc>(
      MaterialPageRoute(builder: (_) => const ApparelTemplatesScreen()),
    );
    if (doc == null) return;
    await _saveSafe(doc);
    if (mounted) await _open(doc);
  }

  Future<void> _newCreation(String type) async {
    final doc = await Navigator.of(context).push<StudioDoc>(
      MaterialPageRoute(builder: (_) => CreationTemplatesScreen(type: type)),
    );
    if (doc == null) return;
    await _saveSafe(doc);
    if (mounted) await _open(doc);
  }

  Future<void> _saveSafe(StudioDoc doc) async {
    try {
      await StudioStore.save(doc);
    } catch (_) {}
  }

  Future<void> _newBlank() async {
    final f = await showModalBottomSheet<StudioFormat>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          for (final f in pageFormats)
            ListTile(leading: const Icon(Icons.crop_portrait), title: Text(f.name), onTap: () => Navigator.pop(c, f)),
        ]),
      ),
    );
    if (f == null) return;
    final doc = StudioDoc.blank(f, name: 'Création ${f.name.split(' (').first}');
    await StudioStore.save(doc);
    if (mounted) await _open(doc);
  }

  Future<void> _docMenu(StudioDoc d) async {
    final k = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.edit), title: const Text('Ouvrir'), onTap: () => Navigator.pop(c, 'open')),
          ListTile(leading: const Icon(Icons.copy), title: const Text('Dupliquer'), onTap: () => Navigator.pop(c, 'dup')),
          ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Supprimer'), onTap: () => Navigator.pop(c, 'del')),
        ]),
      ),
    );
    switch (k) {
      case 'open':
        await _open(d);
      case 'dup':
        final c = d.clone()
          ..id = newLayerId()
          ..name = '${d.name} (copie)';
        await StudioStore.save(c);
        await _reload();
      case 'del':
        if (!mounted) return;
        if (await confirm(context, 'Supprimer ?', '« ${d.name} » sera supprimé définitivement.', ok: 'Supprimer')) {
          await StudioStore.delete(d.id);
          await _reload();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = _docs;
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Studio', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text('Calendriers, vêtements, cartes, affiches, étiquettes, CV… entièrement modifiables.', style: theme.textTheme.bodySmall),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _BigAction(
            icon: Icons.calendar_month,
            title: 'Calendrier',
            subtitle: 'A4, A3, chevalet · ${calendarTemplates.length} modèles',
            onTap: _newCalendar,
          ),
          _BigAction(
            icon: Icons.checkroom,
            title: 'T-shirt, polo, maillot',
            subtitle: 'Maquette + impression · ${apparelTemplates.length} modèles',
            onTap: _newApparel,
          ),
          _BigAction(
            icon: Icons.contact_page_outlined,
            title: 'Cartes de visite',
            subtitle: 'Recto-verso, 10 par feuille A4',
            onTap: () => _newCreation('carte'),
          ),
          _BigAction(
            icon: Icons.campaign_outlined,
            title: 'Affiches, bannières, réseaux',
            subtitle: 'Flyers, banderoles, publications',
            onTap: () => _newCreation('affiche'),
          ),
          _BigAction(
            icon: Icons.local_offer_outlined,
            title: 'Étiquettes, badges, tickets',
            subtitle: 'Code-barres, QR code, porte-clés',
            onTap: () => _newCreation('etiquette'),
          ),
          _BigAction(
            icon: Icons.description_outlined,
            title: 'CV, lettres, procurations',
            subtitle: 'Avec ou sans photo',
            onTap: () => _newCreation('cv'),
          ),
          _BigAction(
            icon: Icons.auto_awesome_outlined,
            title: 'Toutes les créations',
            subtitle: '${creationTemplates.length} modèles · dépliants, étoles, éventails…',
            onTap: () => _newCreation('depliant'),
          ),
          _BigAction(
            icon: Icons.document_scanner_outlined,
            title: 'Outils PDF',
            subtitle: 'Scanner une feuille, assembler des PDF',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PdfToolsScreen())),
          ),
          _BigAction(
            icon: Icons.dashboard_customize_outlined,
            title: 'Page libre',
            subtitle: 'Partir d\'une page blanche',
            onTap: _newBlank,
          ),
        ]),
        const SizedBox(height: 22),
        Text('Mes créations', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (docs == null)
          const Padding(padding: EdgeInsets.all(24), child: Text('Chargement…'))
        else if (docs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('Aucune création pour le moment. Commencez par un calendrier.'),
          )
        else
          LayoutBuilder(builder: (context, c) {
            final cols = (c.maxWidth / 170).floor().clamp(2, 8);
            return GridView.count(
              crossAxisCount: cols,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.72,
              children: [
                for (final d in docs)
                  _DocTile(doc: d, onTap: () => _open(d), onMenu: () => _docMenu(d)),
              ],
            );
          }),
      ]),
    );
  }
}

class _BigAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _BigAction({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 260,
      child: Card(
        color: scheme.primaryContainer,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(icon, size: 34, color: scheme.onPrimaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(subtitle, style: const TextStyle(fontSize: 12)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Aperçu réduit de la première page d'un document.
class StudioThumb extends StatelessWidget {
  final StudioDoc doc;
  final int page;
  const StudioThumb({super.key, required this.doc, this.page = 0});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.contain,
        child: DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)]),
          child: IgnorePointer(
            child: StudioPageView(doc: doc, page: doc.pages[page.clamp(0, doc.pages.length - 1)], u: 1.2),
          ),
        ),
      );
}

class _DocTile extends StatelessWidget {
  final StudioDoc doc;
  final VoidCallback onTap;
  final VoidCallback onMenu;
  const _DocTile({required this.doc, required this.onTap, required this.onMenu});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onMenu,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Container(
                color: const Color(0xFFE6E8EB),
                padding: const EdgeInsets.all(8),
                child: doc.pages.isEmpty ? const SizedBox() : StudioThumb(doc: doc),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 0, 2),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(doc.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text('${doc.pages.length} page(s)', style: const TextStyle(fontSize: 11)),
                  ]),
                ),
                IconButton(onPressed: onMenu, icon: const Icon(Icons.more_vert, size: 20)),
              ]),
            ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Choix du modèle de calendrier.

class CalendarTemplatesScreen extends StatefulWidget {
  const CalendarTemplatesScreen({super.key});

  @override
  State<CalendarTemplatesScreen> createState() => _CalendarTemplatesScreenState();
}

class _CalendarTemplatesScreenState extends State<CalendarTemplatesScreen> {
  String _category = 'tous';
  String _format = '';
  late CalendarSeed _seed;
  final _previews = <String, StudioDoc>{};
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final school = AppScope.read(context).school;
    final now = DateTime.now();
    _seed = CalendarSeed(
      year: now.month >= 9 ? now.year + 1 : now.year,
      org: school.name,
      slogan: school.slogan,
      phone: school.phone,
      address: school.address,
      website: school.website,
      logo: school.logo,
      photo: school.gallery.isEmpty ? null : school.gallery.first,
    );
  }

  StudioDoc _preview(CalendarTemplate t) => _previews.putIfAbsent(t.id, () => t.build(_seed, t));

  Future<void> _choose(CalendarTemplate t) async {
    final doc = await showDialog<StudioDoc>(context: context, builder: (_) => _SeedDialog(seed: _seed, template: t));
    if (doc != null && mounted) Navigator.pop(context, doc);
  }

  @override
  Widget build(BuildContext context) {
    final list = calendarTemplates
        .where((t) => _category == 'tous' || t.category == _category || t.category == 'tous')
        .where((t) => _format.isEmpty || t.format == _format || (_format == 'a3' && t.format == 'a3l'))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Choisir un modèle de calendrier')),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), children: [
            for (final e in calendarCategories.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(e.value), selected: _category == e.key, onSelected: (_) => setState(() => _category = e.key)),
              ),
          ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (final e in const [('', 'Tous formats'), ('a4', 'A4'), ('a3', 'A3'), ('chevalet', 'Chevalet')])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(label: Text(e.$2), selected: _format == e.$1, onSelected: (_) => setState(() => _format = e.$1)),
              ),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            final cols = (c.maxWidth / 180).floor().clamp(2, 8);
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.66,
              ),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final t = list[i];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _choose(t),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: Container(
                          color: const Color(0xFFE6E8EB),
                          padding: const EdgeInsets.all(8),
                          child: StudioThumb(doc: _preview(t), page: t.yearly ? 0 : 1),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${t.formatName.split(' (').first}${t.yearly ? ' · ${t.pageCount} page${t.pageCount > 1 ? 's' : ''}' : ' · 13 pages'}',
                              style: const TextStyle(fontSize: 11)),
                        ]),
                      ),
                    ]),
                  ),
                );
              },
            );
          }),
        ),
      ]),
    );
  }
}

/// Informations du calendrier (préremplies avec celles de la structure).
class _SeedDialog extends StatefulWidget {
  final CalendarSeed seed;
  final CalendarTemplate template;
  const _SeedDialog({required this.seed, required this.template});

  @override
  State<_SeedDialog> createState() => _SeedDialogState();
}

class _SeedDialogState extends State<_SeedDialog> {
  late final CalendarSeed s = widget.seed;
  StudioPalette? _palette;

  Future<Uint8List?> _pick() async {
    final f = await pickOneFile(type: FileType.image);
    if (f == null) return null;
    try {
      return await prepareStudioImage(f.$2);
    } catch (e) {
      if (mounted) toast(context, 'Image illisible', error: true);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.template;
    return AlertDialog(
      title: Text(t.name),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.formatName, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            TextSetting(label: 'Année', value: '${s.year}', keyboard: TextInputType.number, onChanged: (v) => s.year = int.tryParse(v) ?? s.year),
            const SizedBox(height: 8),
            TextSetting(label: 'Nom (restaurant, compagnie, boutique…)', value: s.org, onChanged: (v) => s.org = v),
            const SizedBox(height: 8),
            TextSetting(label: 'Slogan', value: s.slogan, onChanged: (v) => s.slogan = v),
            const SizedBox(height: 8),
            TextSetting(label: 'Téléphone', value: s.phone, keyboard: TextInputType.phone, onChanged: (v) => s.phone = v),
            const SizedBox(height: 8),
            TextSetting(label: 'Adresse', value: s.address, onChanged: (v) => s.address = v),
            const SizedBox(height: 8),
            TextSetting(label: 'Site web / Facebook', value: s.website, onChanged: (v) => s.website = v),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                icon: Icon(s.logo == null ? Icons.add_photo_alternate_outlined : Icons.check_circle, color: s.logo == null ? null : Colors.green),
                label: Text(s.logo == null ? 'Logo' : 'Logo choisi'),
                onPressed: () async {
                  final b = await _pick();
                  if (b != null) setState(() => s.logo = b);
                },
              ),
              OutlinedButton.icon(
                icon: Icon(s.photo == null ? Icons.add_photo_alternate_outlined : Icons.check_circle, color: s.photo == null ? null : Colors.green),
                label: Text(s.photo == null ? 'Photo principale' : 'Photo choisie'),
                onPressed: () async {
                  final b = await _pick();
                  if (b != null) setState(() => s.photo = b);
                },
              ),
            ]),
            const SizedBox(height: 12),
            Text('Couleurs', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in studioPalettes)
                InkWell(
                  onTap: () => setState(() => _palette = p),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: (_palette?.name ?? t.palette) == p.name ? Theme.of(context).colorScheme.primary : Colors.transparent,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final c in [p.primary, p.secondary, p.accent]) Container(width: 14, height: 22, color: c),
                      ]),
                      Text(p.name, style: const TextStyle(fontSize: 10)),
                    ]),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            Text('Tout reste modifiable ensuite : textes, photos, couleurs, polices, positions.',
                style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            s.palette = _palette;
            final doc = t.build(s, t);
            s.palette = null;
            Navigator.pop(context, doc);
          },
          child: const Text('Créer'),
        ),
      ],
    );
  }
}
