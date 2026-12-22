import 'package:flutter/material.dart';

import 'account_screen.dart';
import 'calculators_screen.dart';
import 'content_screens.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'preps_screen.dart';
import 'syllabus_screen.dart';
import 'tabs_screens.dart';
import 'test_engine.dart';
import 'test_screens.dart';
import 'theme.dart';
import 'widgets.dart';

/// Bottom tabs: Home · Preps · Practice · Search · Progress
/// (ہوم · تیاری · پریکٹس · تلاش · میرا ریکارڈ). Settings via Home gear.
class PrepShell extends StatefulWidget {
  const PrepShell({super.key, required this.controller});
  final PrepController controller;

  @override
  State<PrepShell> createState() => _PrepShellState();
}

class _PrepShellState extends State<PrepShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final pages = [
          HomeTab(controller: c, goToTab: (i) => setState(() => index = i)),
          PrepsTab(controller: c),
          PracticeTab(controller: c),
          SearchTab(controller: c),
          ProgressTab(controller: c),
        ];
        return Scaffold(
          body: SafeArea(
            child: IndexedStack(index: index, children: pages),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => index = i),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home),
                label: c.s.home,
              ),
              NavigationDestination(
                icon: const Icon(Icons.menu_book_outlined),
                selectedIcon: const Icon(Icons.menu_book),
                label: c.s.preps,
              ),
              NavigationDestination(
                icon: const Icon(Icons.check_circle_outline),
                selectedIcon: const Icon(Icons.check_circle),
                label: c.s.practice,
              ),
              NavigationDestination(
                icon: const Icon(Icons.search_outlined),
                selectedIcon: const Icon(Icons.search),
                label: c.s.searchTab,
              ),
              NavigationDestination(
                icon: const Icon(Icons.bar_chart_outlined),
                selectedIcon: const Icon(Icons.bar_chart),
                label: c.s.progressTab,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Home dashboard (design p1) + global search kept from v1.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.controller, required this.goToTab});
  final PrepController controller;
  final ValueChanged<int> goToTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final daily = dailyMockQuestions(c.data, DateTime.now());
    final recent = c.data.recentPapers;
    final upcomingCount = c.data.syllabus.where((e) => e.upcoming).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        Center(
          child: Text(
            c.s.brandLine,
            key: const Key('home-brand'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: PrepColors.muted,
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: PrepHeader(controller: c, title: c.s.appTitle),
            ),
            IconButton(
              key: const Key('home-settings-gear'),
              tooltip: c.s.settings,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(controller: c),
                ),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DisclaimerStrip(controller: c),
        const SizedBox(height: 8),
        Center(
          child: Text(
            c.s.arrangedLabel(c.data.arrangedQuestions, c.data.totalQuestions),
            key: const Key('home-arranged-count'),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: PrepColors.green,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...[
          _recentUpcomingSection(c),
          _continueCard(c),
          if (c.inProgressTest != null) ...[
            const SizedBox(height: 12),
            Card(
              key: const Key('home-resume-test'),
              color: PrepColors.goldSoft,
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: PrepColors.navy,
                  child: Icon(Icons.play_arrow, color: Colors.white),
                ),
                title: Text(
                  '${c.s.pausedTest}: ${c.inProgressTest!.title}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(
                  c.s.pausedSub(
                    c.inProgressTest!.answers.length,
                    c.inProgressTest!.questions.length,
                  ),
                ),
                trailing: Text(c.s.resumeTest),
                onTap: () => startTest(
                  context,
                  c,
                  c.inProgressTest!.toConfig(),
                  resume: c.inProgressTest,
                ),
              ),
            ),
          ],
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
                          c.s.syllabusSub(upcomingCount),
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
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CalculatorsScreen(controller: c),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PrepColors.creamDark,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.s.calculators,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          c.s.calculatorsSub,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PrepColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showMethodChooser(
                    context,
                    c,
                    title: c.s.dailyMock,
                    questions: daily,
                    sourceType: ContentSourceType.dailyMock,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PrepColors.green,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.s.dailyMock,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          c.s.mockSub(daily.length, 25),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          SectionTitle(text: c.s.recentPapers),
          for (final paper in recent.take(5))
            PaperRow(controller: c, paper: paper),
        ],
      ],
    );
  }

  /// Recent & Upcoming Tests: admin-pinned items first, then upcoming
  /// test cards with apply-last-date countdown (pins.json, cached).
  Widget _recentUpcomingSection(PrepController c) {
    final pins = c.data.pins.livePins(DateTime.now());
    final upcoming = c.data.pins.upcoming;
    if (pins.isEmpty && upcoming.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(text: c.s.recentUpcoming),
        for (final u in upcoming) UpcomingTestCard(controller: c, upcoming: u),
        for (final pin in pins)
          Card(
            key: Key('pin-${pin.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.push_pin, color: PrepColors.gold),
              title: Text(
                pin.title(c.s.ur),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              subtitle: Text(c.s.pinned),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => openPinLink(context, c, pin.kind, pin.refId),
            ),
          ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _continueCard(PrepController c) {
    final last = c.lastActivity;
    final title =
        last?.title ??
        (c.data.papers.isNotEmpty ? c.data.papers.first.title : c.s.preps);
    final done = last?.done ?? 0;
    final total =
        last?.total ??
        (c.data.papers.isNotEmpty ? c.data.papers.first.questionCount : 0);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        if (last?.kind == 'topic') {
          final ref = c.data.topicRefById(last!.id);
          if (ref != null) {
            openTopic(context, c, ref);
            return;
          }
        }
        final paper = last == null
            ? (c.data.papers.isEmpty ? null : c.data.papers.first)
            : c.data.paperById(last.id);
        if (paper != null) {
          openPaper(context, c, paper);
        } else {
          widget.goToTab(1);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: PrepColors.teal,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.s.continueLabel,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    c.s.t('سوال $done / $total', 'Question $done / $total'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: PrepColors.gold,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.chevron_left, color: PrepColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}
