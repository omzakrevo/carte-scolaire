// Version web : fichiers et dossiers gardés dans le navigateur (IndexedDB).
// Même interface que dart:io pour ce dont l'application se sert (File, Directory, Platform…).
// Tout est chargé en mémoire au démarrage puis chaque écriture est recopiée dans IndexedDB.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

export 'dart:io' hide File, Directory, FileSystemEntity, FileStat, Platform, FileSystemEntityType, FileSystemException;

const _dbName = 'carte_scolaire';
const _store = 'files';
const _times = 'mtime';

class _Vfs {
  static final Map<String, Uint8List> files = {};
  static final Map<String, DateTime> mtime = {};
  static web.IDBDatabase? _db;
  static Future<void>? _ready;

  static Future<void> ready() => _ready ??= _load();

  static Future<T> _req<T extends JSAny?>(web.IDBRequest r) {
    final c = Completer<T>();
    r.onsuccess = ((web.Event _) => c.complete(r.result as T)).toJS;
    r.onerror = ((web.Event _) => c.completeError(StateError('IndexedDB'))).toJS;
    return c.future;
  }

  static Future<void> _load() async {
    try {
      final open = web.window.indexedDB.open(_dbName, 1);
      open.onupgradeneeded = ((web.Event _) {
        final db = open.result as web.IDBDatabase;
        if (!db.objectStoreNames.contains(_store)) db.createObjectStore(_store);
        if (!db.objectStoreNames.contains(_times)) db.createObjectStore(_times);
      }).toJS;
      final db = await _req<web.IDBDatabase>(open);
      _db = db;
      final tx = db.transaction([_store.toJS, _times.toJS].toJS, 'readonly');
      final keys = await _req<JSArray<JSAny?>>(tx.objectStore(_store).getAllKeys());
      final vals = await _req<JSArray<JSAny?>>(tx.objectStore(_store).getAll());
      final tKeys = await _req<JSArray<JSAny?>>(tx.objectStore(_times).getAllKeys());
      final tVals = await _req<JSArray<JSAny?>>(tx.objectStore(_times).getAll());
      final k = keys.toDart, v = vals.toDart;
      for (var i = 0; i < k.length && i < v.length; i++) {
        files[(k[i] as JSString).toDart] = (v[i] as JSUint8Array).toDart;
      }
      final tk = tKeys.toDart, tv = tVals.toDart;
      for (var i = 0; i < tk.length && i < tv.length; i++) {
        mtime[(tk[i] as JSString).toDart] = DateTime.fromMillisecondsSinceEpoch((tv[i] as JSNumber).toDartInt);
      }
      // Demande au navigateur de ne pas effacer ces données quand l'espace manque.
      try {
        web.window.navigator.storage.persist();
      } catch (_) {}
    } catch (_) {
      // Navigation privée ou stockage bloqué : l'application marche en mémoire.
      _db = null;
    }
  }

  static Future<void> _write(String path, Uint8List? bytes) async {
    final db = _db;
    if (db == null) return;
    try {
      final tx = db.transaction([_store.toJS, _times.toJS].toJS, 'readwrite');
      if (bytes == null) {
        tx.objectStore(_store).delete(path.toJS);
        tx.objectStore(_times).delete(path.toJS);
      } else {
        tx.objectStore(_store).put(bytes.toJS, path.toJS);
        tx.objectStore(_times).put(DateTime.now().millisecondsSinceEpoch.toJS, path.toJS);
      }
      final c = Completer<void>();
      tx.oncomplete = ((web.Event _) => c.complete()).toJS;
      tx.onerror = ((web.Event _) => c.complete()).toJS;
      tx.onabort = ((web.Event _) => c.complete()).toJS;
      await c.future;
    } catch (_) {}
  }

  static String norm(String p) {
    final parts = <String>[];
    for (final s in p.replaceAll('\\', '/').split('/')) {
      if (s.isEmpty || s == '.') continue;
      if (s == '..') {
        if (parts.isNotEmpty) parts.removeLast();
      } else {
        parts.add(s);
      }
    }
    return '/${parts.join('/')}';
  }

  static void put(String path, Uint8List bytes) {
    files[path] = bytes;
    mtime[path] = DateTime.now();
  }

  static Future<void> save(String path, Uint8List bytes) async {
    put(path, bytes);
    await _write(path, bytes);
  }

  static Future<void> remove(String path) async {
    files.remove(path);
    mtime.remove(path);
    await _write(path, null);
  }

  static bool dirExists(String path) {
    if (path == '/') return true;
    final prefix = '$path/';
    return _dirs.contains(path) || files.keys.any((k) => k.startsWith(prefix));
  }

  /// Dossiers créés vides (les autres existent dès qu'ils contiennent un fichier).
  static final Set<String> _dirs = {};
}

class FileSystemException implements Exception {
  final String message;
  final String path;
  const FileSystemException([this.message = '', this.path = '']);
  @override
  String toString() => 'FileSystemException: $message, path = \'$path\'';
}

enum FileSystemEntityType { file, directory, notFound }

class FileStat {
  final DateTime modified;
  final DateTime changed;
  final DateTime accessed;
  final int size;
  final FileSystemEntityType type;
  FileStat._(this.modified, this.size, this.type)
      : changed = modified,
        accessed = modified;
}

abstract class FileSystemEntity {
  String get path;
  Uri get uri => Uri(path: path);
  Directory get parent {
    final i = path.lastIndexOf('/');
    return Directory(i <= 0 ? '/' : path.substring(0, i));
  }

  Future<bool> exists();
  bool existsSync();
  Future<FileSystemEntity> delete({bool recursive = false});
  Future<FileStat> stat();
  static String parentOf(String p) {
    final n = _Vfs.norm(p);
    final i = n.lastIndexOf('/');
    return i <= 0 ? '/' : n.substring(0, i);
  }
}

class File extends FileSystemEntity {
  @override
  final String path;
  File(String path) : path = _Vfs.norm(path);

  String get _p => path;

  @override
  Future<bool> exists() async {
    await _Vfs.ready();
    return _Vfs.files.containsKey(_p);
  }

  @override
  bool existsSync() => _Vfs.files.containsKey(_p);

  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    await _Vfs.ready();
    if (!_Vfs.files.containsKey(_p)) await _Vfs.save(_p, Uint8List(0));
    return this;
  }

  Future<Uint8List> readAsBytes() async {
    await _Vfs.ready();
    final b = _Vfs.files[_p];
    if (b == null) throw FileSystemException('Fichier introuvable', _p);
    return b;
  }

  Uint8List readAsBytesSync() {
    final b = _Vfs.files[_p];
    if (b == null) throw FileSystemException('Fichier introuvable', _p);
    return b;
  }

  Future<String> readAsString({Encoding encoding = utf8}) async => encoding.decode(await readAsBytes());
  String readAsStringSync({Encoding encoding = utf8}) => encoding.decode(readAsBytesSync());

  Future<File> writeAsBytes(List<int> bytes, {Object? mode, bool flush = false}) async {
    await _Vfs.ready();
    await _Vfs.save(_p, bytes is Uint8List ? Uint8List.fromList(bytes) : Uint8List.fromList(bytes));
    return this;
  }

  Future<File> writeAsString(String contents, {Object? mode, Encoding encoding = utf8, bool flush = false}) =>
      writeAsBytes(encoding.encode(contents));

  void writeAsBytesSync(List<int> bytes, {Object? mode, bool flush = false}) {
    _Vfs.put(_p, Uint8List.fromList(bytes));
    unawaited(_Vfs.save(_p, _Vfs.files[_p]!));
  }

  void writeAsStringSync(String contents, {Object? mode, Encoding encoding = utf8, bool flush = false}) =>
      writeAsBytesSync(encoding.encode(contents));

  @override
  Future<File> delete({bool recursive = false}) async {
    await _Vfs.ready();
    if (!_Vfs.files.containsKey(_p)) throw FileSystemException('Fichier introuvable', _p);
    await _Vfs.remove(_p);
    return this;
  }

  void deleteSync({bool recursive = false}) {
    _Vfs.files.remove(_p);
    unawaited(_Vfs.remove(_p));
  }

  Future<File> rename(String newPath) async {
    final b = await readAsBytes();
    final to = File(newPath);
    await _Vfs.save(to.path, b);
    await _Vfs.remove(_p);
    return to;
  }

  Future<File> copy(String newPath) async {
    final b = await readAsBytes();
    final to = File(newPath);
    await _Vfs.save(to.path, Uint8List.fromList(b));
    return to;
  }

  Future<int> length() async => (await readAsBytes()).length;
  int lengthSync() => readAsBytesSync().length;

  Future<DateTime> lastModified() async {
    await _Vfs.ready();
    return _Vfs.mtime[_p] ?? DateTime.now();
  }

  @override
  Future<FileStat> stat() async {
    await _Vfs.ready();
    final b = _Vfs.files[_p];
    if (b == null) return FileStat._(DateTime(0), -1, FileSystemEntityType.notFound);
    return FileStat._(_Vfs.mtime[_p] ?? DateTime.now(), b.length, FileSystemEntityType.file);
  }

  @override
  String toString() => "File: '$path'";
}

class Directory extends FileSystemEntity {
  @override
  final String path;
  Directory(String path) : path = _Vfs.norm(path);

  static Directory get systemTemp => Directory('/tmp');

  @override
  Future<bool> exists() async {
    await _Vfs.ready();
    return _Vfs.dirExists(path);
  }

  @override
  bool existsSync() => _Vfs.dirExists(path);

  Future<Directory> create({bool recursive = false}) async {
    await _Vfs.ready();
    var p = path;
    while (p != '/' && p.isNotEmpty) {
      _Vfs._dirs.add(p);
      p = FileSystemEntity.parentOf(p);
    }
    return this;
  }

  void createSync({bool recursive = false}) {
    var p = path;
    while (p != '/' && p.isNotEmpty) {
      _Vfs._dirs.add(p);
      p = FileSystemEntity.parentOf(p);
    }
  }

  Future<Directory> createTemp([String? prefix]) async {
    final d = Directory('$path/${prefix ?? 'tmp'}${DateTime.now().microsecondsSinceEpoch}');
    return d.create();
  }

  Stream<FileSystemEntity> list({bool recursive = false, bool followLinks = true}) async* {
    await _Vfs.ready();
    final prefix = path == '/' ? '/' : '$path/';
    final seenDirs = <String>{};
    final out = <FileSystemEntity>[];
    for (final k in [..._Vfs.files.keys, ..._Vfs._dirs]) {
      if (!k.startsWith(prefix) || k == path) continue;
      final rest = k.substring(prefix.length);
      final parts = rest.split('/');
      final isFile = _Vfs.files.containsKey(k);
      // Dossiers intermédiaires.
      for (var i = 1; i < parts.length; i++) {
        if (!recursive && i > 1) break;
        final d = prefix + parts.sublist(0, i).join('/');
        if (seenDirs.add(d)) out.add(Directory(d));
      }
      if (parts.length == 1 || recursive) {
        if (isFile) {
          out.add(File(k));
        } else if (seenDirs.add(k)) {
          out.add(Directory(k));
        }
      }
    }
    for (final e in out) {
      yield e;
    }
  }

  List<FileSystemEntity> listSync({bool recursive = false, bool followLinks = true}) {
    final prefix = path == '/' ? '/' : '$path/';
    final out = <FileSystemEntity>[];
    final seen = <String>{};
    for (final k in _Vfs.files.keys) {
      if (!k.startsWith(prefix)) continue;
      final parts = k.substring(prefix.length).split('/');
      if (parts.length == 1) {
        out.add(File(k));
      } else if (recursive) {
        out.add(File(k));
      } else if (seen.add(parts.first)) {
        out.add(Directory(prefix + parts.first));
      }
    }
    return out;
  }

  @override
  Future<Directory> delete({bool recursive = false}) async {
    await _Vfs.ready();
    final prefix = '$path/';
    for (final k in _Vfs.files.keys.where((k) => k.startsWith(prefix)).toList()) {
      await _Vfs.remove(k);
    }
    _Vfs._dirs.removeWhere((d) => d == path || d.startsWith(prefix));
    return this;
  }

  Future<Directory> rename(String newPath) async {
    await _Vfs.ready();
    final to = Directory(newPath);
    final prefix = '$path/';
    for (final k in _Vfs.files.keys.where((k) => k.startsWith(prefix)).toList()) {
      final b = _Vfs.files[k]!;
      await _Vfs.save(to.path + k.substring(path.length), b);
      await _Vfs.remove(k);
    }
    for (final d in _Vfs._dirs.where((d) => d == path || d.startsWith(prefix)).toList()) {
      _Vfs._dirs.remove(d);
      _Vfs._dirs.add(to.path + d.substring(path.length));
    }
    return to;
  }

  @override
  Future<FileStat> stat() async => FileStat._(DateTime.now(), 0,
      (await exists()) ? FileSystemEntityType.directory : FileSystemEntityType.notFound);

  @override
  String toString() => "Directory: '$path'";
}

/// Dans le navigateur : ni Android, ni iPhone, ni ordinateur de bureau.
class Platform {
  static const String pathSeparator = '/';
  static const bool isAndroid = false;
  static const bool isIOS = false;
  static const bool isWindows = false;
  static const bool isMacOS = false;
  static const bool isLinux = false;
  static const bool isFuchsia = false;
  static const String operatingSystem = 'web';
  static String get localHostname => 'Navigateur';
  static int get numberOfProcessors => 4;
  static const Map<String, String> environment = {};
}

Future<Directory> getApplicationSupportDirectory() async {
  await _Vfs.ready();
  return Directory('/support');
}

Future<Directory> getTemporaryDirectory() async {
  await _Vfs.ready();
  return Directory('/tmp');
}
