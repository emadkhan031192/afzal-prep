import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data_repository.dart';
import 'models.dart';
import 'pack_manager.dart';
import 'strings.dart';

abstract class PrepStore {
  Future<String?> loadString(String key);
  Future<void> saveString(String key, String value);
  Future<bool?> loadBool(String key);
  Future<void> saveBool(String key, bool value);
  Future<Set<String>> loadStringSet(String key);
  Future<void> saveStringSet(String key, Set<String> value);
}

class SharedPreferencesPrepStore implements PrepStore {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<String?> loadString(String key) async => (await _prefs).getString(key);

  @override
  Future<void> saveString(String key, String value) async =>
      (await _prefs).setString(key, value);

  @override
  Future<bool?> loadBool(String key) async => (await _prefs).getBool(key);

  @override
  Future<void> saveBool(String key, bool value) async =>
      (await _prefs).setBool(key, value);

  @override
  Future<Set<String>> loadStringSet(String key) async {
    final prefs = await _prefs;
    return (prefs.getStringList(key) ?? const <String>[]).toSet();
  }

  @override
  Future<void> saveStringSet(String key, Set<String> value) async {
    final prefs = await _prefs;
    await prefs.setStringList(key, value.toList()..sort());
  }
}

class InMemoryPrepStore implements PrepStore {
  final Map<String, String> strings = {};
  final Map<String, bool> bools = {};
  final Map<String, Set<String>> sets = {};

  @override
  Future<String?> loadString(String key) async => strings[key];

  @override
  Future<void> saveString(String key, String value) async {
    strings[key] = value;
  }

  @override
  Future<bool?> loadBool(String key) async => bools[key];

  @override
  Future<void> saveBool(String key, bool value) async {
    bools[key] = value;
  }

  @override
  Future<Set<String>> loadStringSet(String key) async => {...?sets[key]};

  @override
  Future<void> saveStringSet(String key, Set<String> value) async {
    sets[key] = {...value};
  }
}

enum TextSizeChoice { small, medium, large }

extension TextSizeChoiceX on TextSizeChoice {
  double get scale => switch (this) {
    TextSizeChoice.small => 0.9,
    TextSizeChoice.medium => 1.0,
    TextSizeChoice.large => 1.15,
  };
  // Small is the default (user decision 2026-12-19): more content fits
  // on screen. Medium/large remain selectable in Account settings, and a
  // previously stored choice is always honoured.
  static TextSizeChoice fromStorage(String? value) => switch (value) {
    'medium' => TextSizeChoice.medium,
    'large' => TextSizeChoice.large,
    _ => TextSizeChoice.small,
  };
}

class PrepController extends ChangeNotifier {
  PrepController({
    required this.data,
    required this.store,
    this.language = AppLanguage.english,
    this.textSize = TextSizeChoice.small,
    this.hintsEnabled = true,
    Set<String>? studiedQuestionIds,
    Set<String>? savedQuestionIds,
    Set<String>? savedPaperIds,
    List<WrongAnswer>? wrongAnswers,
    List<ResultRecord>? results,
    this.lastActivity,
    this.testSettings = const TestSettings(),
    this.inProgressTest,
    PackManager? packManager,
    Set<String>? downloadedPackIds,
    Set<String>? activityDays,
  }) : activityDays = activityDays ?? <String>{},
       packManager = packManager ?? PackManager(),
       downloadedPackIds = downloadedPackIds ?? <String>{},
       studiedQuestionIds = studiedQuestionIds ?? <String>{},
       savedQuestionIds = savedQuestionIds ?? <String>{},
       savedPaperIds = savedPaperIds ?? <String>{},
       wrongAnswers = wrongAnswers ?? <WrongAnswer>[],
       results = results ?? <ResultRecord>[];

  // Keys kept from v1 where they still apply (studied/saved/hints) so an
  // upgrade does not lose progress. The old prep_mode key is simply ignored.
  static const studiedKey = 'prep_studied_question_ids';
  static const savedKey = 'prep_saved_question_ids';
  static const savedPapersKey = 'prep_saved_paper_ids';
  static const hintsKey = 'prep_hints_enabled';
  static const languageKey = 'prep_language';
  static const textSizeKey = 'prep_text_size';
  static const wrongKey = 'prep_wrong_answers';
  static const resultsKey = 'prep_results';
  static const lastActivityKey = 'prep_last_activity';
  static const downloadedPacksKey = 'prep_downloaded_pack_ids';
  static const testSettingsKey = 'prep_test_settings';
  static const inProgressTestKey = 'prep_in_progress_test';
  static const activityDaysKey = 'prep_activity_days';

  final PrepData data;
  final PrepStore store;
  AppLanguage language;
  TextSizeChoice textSize;
  bool hintsEnabled;
  final Set<String> studiedQuestionIds;
  final Set<String> savedQuestionIds;
  final Set<String> savedPaperIds;
  final List<WrongAnswer> wrongAnswers;
  final List<ResultRecord> results;
  LastActivity? lastActivity;
  TestSettings testSettings;
  InProgressTest? inProgressTest;
  final PackManager packManager;
  final Set<String> downloadedPackIds;

  /// Local dates (yyyy-mm-dd) with study/test activity, for the streak.
  final Set<String> activityDays;

  S get s => S(language);

  static Future<PrepController> load({
    required PrepData data,
    required PrepStore store,
  }) async {
    List<T> decodeList<T>(
      String? raw,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      if (raw == null || raw.isEmpty) return [];
      try {
        return (jsonDecode(raw) as List<dynamic>)
            .map((e) => fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        return [];
      }
    }

    LastActivity? last;
    final lastRaw = await store.loadString(lastActivityKey);
    if (lastRaw != null && lastRaw.isNotEmpty) {
      try {
        last = LastActivity.fromJson(
          jsonDecode(lastRaw) as Map<String, dynamic>,
        );
      } catch (_) {
        last = null;
      }
    }

    TestSettings settings = const TestSettings();
    final settingsRaw = await store.loadString(testSettingsKey);
    if (settingsRaw != null && settingsRaw.isNotEmpty) {
      try {
        settings = TestSettings.fromJson(
          jsonDecode(settingsRaw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
    InProgressTest? inProgress;
    final inProgressRaw = await store.loadString(inProgressTestKey);
    if (inProgressRaw != null && inProgressRaw.isNotEmpty) {
      try {
        inProgress = InProgressTest.fromJson(
          jsonDecode(inProgressRaw) as Map<String, dynamic>,
        );
        if (inProgress.questions.isEmpty) inProgress = null;
      } catch (_) {
        inProgress = null;
      }
    }

    // Taxonomy v3 may rename IDs; migrate saved papers / continue item
    // through catalog idMigration so progress is not lost.
    final rawSavedPapers = await store.loadStringSet(savedPapersKey);
    final savedPapers = rawSavedPapers.map(data.migrateId).toSet();
    if (savedPapers.length != rawSavedPapers.length ||
        !savedPapers.containsAll(rawSavedPapers)) {
      await store.saveStringSet(savedPapersKey, savedPapers);
    }
    if (last != null && data.migrateId(last.id) != last.id) {
      last = LastActivity(
        kind: last.kind,
        id: data.migrateId(last.id),
        title: last.title,
        done: last.done,
        total: last.total,
      );
      await store.saveString(lastActivityKey, jsonEncode(last.toJson()));
    }

    return PrepController(
      data: data,
      store: store,
      language: AppLanguageX.fromStorage(await store.loadString(languageKey)),
      textSize: TextSizeChoiceX.fromStorage(
        await store.loadString(textSizeKey),
      ),
      hintsEnabled: await store.loadBool(hintsKey) ?? true,
      studiedQuestionIds: await store.loadStringSet(studiedKey),
      savedQuestionIds: await store.loadStringSet(savedKey),
      savedPaperIds: savedPapers,
      wrongAnswers: decodeList(
        await store.loadString(wrongKey),
        WrongAnswer.fromJson,
      ),
      results: decodeList(
        await store.loadString(resultsKey),
        ResultRecord.fromJson,
      ),
      lastActivity: last,
      testSettings: settings,
      inProgressTest: inProgress,
      downloadedPackIds: await store.loadStringSet(downloadedPacksKey),
      activityDays: await store.loadStringSet(activityDaysKey),
    );
  }

  Future<void> setLanguage(AppLanguage value) async {
    if (language == value) return;
    language = value;
    notifyListeners();
    await store.saveString(languageKey, value.storageValue);
  }

  Future<void> setTextSize(TextSizeChoice value) async {
    if (textSize == value) return;
    textSize = value;
    notifyListeners();
    await store.saveString(textSizeKey, value.name);
  }

  Future<void> setHintsEnabled(bool value) async {
    if (hintsEnabled == value) return;
    hintsEnabled = value;
    notifyListeners();
    await store.saveBool(hintsKey, value);
  }

  Future<void> setTestSettings(TestSettings value) async {
    testSettings = value;
    notifyListeners();
    await store.saveString(testSettingsKey, jsonEncode(value.toJson()));
  }

  Future<void> saveInProgressTest(InProgressTest value) async {
    inProgressTest = value;
    notifyListeners();
    await store.saveString(inProgressTestKey, jsonEncode(value.toJson()));
  }

  Future<void> clearInProgressTest() async {
    if (inProgressTest == null) return;
    inProgressTest = null;
    notifyListeners();
    await store.saveString(inProgressTestKey, '');
  }

  Future<void> markStudied(Iterable<String> questionIds) async {
    final before = studiedQuestionIds.length;
    studiedQuestionIds.addAll(questionIds);
    await _touchActivityDay();
    if (studiedQuestionIds.length == before) return;
    notifyListeners();
    await store.saveStringSet(studiedKey, studiedQuestionIds);
  }

  Future<void> _touchActivityDay() async {
    final now = DateTime.now();
    final key =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    if (activityDays.add(key)) {
      await store.saveStringSet(activityDaysKey, activityDays);
    }
  }

  /// Consecutive activity days ending today (or yesterday, so the
  /// streak does not read 0 before today's first study).
  int get streakDays {
    String keyOf(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    final days = {...activityDays};
    for (final r in results) {
      days.add(keyOf(DateTime.fromMillisecondsSinceEpoch(r.atMillis)));
    }
    var cursor = DateTime.now();
    if (!days.contains(keyOf(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(keyOf(cursor))) return 0;
    }
    var streak = 0;
    while (days.contains(keyOf(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Overall accuracy across recorded results (0 when none).
  double get accuracy {
    var correct = 0;
    var total = 0;
    for (final r in results) {
      correct += r.correct;
      total += r.total;
    }
    return total == 0 ? 0 : correct / total;
  }

  /// Topics with the most collected wrong answers (loaded questions
  /// only; honest about what is on the device).
  List<(TopicRef, int)> get weakTopics {
    final counts = <String, int>{};
    for (final w in wrongAnswers) {
      final q = data.questionById[w.questionId];
      if (q == null || q.topicId.isEmpty) continue;
      counts[q.topicId] = (counts[q.topicId] ?? 0) + 1;
    }
    final refs = <(TopicRef, int)>[];
    for (final entry in counts.entries) {
      final ref = data.topicRefById(entry.key);
      if (ref != null) refs.add((ref, entry.value));
    }
    refs.sort((a, b) => b.$2.compareTo(a.$2));
    return refs.take(8).toList(growable: false);
  }

  /// Apply previously cached pins/syllabus only. No network access:
  /// launch must not contact the packs host (privacy policy).
  Future<void> loadCachedRemoteConfig() async {
    for (final file in ['pins.json', 'syllabus.json']) {
      final cached = await packManager.cachedRemoteJson(file);
      if (cached != null) _applyRemoteConfig(file, cached);
    }
    notifyListeners();
  }

  /// Refresh pins + syllabus from the packs host. Only call from an
  /// explicit user action (e.g. content-pack download), never launch.
  Future<void> refreshRemoteConfig() async {
    await loadCachedRemoteConfig();
    for (final file in ['pins.json', 'syllabus.json']) {
      final remote = await packManager.fetchRemoteJson(file);
      if (remote != null) {
        _applyRemoteConfig(file, remote);
        notifyListeners();
      }
    }
  }

  void _applyRemoteConfig(String file, Map<String, dynamic> json) {
    try {
      if (file == 'pins.json') {
        data.pins = PinsConfig.fromJson(json);
      } else {
        final entries = PrepDataRepository.parseSyllabusJson(jsonEncode(json));
        if (entries.isNotEmpty) data.syllabus = entries;
      }
    } catch (_) {}
  }

  Future<void> toggleSaved(String questionId) async {
    if (!savedQuestionIds.remove(questionId)) {
      savedQuestionIds.add(questionId);
    }
    notifyListeners();
    await store.saveStringSet(savedKey, savedQuestionIds);
  }

  bool isSaved(String questionId) => savedQuestionIds.contains(questionId);

  Future<void> toggleSavedPaper(String paperId) async {
    if (!savedPaperIds.remove(paperId)) {
      savedPaperIds.add(paperId);
    }
    notifyListeners();
    await store.saveStringSet(savedPapersKey, savedPaperIds);
  }

  bool isPaperSaved(String paperId) => savedPaperIds.contains(paperId);

  /// Records answers from a finished test/practice: wrong answers collect
  /// (latest attempt wins), correct answers clear a previous wrong entry.
  Future<void> recordAnswers({
    required List<PrepQuestion> questions,
    required Map<int, int> answers,
    required String sourceLabel,
  }) async {
    for (var i = 0; i < questions.length; i++) {
      final chosen = answers[i];
      if (chosen == null) continue;
      final q = questions[i];
      wrongAnswers.removeWhere((w) => w.questionId == q.id);
      if (chosen != q.correctIndex) {
        wrongAnswers.insert(
          0,
          WrongAnswer(
            questionId: q.id,
            chosenIndex: chosen,
            sourceLabel: sourceLabel,
          ),
        );
      }
    }
    notifyListeners();
    await store.saveString(
      wrongKey,
      jsonEncode(wrongAnswers.map((w) => w.toJson()).toList()),
    );
  }

  Future<void> recordResult(ResultRecord record) async {
    results.insert(0, record);
    await _touchActivityDay();
    if (results.length > 20) results.removeRange(20, results.length);
    notifyListeners();
    await store.saveString(
      resultsKey,
      jsonEncode(results.map((r) => r.toJson()).toList()),
    );
  }

  Future<void> setLastActivity(LastActivity activity) async {
    lastActivity = activity;
    notifyListeners();
    await store.saveString(lastActivityKey, jsonEncode(activity.toJson()));
  }

  int studiedCountForTopic(PrepTopic topic) {
    if (topic.questionIds.isNotEmpty) {
      return topic.questionIds.where(studiedQuestionIds.contains).length;
    }
    final ids = <String>{};
    void collect(PrepTopic t) {
      ids.addAll(t.questionIds);
      for (final child in t.subtopics) {
        collect(child);
      }
    }

    collect(topic);
    return ids.where(studiedQuestionIds.contains).length;
  }

  double progressForTopic(PrepTopic topic) {
    if (topic.questionCount == 0) return 0;
    return studiedCountForTopic(topic) / topic.questionCount;
  }

  bool isPackDownloaded(String packId) =>
      downloadedPackIds.contains(packId) || data.loadedPackIds.contains(packId);

  /// Ensures a pack's questions are in memory: cached file first, then
  /// download with progress. Returns false on failure (offline etc).
  Future<bool> ensurePack(
    String packId, {
    void Function(double progress)? onProgress,
  }) async {
    if (data.loadedPackIds.contains(packId)) return true;
    final pack = data.packById[packId];
    if (pack == null) return false;
    if (await packManager.loadCached(data, packId, version: pack.version)) {
      downloadedPackIds.add(packId);
      notifyListeners();
      return true;
    }
    try {
      await packManager.download(data, pack, onProgress: onProgress);
    } catch (_) {
      return false;
    }
    downloadedPackIds.add(packId);
    notifyListeners();
    await store.saveStringSet(downloadedPacksKey, downloadedPackIds);
    // User explicitly downloaded content, so refreshing the small
    // pins/syllabus config now matches the privacy policy.
    refreshRemoteConfig();
    return true;
  }

  Future<void> deletePack(String packId) async {
    await packManager.delete(packId);
    downloadedPackIds.remove(packId);
    data.loadedPackIds.remove(packId);
    notifyListeners();
    await store.saveStringSet(downloadedPacksKey, downloadedPackIds);
  }

  /// Loads every previously downloaded pack from cache (startup).
  /// A pack cached at an older version than the catalog's is stale
  /// (e.g. pre-rename v1): it is not loaded, and is marked not
  /// downloaded so the UI offers a fresh download of the new version.
  Future<void> restoreDownloadedPacks() async {
    var changed = false;
    for (final packId in downloadedPackIds.toList()) {
      final pack = data.packById[packId];
      final ok =
          pack != null &&
          await packManager.loadCached(data, packId, version: pack.version);
      if (!ok) {
        downloadedPackIds.remove(packId);
        changed = true;
      }
    }
    if (changed) {
      await store.saveStringSet(downloadedPacksKey, downloadedPackIds);
    }
    notifyListeners();
  }

  int studiedCountForPaper(PrepPaper paper) {
    return paper.questionIds.where(studiedQuestionIds.contains).length;
  }
}
