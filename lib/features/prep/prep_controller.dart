import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

abstract class PrepStore {
  Future<PrepMode?> loadMode();
  Future<void> saveMode(PrepMode mode);
  Future<bool?> loadHintsEnabled();
  Future<void> saveHintsEnabled(bool value);
  Future<Set<String>> loadStringSet(String key);
  Future<void> saveStringSet(String key, Set<String> value);
}

class SharedPreferencesPrepStore implements PrepStore {
  static const _modeKey = 'prep_mode';
  static const _hintsKey = 'prep_hints_enabled';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<PrepMode?> loadMode() async {
    final prefs = await _prefs;
    return PrepModeLabel.fromStorage(prefs.getString(_modeKey));
  }

  @override
  Future<void> saveMode(PrepMode mode) async {
    final prefs = await _prefs;
    await prefs.setString(_modeKey, mode.storageValue);
  }

  @override
  Future<bool?> loadHintsEnabled() async {
    final prefs = await _prefs;
    return prefs.getBool(_hintsKey);
  }

  @override
  Future<void> saveHintsEnabled(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_hintsKey, value);
  }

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
  PrepMode? mode;
  bool? hintsEnabled;
  final Map<String, Set<String>> sets = {};

  @override
  Future<PrepMode?> loadMode() async => mode;

  @override
  Future<void> saveMode(PrepMode mode) async {
    this.mode = mode;
  }

  @override
  Future<bool?> loadHintsEnabled() async => hintsEnabled;

  @override
  Future<void> saveHintsEnabled(bool value) async {
    hintsEnabled = value;
  }

  @override
  Future<Set<String>> loadStringSet(String key) async => {...?sets[key]};

  @override
  Future<void> saveStringSet(String key, Set<String> value) async {
    sets[key] = {...value};
  }
}

class PrepController extends ChangeNotifier {
  PrepController({
    required this.data,
    required this.store,
    this.mode,
    this.hintsEnabled = true,
    Set<String>? studiedQuestionIds,
    Set<String>? savedQuestionIds,
  }) : studiedQuestionIds = studiedQuestionIds ?? <String>{},
       savedQuestionIds = savedQuestionIds ?? <String>{};

  static const studiedKey = 'prep_studied_question_ids';
  static const savedKey = 'prep_saved_question_ids';

  final PrepData data;
  final PrepStore store;
  PrepMode? mode;
  bool hintsEnabled;
  final Set<String> studiedQuestionIds;
  final Set<String> savedQuestionIds;

  bool get isAssessment => mode == PrepMode.assessment;
  bool get isPreparation => mode == PrepMode.preparation;

  static Future<PrepController> load({
    required PrepData data,
    required PrepStore store,
  }) async {
    return PrepController(
      data: data,
      store: store,
      mode: await store.loadMode(),
      hintsEnabled: await store.loadHintsEnabled() ?? true,
      studiedQuestionIds: await store.loadStringSet(studiedKey),
      savedQuestionIds: await store.loadStringSet(savedKey),
    );
  }

  Future<void> setMode(PrepMode value) async {
    if (mode == value) return;
    mode = value;
    notifyListeners();
    await store.saveMode(value);
  }

  Future<void> setHintsEnabled(bool value) async {
    if (hintsEnabled == value) return;
    hintsEnabled = value;
    notifyListeners();
    await store.saveHintsEnabled(value);
  }

  Future<void> markStudied(Iterable<String> questionIds) async {
    final before = studiedQuestionIds.length;
    studiedQuestionIds.addAll(questionIds);
    if (studiedQuestionIds.length == before) return;
    notifyListeners();
    await store.saveStringSet(studiedKey, studiedQuestionIds);
  }

  Future<void> toggleSaved(String questionId) async {
    if (!savedQuestionIds.remove(questionId)) {
      savedQuestionIds.add(questionId);
    }
    notifyListeners();
    await store.saveStringSet(savedKey, savedQuestionIds);
  }

  bool isSaved(String questionId) => savedQuestionIds.contains(questionId);

  int studiedCountForTopic(PrepTopic topic) {
    return topic.questionIds.where(studiedQuestionIds.contains).length;
  }

  double progressForTopic(PrepTopic topic) {
    if (topic.questionIds.isEmpty) return 0;
    return studiedCountForTopic(topic) / topic.questionIds.length;
  }

  int studiedCountForPaper(PrepPaper paper) {
    return paper.questionIds.where(studiedQuestionIds.contains).length;
  }
}
