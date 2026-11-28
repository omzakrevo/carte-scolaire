import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/common.dart';
import 'apparel_templates.dart';
import 'studio_images.dart';
import 'studio_models.dart';
import 'studio_screen.dart';

/// Choix d'un modèle de t-shirt, polo ou maillot.
class ApparelTemplatesScreen extends StatefulWidget {
  const ApparelTemplatesScreen({super.key});

  @override
  State<ApparelTemplatesScreen> createState() => _ApparelTemplatesScreenState();
}

class _ApparelTemplatesScreenState extends State<ApparelTemplatesScreen> {
  String _category = 'tous';
  late ApparelSeed _seed;
  bool _seeded = false;
  bool _showBack = false;
  final _previews = <String, StudioDoc>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final school = AppScope.read(context).school;
    _seed = ApparelSeed(org: school.name, slogan: school.slogan, phone: school.phone, logo: school.logo);
  }

  StudioDoc _preview(ApparelTemplate t) => _previews.putIfAbsent(t.id, () => t.build(_seed));

  Future<void> _choose(ApparelTemplate t) async {
    final doc = await showDialog<StudioDoc>(context: context, builder: (_) => _ApparelSeedDialog(seed: _seed, template: t));
    if (doc != null && mounted) Navigator.pop(context, doc);
  }

  @override
  Widget build(BuildContext context) {
    final list = apparelTemplates.where((t) => _category == 'tous' || t.category == _category).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('T-shirts, polos, maillots'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _showBack = !_showBack),
            icon: const Icon(Icons.flip),
            label: Text(_showBack ? 'Dos' : 'Devant'),
          ),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), children: [
            for (final e in apparelCategories.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(e.value), selected: _category == e.key, onSelected: (_) => setState(() => _category = e.key)),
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
                childAspectRatio: 0.82,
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
                          color: const Color(0xFFECEFF1),
                          padding: const EdgeInsets.all(4),
                          child: StudioThumb(doc: _preview(t), page: _showBack ? 1 : 0),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(t.kindName, style: const TextStyle(fontSize: 11)),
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

class _ApparelSeedDialog extends StatefulWidget {
  final ApparelSeed seed;
  final ApparelTemplate template;
  const _ApparelSeedDialog({required this.seed, required this.template});

  @override
  State<_ApparelSeedDialog> createState() => _ApparelSeedDialogState();
}

class _ApparelSeedDialogState extends State<_ApparelSeedDialog> {
  late final ApparelSeed s = widget.seed;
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
    final sport = t.category == 'sport';
    return AlertDialog(
      title: Text(t.name),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.kindName, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            TextSetting(label: sport ? 'Club / sponsor' : 'Nom (entreprise, restaurant…)', value: s.org, onChanged: (v) => s.org = v),
            const SizedBox(height: 8),
            if (sport) ...[
              Row(children: [
                Expanded(child: TextSetting(label: 'Nom du joueur', value: s.playerName, onChanged: (v) => s.playerName = v)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 90,
                  child: TextSetting(label: 'Numéro', value: s.playerNumber, keyboard: TextInputType.number, onChanged: (v) => s.playerNumber = v),
                ),
              ]),
              const SizedBox(height: 4),
              Text('Pour toute une équipe : menu « Joueurs » dans l\'éditeur.', style: Theme.of(context).textTheme.bodySmall),
            ] else ...[
              TextSetting(label: 'Slogan', value: s.slogan, onChanged: (v) => s.slogan = v),
              const SizedBox(height: 8),
              TextSetting(label: 'Téléphone', value: s.phone, keyboard: TextInputType.phone, onChanged: (v) => s.phone = v),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                icon: Icon(s.logo == null ? Icons.add_photo_alternate_outlined : Icons.check_circle, color: s.logo == null ? null : Colors.green),
                label: Text(s.logo == null ? 'Logo' : 'Logo choisi'),
                onPressed: () async {
                  final b = await _pick();
                  if (b != null) setState(() => s.logo = b);
                },
              ),
            ),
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
            Text('Ensuite, touchez le vêtement pour changer son type, ses couleurs ou son design.',
                style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            s.palette = _palette;
            final doc = t.build(s);
            s.palette = null;
            Navigator.pop(context, doc);
          },
          child: const Text('Créer'),
        ),
      ],
    );
  }
}
