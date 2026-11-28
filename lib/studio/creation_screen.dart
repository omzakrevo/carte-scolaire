import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/common.dart';
import 'creation_templates.dart';
import 'studio_images.dart';
import 'studio_models.dart';
import 'studio_screen.dart';

/// Choix d'un modèle de création (cartes, affiches, bannières, étiquettes, CV…).
class CreationTemplatesScreen extends StatefulWidget {
  final String? type;
  const CreationTemplatesScreen({super.key, this.type});

  @override
  State<CreationTemplatesScreen> createState() => _CreationTemplatesScreenState();
}

class _CreationTemplatesScreenState extends State<CreationTemplatesScreen> {
  late String _type = widget.type ?? 'carte';
  late CreationSeed _seed;
  bool _seeded = false;
  bool _back = false;
  final _previews = <String, StudioDoc>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final school = AppScope.read(context).school;
    _seed = CreationSeed(
      org: school.name,
      slogan: school.slogan,
      phone: school.phone,
      address: school.address,
      website: school.website,
      services: school.services,
      logo: school.logo,
      photo: school.gallery.isEmpty ? null : school.gallery.first,
    );
  }

  StudioDoc _preview(CreationTemplate t) => _previews.putIfAbsent(t.id, () => t.create(_seed));

  Future<void> _choose(CreationTemplate t) async {
    final doc = await showDialog<StudioDoc>(context: context, builder: (_) => _CreationSeedDialog(seed: _seed, template: t));
    if (doc != null && mounted) Navigator.pop(context, doc);
  }

  @override
  Widget build(BuildContext context) {
    final list = creationTemplates.where((t) => t.type == _type).toList();
    final twoSided = list.any((t) => t.pageNames.length > 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(creationTypes[_type] ?? 'Créations'),
        actions: [
          if (twoSided)
            TextButton.icon(
              onPressed: () => setState(() => _back = !_back),
              icon: const Icon(Icons.flip),
              label: Text(_back ? 'Verso' : 'Recto'),
            ),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), children: [
            for (final e in creationTypes.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) => setState(() => _type = e.key)),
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
                childAspectRatio: 0.8,
              ),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final t = list[i];
                final d = _preview(t);
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _choose(t),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: Container(
                          color: const Color(0xFFECEFF1),
                          padding: const EdgeInsets.all(6),
                          child: StudioThumb(doc: d, page: _back && d.pages.length > 1 ? 1 : 0),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                          Text('${t.formatName.split(' (').first}${d.pages.length > 1 ? ' · recto-verso' : ''}',
                              style: const TextStyle(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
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

class _CreationSeedDialog extends StatefulWidget {
  final CreationSeed seed;
  final CreationTemplate template;
  const _CreationSeedDialog({required this.seed, required this.template});

  @override
  State<_CreationSeedDialog> createState() => _CreationSeedDialogState();
}

class _CreationSeedDialogState extends State<_CreationSeedDialog> {
  late final CreationSeed s = widget.seed;
  StudioPalette? _palette;

  Future<Uint8List?> _pick() async {
    final f = await pickOneFile(type: FileType.image);
    if (f == null) return null;
    try {
      return await prepareStudioImage(f.$2);
    } catch (_) {
      if (mounted) toast(context, 'Image illisible', error: true);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.template;
    final person = const {'cv', 'lettre', 'badge', 'porte_cle', 'cahier', 'etole', 'eventail', 'tableau', 'carte'}.contains(t.type);
    Widget gap() => const SizedBox(height: 8);
    Widget imageButton(String label, Uint8List? v, ValueChanged<Uint8List> set) => OutlinedButton.icon(
          icon: Icon(v == null ? Icons.add_photo_alternate_outlined : Icons.check_circle, color: v == null ? null : Colors.green),
          label: Text(v == null ? label : '$label choisi(e)'),
          onPressed: () async {
            final b = await _pick();
            if (b != null) setState(() => set(b));
          },
        );
    return AlertDialog(
      title: Text(t.name),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${creationTypes[t.type]} · ${t.formatName}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            if (person) ...[
              TextSetting(label: t.type == 'cv' || t.type == 'lettre' ? 'Vos prénom et nom' : 'Nom de la personne', value: s.name, onChanged: (v) => s.name = v),
              gap(),
              TextSetting(label: t.type == 'lettre' ? 'Poste visé ou occupé' : 'Fonction / métier', value: s.role, onChanged: (v) => s.role = v),
              gap(),
            ],
            TextSetting(label: t.type == 'lettre' ? 'Entreprise destinataire' : 'Entreprise, structure ou école', value: s.org, onChanged: (v) => s.org = v),
            gap(),
            if (t.type != 'lettre' && t.type != 'cv') ...[
              TextSetting(label: 'Slogan', value: s.slogan, onChanged: (v) => s.slogan = v),
              gap(),
              TextSetting(label: 'Services ou produits (séparés par ;)', value: s.services.replaceAll('\n', ' ; '), onChanged: (v) => s.services = v),
              gap(),
            ],
            TextSetting(label: 'Téléphone / WhatsApp', value: s.phone, keyboard: TextInputType.phone, onChanged: (v) => s.phone = v),
            gap(),
            TextSetting(label: 'E-mail', value: s.email, keyboard: TextInputType.emailAddress, onChanged: (v) => s.email = v),
            gap(),
            TextSetting(label: 'Adresse', value: s.address, onChanged: (v) => s.address = v),
            gap(),
            TextSetting(label: 'Site web ou page (pour le QR code)', value: s.website, onChanged: (v) => s.website = v),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              imageButton('Logo', s.logo, (b) => s.logo = b),
              imageButton(t.type == 'cv' ? 'Votre photo' : 'Photo principale', s.photo, (b) => s.photo = b),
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
            Text('Tout reste modifiable ensuite : touchez un texte ou une photo dans l\'éditeur.', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            s.palette = _palette;
            final doc = t.create(s);
            s.palette = null;
            Navigator.pop(context, doc);
          },
          child: const Text('Créer'),
        ),
      ],
    );
  }
}
