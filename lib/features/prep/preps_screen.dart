import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'syllabus_screen.dart' show syllabusDeptStyle;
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
                    ? c.s.t(
                        'خدمت، پوسٹ یا سال تلاش کریں',
                        'Search service, post or year',
                      )
                    : c.s.searchPapers,
                onChanged: (v) => setState(() => query = v),
              ),
            const SizedBox(height: 14),
            if (tab != 1 && query.trim().isNotEmpty)
              SearchResults(
                controller: c,
                query: query,
                scope: tab == 2 ? SearchScope.byPost : SearchScope.global,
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

  /// By Post (v1.3.2): Popular Positions one-tap chips, small
  /// service filter chips, compact department grid (~8 per screen)
  /// with a distinct icon + colour per department.
  Widget _byPost(PrepController c) {
    const popularKeywords = ['Constable', 'PST', 'Junior Clerk', 'ASI', 'SST'];
    final popular = <(PrepDepartment, PrepPost)>[];
    for (final keyword in popularKeywords) {
      for (final dept in c.data.departments) {
        final post = dept.posts
            .where(
              (p) => p.titleEn.toLowerCase().contains(keyword.toLowerCase()),
            )
            .firstOrNull;
        if (post != null) {
          popular.add((dept, post));
          break;
        }
      }
    }
    final departments = byPostService == null
        ? c.data.departments
        : c.data.departments
              .where(
                (d) => d.posts.any((p) => p.services.contains(byPostService)),
              )
              .toList();
    (IconData, Color) styleFor(String id) => switch (id) {
      'banks' => (Icons.account_balance_outlined, const Color(0xFF14532D)),
      'armed_forces' => (Icons.shield_outlined, const Color(0xFF3F6212)),
      'other' => (Icons.work_outline, PrepColors.teal),
      _ => syllabusDeptStyle(id),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(text: c.s.popularPositions),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (dept, post) in popular)
              ActionChip(
                key: Key('popular-position-${post.id}'),
                avatar: const Icon(
                  Icons.star,
                  size: 15,
                  color: PrepColors.gold,
                ),
                label: Text(
                  post.title(c.s.ur),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: PrepColors.ink,
                  ),
                ),
                backgroundColor: PrepColors.goldSoft,
                side: const BorderSide(color: PrepColors.gold),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PostPage(controller: c, department: dept, post: post),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _smallChip(
                c.s.allSyllabus,
                byPostService == null,
                () => setState(() => byPostService = null),
              ),
              for (final service in c.data.services)
                _smallChip(
                  service,
                  byPostService == service,
                  () => setState(() => byPostService = service),
                ),
            ],
          ),
        ),
        SectionTitle(text: c.s.departments),
        if (departments.isEmpty)
          Text(
            c.s.noResults,
            style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
          ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 78,
          ),
          itemCount: departments.length,
          itemBuilder: (context, i) {
            final dept = departments[i];
            final (icon, color) = styleFor(dept.id);
            return Card(
              key: Key('department-${dept.id}'),
              margin: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        DepartmentScreen(controller: c, department: dept),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 15,
                            backgroundColor: color,
                            child: Icon(icon, size: 16, color: Colors.white),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              c.s.ur ? dept.titleUr : dept.titleEn,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${c.s.positionsCount(dept.posts.length)} · '
                        '${c.s.questionsCount(dept.questionCount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: PrepColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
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
