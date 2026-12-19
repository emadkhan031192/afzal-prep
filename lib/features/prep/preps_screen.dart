import 'package:flutter/material.dart';

import 'calculators_screen.dart';
import 'content_screens.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'syllabus_screen.dart';
import 'test_engine.dart';
import 'theme.dart';
import 'widgets.dart';

/// تیاری tab: Test preps bar with موضوع · پرانے پرچے · پوسٹ (designs p2–p4, p7).
class PrepsTab extends StatefulWidget {
  const PrepsTab({super.key, required this.controller, this.initialTab = 0});
  final PrepController controller;

  /// 0 subject, 1 past papers, 2 by post.
  final int initialTab;

  @override
  State<PrepsTab> createState() => _PrepsTabState();
}

class _PrepsTabState extends State<PrepsTab> {
  late int tab = widget.initialTab;
  String query = '';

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
                const SizedBox(width: 8),
                _tabButton(c.s.pastPapersTab, 1, PrepColors.greenBright),
                const SizedBox(width: 8),
                _tabButton(c.s.byPostTab, 2, PrepColors.navy),
              ],
            ),
            const SizedBox(height: 12),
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
            if (query.trim().isNotEmpty)
              SearchResults(controller: c, query: query)
            else if (tab == 0)
              _subjectGrid(c)
            else if (tab == 1)
              _pastPapers(c)
            else
              _byPost(c),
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

  Widget _subjectGrid(PrepController c) {
    final subjects = c.data.subjects;
    return Column(
      children: [
        for (var row = 0; row * 3 < subjects.length; row++) ...[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              c.s.seeAll,
              style: const TextStyle(fontSize: 11, color: PrepColors.muted),
            ),
          ),
          const SizedBox(height: 4),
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
    final isGold = subject.code == 'GK';
    return InkWell(
      onTap: () => openSubject(context, c, subject),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 92,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              subject.code,
              style: TextStyle(
                color: isGold ? PrepColors.ink : Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              c.s.subjectName(subject),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isGold ? PrepColors.ink : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pastPapers(PrepController c) {
    // Service cards grid with real sample counts (design p4), then shelves.
    const allServices = [
      'ETEA',
      'NTS',
      'FPSC',
      'PPSC',
      'KPPSC',
      'SPSC',
      'BPSC',
      'PTS',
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
        // Shelves: service sections with year cards (design p7).
        for (final service in c.data.services) ...[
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
                  in (c.data.papers.where((p) => p.service == service).toList()
                        ..sort((a, b) => b.year.compareTo(a.year)))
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
                              c.s.questionsCount(paper.questionIds.length),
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

  Widget _byPost(PrepController c) {
    final services = c.data.services;
    final types = <String, List<PrepPaper>>{};
    for (final p in c.data.papers) {
      types.putIfAbsent(p.postType, () => []).add(p);
    }
    final recent = [...c.data.papers]..sort((a, b) => b.year.compareTo(a.year));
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
                    label: Text(service),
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
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => SyllabusScreen(controller: c)),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PrepColors.navy,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.description_outlined,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.s.checkSyllabus,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        c.s.t(
                          'آنے والے اور پچھلے ٹیسٹ، تحریری شکل میں',
                          'Upcoming and previous tests, in text form',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left, color: Colors.white),
              ],
            ),
          ),
        ),
        SectionTitle(text: c.s.testTypes),
        for (final entry in types.entries)
          ..._postTypeRows(c, entry.key, entry.value),
        SectionTitle(text: c.s.recentPapers),
        for (final paper in recent.take(5))
          PaperRow(controller: c, paper: paper),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CalculatorsScreen(controller: c)),
          ),
          icon: const Icon(Icons.calculate_outlined, size: 18),
          label: Text(c.s.calculators),
        ),
      ],
    );
  }

  List<Widget> _postTypeRows(
    PrepController c,
    String postType,
    List<PrepPaper> papers,
  ) {
    final posts = papers.map((p) => p.post).toSet().toList()..sort();
    final typeLabel = switch (postType) {
      'Teaching' => c.s.t('تدریس', 'Teaching'),
      'Medical' => c.s.t('طب', 'Medical'),
      'Clerk' => c.s.t('کلرک', 'Clerk'),
      'Police' => c.s.t('پولیس', 'Police'),
      _ => postType,
    };
    return [
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$typeLabel (${posts.join(', ')})',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              '${papers.length}',
              style: const TextStyle(color: PrepColors.muted),
            ),
          ],
        ),
      ),
      for (final post in posts)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(post, style: const TextStyle(fontSize: 13.5)),
          trailing: const Icon(Icons.chevron_left, size: 18),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  PostPage(controller: c, postType: postType, post: post),
            ),
          ),
        ),
      const Divider(height: 8),
    ];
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
