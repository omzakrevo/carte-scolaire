import 'dart:convert';
import '../services/io.dart';

import '../services/storage.dart';
import 'studio_models.dart';

/// Enregistrement des documents du Studio : un fichier JSON par document,
/// dans le dossier de l'application (séparé des projets de cartes).
class StudioStore {
  static Future<Directory> _dir() async {
    final base = await Storage.baseDir();
    final d = Directory('${base.path}${Platform.pathSeparator}studio');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<File> _file(String id) async =>
      File('${(await _dir()).path}${Platform.pathSeparator}${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.json');

  /// Résumé d'un document pour la liste (sans charger les images).
  static Future<List<StudioDoc>> list() async {
    final d = await _dir();
    final out = <StudioDoc>[];
    await for (final f in d.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        out.add(StudioDoc.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>));
      } catch (_) {
        // Fichier abîmé : ignoré.
      }
    }
    out.sort((a, b) => b.updated.compareTo(a.updated));
    return out;
  }

  static Future<void> save(StudioDoc doc) async {
    doc.updated = DateTime.now();
    doc.pruneImages();
    final f = await _file(doc.id);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(doc.toJson()), flush: true);
    await tmp.rename(f.path);
  }

  static Future<void> delete(String id) async {
    final f = await _file(id);
    if (await f.exists()) await f.delete();
  }
}
