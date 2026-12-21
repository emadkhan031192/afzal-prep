import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Single config point for pack hosting. Interim host is GitHub Pages;
/// switching to Cloudflare R2 later is this one line.
const String packBaseUrl = 'https://emadkhan031192.github.io/afzal-prep/packs/';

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

  Future<File> _packFile(String packId) async {
    final dir = await _cacheDir();
    return File('${dir.path}/$packId.json.gz');
  }

  Future<bool> isCached(String packId) async =>
      (await _packFile(packId)).exists();

  /// Loads a cached pack into [data]. Returns false if not cached/corrupt.
  Future<bool> loadCached(PrepData data, String packId) async {
    if (data.loadedPackIds.contains(packId)) return true;
    final file = await _packFile(packId);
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
    final url = Uri.parse('$baseUrl${pack.file.replaceFirst('packs/', '')}');
    final client = HttpClient();
    try {
      final request = await client.getUrl(url);
      final response = await request.close();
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
      final file = await _packFile(pack.id);
      await file.writeAsBytes(chunks, flush: true);
      final json =
          jsonDecode(utf8.decode(gzip.decode(chunks))) as Map<String, dynamic>;
      data.ingestPackJson(json);
      onProgress?.call(1);
    } finally {
      client.close(force: true);
    }
  }

  Future<void> delete(String packId) async {
    final file = await _packFile(packId);
    if (await file.exists()) await file.delete();
  }
}
