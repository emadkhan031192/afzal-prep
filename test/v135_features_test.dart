import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('v1.3.5 rebrand: name, icon assets, exact colors', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:label="Afzal Academy"'));
    expect(manifest, contains('com.afzaleservices.prep'.split('.').first));
    final theme = File('lib/features/prep/theme.dart').readAsStringSync();
    for (final hex in [
      '0xFF1C1B2E',
      '0xFF231F20',
      '0xFF5ABF93',
      '0xFFCAA84B',
    ]) {
      expect(theme, contains(hex), reason: hex);
    }
    expect(File('assets/branding/icon-512.png').existsSync(), isTrue);
    expect(File('assets/branding/logo-full.png').existsSync(), isTrue);
    expect(
      File(
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      ).existsSync(),
      isTrue,
    );
    final lib = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => f.readAsStringSync())
        .join();
    expect(lib.contains('Afzal Preps'), isFalse);
    expect(lib, contains('Afzal Academy'));
  });

  test('v1.3.5 syllabus strong dedupe: merged, appearances, no links', () {
    final raw = File('assets/data/syllabus.json').readAsStringSync();
    expect(raw.contains('http://') || raw.contains('https://'), isFalse);
    final payload = jsonDecode(raw) as Map<String, dynamic>;
    final entries = (payload['syllabus'] as List).cast<Map<String, dynamic>>();
    expect(entries.length, (payload['counts'] as Map)['published']);
    final merged = entries.where((e) => (e['mergedCount'] as int? ?? 1) > 1);
    expect(merged.length, greaterThan(50));
    for (final e in merged) {
      expect(
        (e['appearances'] as List).length,
        greaterThan(0),
        reason: e['id'] as String,
      );
    }
    final teaching = entries.where(
      (e) => (e['id'] as String).startsWith('etea-teaching-'),
    );
    expect(teaching.length, 8);
  });
}
