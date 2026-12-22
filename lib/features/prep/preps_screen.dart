import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'syllabus_screen.dart';
import 'prep_controller.dart';
import 'tabs_screens.dart';
import 'test_engine.dart';
import 'theme.dart';
import 'widgets.dart';

/// تیاری tab: موضوع · موضوعات · پوسٹ · پرانے پرچے (fourth Topics section
/// added 2026-12-21; By Post is department-based).
class PrepsTab extends StatefulWidget {
  const PrepsTab({super.key, required this.controller, this.initialTab = 0});
  final PrepController controller;

  /// 0 subject, 1 topics, 2 by post, 3 past papers.
  final int initialTab;

  @override
  State<PrepsTab> createState() => _PrepsTabState();
}

class _PrepsTabState extends State<PrepsTab> {
  late int tab = widget.initialTab;
  String query = '';
  String topicQuery = '';
  String topicGroup = 'all';
  String topicSort = 'more';
  String? byPostService;
  String? byPostDepartmentId;
  int byPostVisible = 30;
  int practiceVisible = 20;
  int? ppYear;
  String? ppService;
  String? ppDepartmentId;
  int ppVisible = 30;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(controller: c, title: c.s.preps),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            SampleBanner(controller: c),
            const SizedBox(height: 12),
            // "Test preps / تیاری" bar from the designs.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: PrepColors.navyBright,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  const Text(
                    'Test preps',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Expanded(
                    child: Divider(
                      color: Colors.white38,
                      indent: 12,
                      endIndent: 12,
                    ),
                  ),
                  Text(
                    c.s.preps,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _tabButton(c.s.subjectTab, 0, const Color(0xFFC0392B)),
                const SizedBox(width: 6),
                _tabButton(c.s.topicsTab, 1, PrepColors.teal),
                const SizedBox(width: 6),
                _tabButton(c.s.byPostTab, 2, PrepColors.navy),
                const SizedBox(width: 6),
                _tabButton(c.s.pastPapersTab, 3, PrepColors.greenBright),
              ],
            ),
            const SizedBox(height: 12),
            if (tab != 1)
              SearchField(
                hint: tab == 2
                    ? c.s.t('پوسٹ تلاش کریں', 'Search positions')
                    : c.s.searchPapers,
                onChanged: (v) => setState(() => query = v),
              ),
            const SizedBox(height: 14),
            if (tab != 1 && tab != 2 && query.trim().isNotEmpty)
              SearchResults(
                controller: c,
                query: query,
                scope: SearchScope.global,
              )
            else if (tab == 0)
              _subjectGrid(c)
            else if (tab == 1)
              _topicsTab(c)
            else if (tab == 2)
              _byPost(c)
            else
              _pastPapers(c),
            const SizedBox(height: 14),
            _mockBanner(c),
          ],
        );
      },
    );
  }

  Widget _tabButton(String label, int index, Color color) {
    final selected = tab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => tab = index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? color : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color, width: 1.4),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: selected ? Colors.white : color,
            ),
          ),
        ),
      ),
    );
  }

  /// Own categories grouped General / Medical / More. Empty
  /// categories never reach the catalog, so nothing empty shows.
  Widget _subjectGrid(PrepController c) {
    final sections = <(String, String)>[
      ('general', c.s.generalCategories),
      ('medical', c.s.medicalCategories),
      ('suggested', c.s.suggestedCategories),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (section, label) in sections)
          if (c.data.subjects.any((s) => s.section == section)) ...[
            SectionTitle(text: label),
            _categoryRows(
              c,
              c.data.subjects.where((s) => s.section == section).toList(),
            ),
          ],
      ],
    );
  }

  Widget _categoryRows(PrepController c, List<PrepSubject> subjects) {
    return Column(
      children: [
        for (var row = 0; row * 3 < subjects.length; row++) ...[
          Row(
            children: [
              for (var col = 0; col < 3; col++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: col == 0 ? 0 : 8),
                    child: row * 3 + col < subjects.length
                        ? _subjectTile(c, subjects[row * 3 + col])
                        : const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _subjectTile(PrepController c, PrepSubject subject) {
    final color = colorFromHex(subject.colorHex);
    return InkWell(
      key: Key('category-${subject.id}'),
      onTap: () => openSubject(context, c, subject),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 96,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              subject.code,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              c.s.subjectName(subject),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              c.s.questionsCount(subject.questionCount),
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }

  /// Past Papers (v1.3.2): no big service tiles. Filter chips
  /// Year/Service/Department, papers grouped by year newest first,
  /// compact cards with Study/Test. Find a paper kept.
  Widget _pastPapers(PrepController c) {
    final years = c.data.datedPapers.map((p) => p.year!).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final filtered =
        c.data.papers.where((p) {
          if (ppYear != null && p.year != ppYear) return false;
          if (ppService != null && p.service != ppService) return false;
          if (ppDepartmentId != null && p.departmentId != ppDepartmentId) {
            return false;
          }
          return true;
        }).toList()..sort((a, b) {
          final byDate = (b.dateValue ?? DateTime(b.year ?? 0)).compareTo(
            a.dateValue ?? DateTime(a.year ?? 0),
          );
          return byDate != 0
              ? byDate
              : b.questionCount.compareTo(a.questionCount);
        });
    final visible = filtered.take(ppVisible).toList();
    final groups = <int?>[];
    for (final p in visible) {
      if (!groups.contains(p.year)) groups.add(p.year);
    }
    Widget chipRow<T>(
      String label,
      List<T> options,
      T? selected,
      String Function(T) display,
      ValueChanged<T?> onChanged,
    ) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6, top: 7),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _smallChip(
                c.s.allSyllabus,
                selected == null,
                () => onChanged(null),
              ),
              for (final option in options)
                _smallChip(
                  display(option),
                  selected == option,
                  () => onChanged(option),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chipRow<int>(
          c.s.year,
          years,
          ppYear,
          (y) => '$y',
          (v) => setState(() {
            ppYear = v;
            ppVisible = 30;
          }),
        ),
        chipRow<String>(
          c.s.service,
          c.data.services,
          ppService,
          (v) => v,
          (v) => setState(() {
            ppService = v;
            ppVisible = 30;
          }),
        ),
        chipRow<String>(
          c.s.department,
          c.data.departments.map((d) => d.id).toList(),
          ppDepartmentId,
          (id) {
            final d = c.data.departmentById(id);
            return d == null ? id : (c.s.ur ? d.titleUr : d.titleEn);
          },
          (v) => setState(() {
            ppDepartmentId = v;
            ppVisible = 30;
          }),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 38),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PaperFinderScreen(controller: c)),
          ),
          icon: const Icon(Icons.search, size: 17),
          label: Text(c.s.findPaper, style: const TextStyle(fontSize: 12.5)),
        ),
        const SizedBox(height: 4),
        Text(
          c.s.papersCount(filtered.length),
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: PrepColors.muted,
          ),
        ),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: EmptyState(icon: Icons.search_off, title: c.s.noResults),
          ),
        for (final year in groups) ...[
          SectionTitle(text: year == null ? c.s.questionSet : '$year'),
          for (final paper in visible.where((p) => p.year == year))
            PaperRow(controller: c, paper: paper, showActions: true),
        ],
        if (filtered.length > ppVisible)
          OutlinedButton(
            onPressed: () => setState(() => ppVisible += 30),
            child: Text(c.s.showMore20),
          ),
      ],
    );
  }

  Widget _smallChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : PrepColors.ink,
          ),
        ),
        selected: selected,
        selectedColor: PrepColors.greenBright,
        backgroundColor: Colors.white,
        side: const BorderSide(color: PrepColors.border),
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        onSelected: (_) => onTap(),
      ),
    );
  }

  /// Topics tab: search box, filter chips, sort, ⭐ Popular Topics
  /// first, then group headings with topic cards.
  Widget _topicsTab(PrepController c) {
    final groups = <(String, String)>[
      ('all', c.s.filterAll),
      ('pakistan', 'Pakistan'),
      ('islamic', 'Islamic'),
      ('english', 'English'),
      ('science', 'Science'),
      ('maths_iq', 'Maths & IQ'),
      ('computer', 'Computer'),
      ('medical', 'Medical'),
      ('world', 'World'),
      ('urdu', 'Urdu'),
    ];
    final q = topicQuery.trim().toLowerCase();
    bool matches(TopicRef r) =>
        (topicGroup == 'all' || r.topic.group == topicGroup) &&
        (q.isEmpty ||
            r.topic.titleEn.toLowerCase().contains(q) ||
            r.topic.titleUr.contains(topicQuery.trim()) ||
            r.subject.nameEn.toLowerCase().contains(q));
    int compare(TopicRef a, TopicRef b) => topicSort == 'az'
        ? a.topic.titleEn.compareTo(b.topic.titleEn)
        : b.topic.questionCount.compareTo(a.topic.questionCount);
    final all = c.data.allTopics.where(matches).toList()..sort(compare);
    final popular = all.where((r) => r.topic.popular).toList();
    final rest = all.where((r) => !r.topic.popular).toList();
    final groupLabels = {for (final (v, l) in groups) v: l};
    final restGroups = <String>[];
    for (final r in rest) {
      if (!restGroups.contains(r.topic.group)) restGroups.add(r.topic.group);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          key: const Key('topics-search'),
          hint: c.s.searchTopicsHint,
          onChanged: (v) => setState(() => topicQuery = v),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (value, label) in groups)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('topic-filter-$value'),
                    label: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: topicGroup == value
                            ? Colors.white
                            : PrepColors.ink,
                      ),
                    ),
                    selected: topicGroup == value,
                    selectedColor: PrepColors.teal,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: PrepColors.border),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => topicGroup = value),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              c.s.t('ترتیب:', 'Sort:'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              key: const Key('topic-sort-more'),
              label: Text(
                c.s.sortMoreQuestions,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: topicSort == 'more' ? Colors.white : PrepColors.ink,
                ),
              ),
              selected: topicSort == 'more',
              selectedColor: PrepColors.greenBright,
              backgroundColor: Colors.white,
              side: const BorderSide(color: PrepColors.border),
              showCheckmark: false,
              onSelected: (_) => setState(() => topicSort = 'more'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              key: const Key('topic-sort-az'),
              label: Text(
                c.s.sortAZ,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: topicSort == 'az' ? Colors.white : PrepColors.ink,
                ),
              ),
              selected: topicSort == 'az',
              selectedColor: PrepColors.greenBright,
              backgroundColor: Colors.white,
              side: const BorderSide(color: PrepColors.border),
              showCheckmark: false,
              onSelected: (_) => setState(() => topicSort = 'az'),
            ),
          ],
        ),
        if (all.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: EmptyState(icon: Icons.search_off, title: c.s.noResults),
          ),
        if (popular.isNotEmpty) ...[
          SectionTitle(text: c.s.popularStar),
          for (final ref in popular) TopicCard(controller: c, ref: ref),
        ],
        for (final group in restGroups) ...[
          SectionTitle(text: groupLabels[group] ?? group),
          for (final ref in rest.where((r) => r.topic.group == group))
            TopicCard(controller: c, ref: ref),
        ],
      ],
    );
  }

  /// By Post (v1.3.3): positions list popular -> less popular.
  /// Departments are FILTER chips, not a grid. Practice entries are
  /// a separate section below, never mixed with positions.
  Widget _byPost(PrepController c) {
    const boostKeywords = [
      'constable', 'pst', 'junior clerk', 'asi', 'sst', 'ct ', 'patwari',
      'lecturer', 'assistant sub inspector', 'sub inspector', 'steno',
      'computer operator', 'nurse', 'teacher', 'clerk', 'assistant',
    ];
    double popularity(PrepPost post) {
      final title = post.titleEn.toLowerCase();
      var boost = 0.0;
      for (var i = 0; i < boostKeywords.length; i++) {
        if (title.contains(boostKeywords[i])) {
          boost = (boostKeywords.length - i) * 100000.0;
          break;
        }
      }
      return boost + post.papersAndSets * 1000 + post.questionCount;
    }

    final q = query.trim().toLowerCase();
    final positions = <(PrepDepartment, PrepPost)>[
      for (final dept in c.data.departments)
        for (final post in dept.posts)
          if ((byPostDepartmentId == null || dept.id == byPostDepartmentId) &&
              (byPostService == null || post.services.contains(byPostService)) &&
              (q.isEmpty ||
                  post.titleEn.toLowerCase().contains(q) ||
                  (post.titleUr ?? '').contains(query.trim()) ||
                  dept.titleEn.toLowerCase().contains(q)))
            (dept, post),
    ]..sort((a, b) => popularity(b.$2).compareTo(popularity(a.$2)));
    final visible = positions.take(byPostVisible).toList();
    final practice = <PrepPaper>[
      for (final dept in c.data.departments)
        if (byPostDepartmentId == null || dept.id == byPostDepartmentId)
          ...dept.practiceSets.where(
            (paper) =>
                (byPostService == null || paper.service == byPostService) &&
                (q.isEmpty || paper.title.toLowerCase().contains(q)),
          ),
    ];
    Widget chipRow(String label, List<Widget> chips) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 7),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                ...chips,
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chipRow(c.s.department, [
          _smallChip(
            c.s.allSyllabus,
            byPostDepartmentId == null,
            () => setState(() {
              byPostDepartmentId = null;
              byPostVisible = 30;
              practiceVisible = 20;
            }),
          ),
          for (final dept in c.data.departments)
            _smallChip(
              c.s.ur ? dept.titleUr : dept.titleEn,
              byPostDepartmentId == dept.id,
              () => setState(() {
                byPostDepartmentId = dept.id;
                byPostVisible = 30;
                practiceVisible = 20;
              }),
            ),
        ]),
        chipRow(c.s.service, [
          _smallChip(
            c.s.allSyllabus,
            byPostService == null,
            () => setState(() {
              byPostService = null;
              byPostVisible = 30;
              practiceVisible = 20;
            }),
          ),
          for (final service in c.data.services)
            _smallChip(
              service,
              byPostService == service,
              () => setState(() {
                byPostService = service;
                byPostVisible = 30;
                practiceVisible = 20;
              }),
            ),
        ]),
        SectionTitle(
          text: '${c.s.positionsLabel} · ${positions.length}',
        ),
        if (positions.isEmpty)
          Text(
            c.s.noResults,
            style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
          ),
        for (final (dept, post) in visible)
          Card(
            key: Key('position-${post.id}'),
            margin: const EdgeInsets.only(bottom: 7),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      PostPage(controller: c, department: dept, post: post),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.title(c.s.ur),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              height: 1.25,
                            ),
                          ),
                          Text(
                            '${c.s.ur ? dept.titleUr : dept.titleEn} · '
                            '${c.s.papersSetsCount(post.papersAndSets)} · '
                            '${c.s.questionsCount(post.questionCount)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: PrepColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      key: Key('position-syllabus-${post.id}'),
                      style: TextButton.styleFrom(
                        foregroundColor: PrepColors.navy,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SyllabusScreen(
                            controller: c,
                            postFilter: post.titleEn,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.description_outlined, size: 15),
                      label: Text(
                        c.s.syllabus,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_left, size: 18),
                  ],
                ),
              ),
            ),
          ),
        if (positions.length > byPostVisible)
          OutlinedButton(
            onPressed: () => setState(() => byPostVisible += 30),
            child: Text(c.s.showMore20),
          ),
        if (practice.isNotEmpty) ...[
          SectionTitle(text: '${c.s.practiceEntries} · ${practice.length}'),
          for (final paper in practice.take(practiceVisible))
            PaperRow(controller: c, paper: paper, showActions: true),
          if (practice.length > practiceVisible)
            OutlinedButton(
              onPressed: () => setState(() => practiceVisible += 20),
              child: Text(c.s.showMore20),
            ),
        ],
      ],
    );
  }

  Widget _mockBanner(PrepController c) {
    final daily = dailyMockQuestions(c.data, DateTime.now());
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PrepColors.green,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.s.dailyMock,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  c.s.mockSub(daily.length, 25),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PrepColors.gold,
              foregroundColor: PrepColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 30),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            onPressed: () => showMethodChooser(
              context,
              c,
              title: c.s.dailyMock,
              questions: daily,
              sourceType: ContentSourceType.dailyMock,
            ),
            child: Text(c.s.start),
          ),
        ],
      ),
    );
  }
}
