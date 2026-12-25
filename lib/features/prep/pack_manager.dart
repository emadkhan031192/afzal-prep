import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Single config point for pack hosting. Primary host is Cloudflare R2
/// (bucket afzal-academy, public r2.dev URL). GitHub Pages stays as
/// automatic fallback until the repo goes private.
/// Override at build time: --dart-define=PACK_BASE_URL=URL/packs/
const String packFallbackBaseUrl =
    'https://emadkhan031192.github.io/afzal-prep/packs/';
const String packR2BaseUrl =
    'https://pub-64b985342add4fd885b669b0d77cb9ec.r2.dev/packs/';
const String packBaseUrl = String.fromEnvironment(
  'PACK_BASE_URL',
  defaultValue: packR2BaseUrl,
);

/// Downloads, caches and loads content packs. Packs are gzipped JSON of
/// public study material only — no personal data is sent or collected.
class PackManager {
  PackManager({this.baseUrl = packBaseUrl, this._cacheDirOverride});

  final String baseUrl;
  final Directory? _cacheDirOverride;

  Future<Directory> _cacheDir() async {
    if (_cacheDirOverride != null) return _cacheDirOverride;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/packs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Cache files are versioned (`<packId>.v<version>.json.gz`): when the
  /// catalog bumps a pack version (e.g. renamed titles in v2), a stale
  /// cached pack is not loaded and the app re-downloads it instead.
  Future<File> _packFile(String packId, int version) async {
    final dir = await _cacheDir();
    return File('${dir.path}/$packId.v$version.json.gz');
  }

  Future<bool> isCached(String packId, {int version = 1}) async =>
      (await _packFile(packId, version)).exists();

  /// Loads a cached pack at exactly [version] into [data].
  /// Returns false if not cached at that version, or corrupt.
  Future<bool> loadCached(
    PrepData data,
    String packId, {
    int version = 1,
  }) async {
    if (data.loadedPackIds.contains(packId)) return true;
    final file = await _packFile(packId, version);
    if (!await file.exists()) return false;
    try {
      final bytes = await file.readAsBytes();
      final json =
          jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
      data.ingestPackJson(json);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Downloads [pack] with progress (0..1), caches it, loads it into [data].
  /// Throws on network/HTTP failure so the UI can report honestly.
  Future<void> download(
    PrepData data,
    PackInfo pack, {
    void Function(double progress)? onProgress,
  }) async {
    final fileName = pack.file.replaceFirst('packs/', '');
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse('$baseUrl$fileName'));
      request.headers.set(HttpHeaders.userAgentHeader, 'AfzalAcademy/1.3.8');
      var response = await request.close();
      if (response.statusCode != 200 && baseUrl != packFallbackBaseUrl) {
        await response.drain<void>();
        response = await (await client.getUrl(
          Uri.parse('$packFallbackBaseUrl$fileName'),
        )).close();
      }
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode} for ${pack.id}');
      }
      final total = response.contentLength;
      final chunks = <int>[];
      var received = 0;
      await for (final chunk in response) {
        chunks.addAll(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call(received / total);
      }
      final file = await _packFile(pack.id, pack.version);
      await file.writeAsBytes(chunks, flush: true);
      final json =
          jsonDecode(utf8.decode(gzip.decode(chunks))) as Map<String, dynamic>;
      data.ingestPackJson(json);
      onProgress?.call(1);
    } finally {
      client.close(force: true);
    }
  }

  /// Fetches a small remote JSON config (pins.json / syllabus.json)
  /// from the packs host and caches it. Returns null on any failure so
  /// the caller keeps its cached/bundled copy (offline fallback).
  Future<Map<String, dynamic>?> fetchRemoteJson(String fileName) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse('$baseUrl$fileName'));
      request.headers.set(HttpHeaders.userAgentHeader, 'AfzalAcademy/1.3.8');
      var response = await request.close();
      if (response.statusCode != 200 && baseUrl != packFallbackBaseUrl) {
        await response.drain<void>();
        response = await (await client.getUrl(
          Uri.parse('$packFallbackBaseUrl$fileName'),
        )).close();
      }
      if (response.statusCode != 200) return null;
      final text = await response.transform(utf8.decoder).join();
      final json = jsonDecode(text) as Map<String, dynamic>;
      final dir = await _cacheDir();
      await File('${dir.path}/$fileName').writeAsString(text, flush: true);
      return json;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Last cached remote JSON config, if any.
  Future<Map<String, dynamic>?> cachedRemoteJson(String fileName) async {
    try {
      final dir = await _cacheDir();
      final file = File('${dir.path}/$fileName');
      if (!await file.exists()) return null;
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Deletes every cached version of [packId] (current + stale).
  Future<void> delete(String packId) async {
    final dir = await _cacheDir();
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      final name = entity.path.split('/').last;
      if (entity is File &&
          (name == '$packId.json.gz' || name.startsWith('$packId.v'))) {
        await entity.delete();
      }
    }
  }
}
