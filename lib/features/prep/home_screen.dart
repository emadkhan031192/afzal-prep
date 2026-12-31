import 'package:flutter/material.dart';

import 'account_screen.dart';
import 'calculators_screen.dart';
import 'content_screens.dart';
import 'models.dart';
import 'most_repeated_screen.dart';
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
    final daily = dailyMockQuestions(c.data, DateTime.now()).take(10).toList();
    final recent = c.data.recentPapers;
    final upcomingCount = c.data.syllabus
        .where((e) => e.isUpcomingOn(DateTime.now()))
        .length;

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
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/branding/icon-512.png',
                key: const Key('home-logo'),
                width: 44,
                height: 44,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'AFZAL\n'),
                    TextSpan(
                      text: 'ACADEMY',
                      style: TextStyle(color: PrepColors.gold),
                    ),
                  ],
                ),
                key: Key('home-title'),
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 19,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                  color: PrepColors.navy,
                ),
              ),
            ),
            LangToggle(controller: c),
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
          Row(
            children: [
              Expanded(
                child: _toolCard(
                  c,
                  key: const Key('home-syllabus'),
                  color: PrepColors.navy,
                  icon: Icons.description_outlined,
                  title: c.s.checkSyllabus,
                  subtitle: c.s.syllabusSub(upcomingCount),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SyllabusScreen(controller: c),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _toolCard(
                  c,
                  key: const Key('home-calculators'),
                  color: PrepColors.teal,
                  icon: Icons.calculate_outlined,
                  title: c.s.calculators,
                  subtitle: c.s.calculatorsSub,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CalculatorsScreen(controller: c),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          MostRepeatedCard(controller: c),
          const SizedBox(height: 10),
          InkWell(
            key: const Key('home-today-practice'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => showMethodChooser(
              context,
              c,
              title: c.s.todayPractice,
              questions: daily,
              sourceType: ContentSourceType.dailyMock,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: PrepColors.green,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_fire_department_outlined,
                    color: PrepColors.gold,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.s.todayPractice,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          c.s.todayPracticeSub(daily.length, c.streakDays),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PrepColors.gold,
                      foregroundColor: PrepColors.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: () => showMethodChooser(
                      context,
                      c,
                      title: c.s.todayPractice,
                      questions: daily,
                      sourceType: ContentSourceType.dailyMock,
                    ),
                    child: Text(c.s.start),
                  ),
                ],
              ),
            ),
          ),
          SectionTitle(text: c.s.recentPapers),
          for (final paper in recent.take(5))
            PaperRow(controller: c, paper: paper),
        ],
      ],
    );
  }

  /// Recent & Upcoming Tests (compact v1.3.3): one small upcoming
  /// card with countdown + pinned items as a horizontal chips row.
  Widget _recentUpcomingSection(PrepController c) {
    final pins = c.data.pins.livePins(DateTime.now());
    final upcoming = c.data.pins.liveUpcoming(DateTime.now());
    if (pins.isEmpty && upcoming.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(text: c.s.recentUpcoming),
        for (final u in upcoming)
          UpcomingTestCard(controller: c, upcoming: u, compact: true),
        if (pins.isNotEmpty)
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final pin in pins)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: ActionChip(
                      key: Key('pin-${pin.id}'),
                      avatar: const Icon(
                        Icons.push_pin,
                        size: 14,
                        color: PrepColors.gold,
                      ),
                      label: Text(
                        pin.title(c.s.ur),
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
                      onPressed: () =>
                          openPinLink(context, c, pin.kind, pin.refId),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _toolCard(
    PrepController c, {
    required Key key,
    required Color color,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 7),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
          ],
        ),
      ),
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
