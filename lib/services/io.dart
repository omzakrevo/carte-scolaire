/// Accès aux fichiers : dart:io sur téléphone et ordinateur ; dans le navigateur (version web),
/// un système de fichiers enregistré dans le navigateur (IndexedDB), avec la même interface.
library;

export 'io_web.dart' if (dart.library.io) 'io_native.dart';
