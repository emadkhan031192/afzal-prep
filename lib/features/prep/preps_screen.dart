import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'practice_screen.dart';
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

  Widget _pastPapers(PrepController c) {
    // Service cards grid with real counts (design p4), then shelves.
    const preferred = [
      'ETEA',
      'KPPSC',
      'FPSC',
      'PPSC',
      'NTS',
      'SPSC',
      'BPSC',
      'PTS',
    ];
    final present = c.data.services.toSet();
    final allServices = [
      for (final s in preferred)
        if (present.contains(s)) s,
      for (final s in c.data.services)
        if (!preferred.contains(s)) s,
    ];
    final counts = <String, int>{};
    for (final p in c.data.papers) {
      counts[p.service] = (counts[p.service] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
          ),
          itemCount: allServices.length,
          itemBuilder: (context, i) {
            final service = allServices[i];
            final count = counts[service] ?? 0;
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        FilteredPapersScreen(controller: c, service: service),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: PrepColors.teal,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        service,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      service,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      c.s.papersCount(count),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PrepColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PaperFinderScreen(controller: c)),
          ),
          icon: const Icon(Icons.search, size: 18),
          label: Text(c.s.findPaper),
        ),
        // Shelves: dated papers by service with year cards (design p7).
        for (final service
            in c.data.datedPapers.map((p) => p.service).toSet()) ...[
          SectionTitle(
            text: service,
            trailing: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      FilteredPapersScreen(controller: c, service: service),
                ),
              ),
              child: Text(c.s.seeAll, style: const TextStyle(fontSize: 12)),
            ),
          ),
          Row(
            children: [
              for (final paper
                  in (c.data.datedPapers
                          .where((p) => p.service == service)
                          .toList()
                        ..sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0)))
                      .take(3))
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: InkWell(
                      onTap: () => openPaper(context, c, paper),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: PrepColors.creamDark.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${paper.year}',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              paper.post,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              c.s.questionsCount(paper.questionCount),
                              style: const TextStyle(
                                fontSize: 11,
                                color: PrepColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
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

  Widget _byPost(PrepController c) {
    final services = c.data.services;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final service in services)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ActionChip(
                    label: Text(
                      service,
                      style: const TextStyle(
                        color: PrepColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: PrepColors.border),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FilteredPapersScreen(
                          controller: c,
                          service: service,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SectionTitle(text: c.s.departments),
        for (final dept in c.data.departments)
          Card(
            key: Key('department-${dept.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: PrepColors.navy,
                child: Icon(
                  Icons.apartment_outlined,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              title: Text(
                c.s.ur ? dept.titleUr : dept.titleEn,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              subtitle: Text(
                '${dept.posts.length} ${c.s.post} · '
                '${c.s.questionsCount(dept.questionCount)}',
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      DepartmentScreen(controller: c, department: dept),
                ),
              ),
            ),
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
