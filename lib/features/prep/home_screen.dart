import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'create_test_screen.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class ModeChoiceScreen extends StatelessWidget {
  const ModeChoiceScreen({super.key, required this.controller});

  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
          children: [
            const Text(
              'Afzal Prep',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w900,
                color: PrepColors.greenDark,
              ),
            ),
            const SizedBox(height: 6),
            const UrduText(
              'آپ یہاں تیاری کے لیے ہیں یا اپنا ٹیسٹ لینا چاہتے ہیں؟',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Are you here to prepare, or to test what you learned?',
              textAlign: TextAlign.center,
              style: TextStyle(color: PrepColors.muted),
            ),
            const SizedBox(height: 24),
            _ModeChoiceCard(
              icon: Icons.menu_book_outlined,
              urdu: 'تیاری',
              title: 'Preparation',
              description:
                  'Read topics, cover-sheet answers, practice with hints, '
                  'and create tests from what you study.',
              colors: const [PrepColors.greenDark, PrepColors.green],
              onTap: () => controller.setMode(PrepMode.preparation),
            ),
            const SizedBox(height: 14),
            _ModeChoiceCard(
              icon: Icons.timer_outlined,
              urdu: 'ٹیسٹ / جائزہ',
              title: 'Assessment',
              description:
                  'Timed tests, no hints, answers only after submit, '
                  'with score and subject-wise results.',
              colors: const [Color(0xFF92400E), PrepColors.amber],
              onTap: () => controller.setMode(PrepMode.assessment),
            ),
            const SizedBox(height: 20),
            const DisclaimerStrip(),
            const SizedBox(height: 12),
            SampleDataBanner(data: controller.data),
            const SizedBox(height: 14),
            const Text(
              'You can switch anytime with the switch button on Prep home.',
              textAlign: TextAlign.center,
              style: TextStyle(color: PrepColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChoiceCard extends StatelessWidget {
  const _ModeChoiceCard({
    required this.icon,
    required this.urdu,
    required this.title,
    required this.description,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String urdu;
  final String title;
  final String description;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              foregroundColor: Colors.white,
              child: Icon(icon, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$urdu · $title',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    description,
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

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
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: [
          PrepHomeScreen(controller: widget.controller),
          SavedScreen(controller: widget.controller),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'تیاری · Prep',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border),
            selectedIcon: Icon(Icons.bookmark),
            label: 'محفوظ · Saved',
          ),
        ],
      ),
    );
  }
}

class PrepHomeScreen extends StatefulWidget {
  const PrepHomeScreen({super.key, required this.controller});

  final PrepController controller;

  @override
  State<PrepHomeScreen> createState() => _PrepHomeScreenState();
}

class _PrepHomeScreenState extends State<PrepHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabController;
  final TextEditingController searchController = TextEditingController();
  String query = '';

  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    tabController.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final mode = controller.mode ?? PrepMode.preparation;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Afzal Prep · تیاری',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            actions: [
              IconButton(
                tooltip: 'Settings',
                onPressed: () => _showSettings(context),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  children: [
                    const DisclaimerStrip(),
                    const SizedBox(height: 10),
                    TextField(
                      controller: searchController,
                      onChanged: (value) =>
                          setState(() => query = value.trim()),
                      decoration: InputDecoration(
                        hintText: 'Search topic, post, paper, year…',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  searchController.clear();
                                  setState(() => query = '');
                                },
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ModeSwitch(mode: mode, onChanged: controller.setMode),
                    const SizedBox(height: 12),
                    _HomeHero(controller: controller, mode: mode),
                  ],
                ),
              ),
              if (query.isNotEmpty)
                Expanded(
                  child: _SearchResults(controller: controller, query: query),
                )
              else ...[
                const SizedBox(height: 8),
                TabBar(
                  controller: tabController,
                  labelColor: PrepColors.green,
                  unselectedLabelColor: PrepColors.muted,
                  indicatorColor: PrepColors.green,
                  tabs: const [
                    Tab(text: 'Subject · مضمون'),
                    Tab(text: 'By Post · پوسٹ'),
                    Tab(text: 'Past Papers · پرچے'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: tabController,
                    children: [
                      _SubjectSection(controller: controller),
                      _ByPostSection(controller: controller),
                      _PastPapersSection(controller: controller),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSettings(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Settings · ترتیبات',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 16),
                  ModeSwitch(
                    mode: widget.controller.mode ?? PrepMode.preparation,
                    onChanged: widget.controller.setMode,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Practice hints · اشارے'),
                    subtitle: const Text(
                      'Only in Preparation practice. Never in assessment tests.',
                    ),
                    value: widget.controller.hintsEnabled,
                    onChanged: widget.controller.setHintsEnabled,
                  ),
                  const SizedBox(height: 8),
                  SampleDataBanner(data: widget.controller.data),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.controller, required this.mode});

  final PrepController controller;
  final PrepMode mode;

  @override
  Widget build(BuildContext context) {
    final assessment = mode == PrepMode.assessment;
    final data = controller.data;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: assessment
              ? const [Color(0xFF92400E), PrepColors.amber]
              : const [PrepColors.greenDark, Color(0xFF0F766E)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            assessment
                ? 'ٹیسٹ کا وقت ہے · Test what you learned'
                : 'آج کی تیاری شروع کریں · Start preparing',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            assessment ? 'Timed tests · no hints · score after submit' : 'Read all or cover sheet · practice with hints · no timer pressure',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CreateTestScreen(
                          controller: controller,
                          title: 'Custom Test',
                          subtitle: 'Choose subjects, topics, count, and style',
                          initialPool: data.questions,
                          sourceType: ContentSourceType.custom,
                          allowCustomSelection: true,
                        ),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: PrepColors.greenDark,
                  ),
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Create Custom Test'),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${data.questions.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text(
                    'sample MCQs',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubjectSection extends StatelessWidget {
  const _SubjectSection({required this.controller});

  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width > 760
        ? 4
        : width > 520
        ? 3
        : 2;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const SectionHeader(
          urdu: 'مضمون منتخب کریں',
          english: 'Choose a subject, then a topic',
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: controller.data.subjects.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 154,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final subject = controller.data.subjects[index];
            return SubjectTile(
              subject: subject,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TopicOutlineScreen(
                      controller: controller,
                      subject: subject,
                    ),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 16),
        SampleDataBanner(data: controller.data),
      ],
    );
  }
}

class _ByPostSection extends StatefulWidget {
  const _ByPostSection({required this.controller});

  final PrepController controller;

  @override
  State<_ByPostSection> createState() => _ByPostSectionState();
}

class _ByPostSectionState extends State<_ByPostSection> {
  static const postTypes = <String, List<String>>{
    'Teaching': ['PST', 'CT', 'SST', 'TT'],
    'Medical': ['MDCAT'],
    'Clerk': ['LDC', 'UDC', 'Junior Clerk', 'Assistant'],
    'Police': ['Police Constable', 'ASI'],
  };

  String? selectedType;
  String? selectedPost;

  List<PrepPaper> get filteredPapers {
    return widget.controller.data.papers.where((paper) {
      final typeMatches =
          selectedType == null ||
          paper.postType == selectedType ||
          (postTypes[selectedType]?.contains(paper.post) ?? false);
      final postMatches = selectedPost == null || paper.post == selectedPost;
      return typeMatches && postMatches;
    }).toList()..sort((a, b) => b.year.compareTo(a.year));
  }

  @override
  Widget build(BuildContext context) {
    final papers = filteredPapers;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const SectionHeader(
          urdu: 'پوسٹ کے حساب سے تیاری',
          english: 'Test types and posts',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: selectedType == null,
              onSelected: (_) {
                setState(() {
                  selectedType = null;
                  selectedPost = null;
                });
              },
            ),
            for (final type in postTypes.keys)
              ChoiceChip(
                label: Text(type),
                selected: selectedType == type,
                onSelected: (_) {
                  setState(() {
                    selectedType = type;
                    selectedPost = null;
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in postTypes.entries)
              if (selectedType == null || selectedType == entry.key)
                for (final post in entry.value)
                  ChoiceChip(
                    label: Text(post),
                    selected: selectedPost == post,
                    onSelected: (selected) {
                      setState(() {
                        selectedType = entry.key;
                        selectedPost = selected ? post : null;
                      });
                    },
                  ),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const CircleAvatar(
              backgroundColor: PrepColors.greenSoft,
              foregroundColor: PrepColors.green,
              child: Icon(Icons.search),
            ),
            title: const Text(
              '3-Step Paper Finder',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            subtitle: const Text('Service → Post → Year'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PaperFinderScreen(controller: widget.controller),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeader(
          urdu: 'پرچوں کی شیلف',
          english: 'Papers on shelves — year cards',
        ),
        const SizedBox(height: 12),
        if (papers.isEmpty)
          const EmptyState(
            icon: Icons.folder_open_outlined,
            title: 'No sample paper for this post yet',
            message:
                'The post is in the design. Real papers will appear when '
                'the data zip is processed.',
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: papers.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisExtent: 205,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemBuilder: (context, index) {
              final paper = papers[index];
              return PaperCard(
                paper: paper,
                studiedCount: widget.controller.studiedCountForPaper(paper),
                onTap: () => openPaper(
                  context,
                  widget.controller,
                  paper,
                  ContentSourceType.postPaper,
                ),
              );
            },
          ),
      ],
    );
  }
}

class _PastPapersSection extends StatelessWidget {
  const _PastPapersSection({required this.controller});

  final PrepController controller;

  static const services = [
    'ETEA',
    'NTS',
    'FPSC',
    'PPSC',
    'KPPSC',
    'SPSC',
    'BPSC',
    'PTS',
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width > 700 ? 4 : 2;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const SectionHeader(
          urdu: 'ٹیسٹنگ سروس منتخب کریں',
          english: 'Past papers by testing service',
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: services.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 142,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final service = services[index];
            final count = controller.data.papers
                .where((paper) => paper.service == service)
                .length;
            final colors = [
              PrepColors.green,
              const Color(0xFF2563EB),
              const Color(0xFF7C3AED),
              const Color(0xFFB45309),
              const Color(0xFF0F766E),
              const Color(0xFFBE123C),
              const Color(0xFF475569),
              const Color(0xFF9333EA),
            ];
            final color = colors[index % colors.length];
            return InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ServicePapersScreen(
                      controller: controller,
                      service: service,
                    ),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.76)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      count == 1 ? '1 sample paper' : '$count sample papers',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        SampleDataBanner(data: controller.data),
      ],
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.controller, required this.query});

  final PrepController controller;
  final String query;

  @override
  Widget build(BuildContext context) {
    final needle = query.toLowerCase();
    bool matches(String value) => value.toLowerCase().contains(needle);

    final subjects = controller.data.subjects.where(
      (subject) =>
          matches(subject.code) ||
          matches(subject.nameEn) ||
          matches(subject.nameUr),
    );
    final topics = controller.data.allTopics.where(
      (ref) =>
          matches(ref.topic.titleEn) ||
          matches(ref.topic.titleUr) ||
          matches(ref.subject.nameEn) ||
          matches(ref.subject.nameUr),
    );
    final papers = controller.data.papers.where(
      (paper) =>
          matches(paper.title) ||
          matches(paper.service) ||
          matches(paper.post) ||
          matches(paper.postType) ||
          matches('${paper.year}'),
    );

    final children = <Widget>[
      for (final subject in subjects)
        ListTile(
          leading: const Icon(Icons.subject_outlined),
          title: Text('${subject.nameUr} · ${subject.nameEn}'),
          subtitle: Text('${subject.topics.length} topics'),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TopicOutlineScreen(
                  controller: controller,
                  subject: subject,
                ),
              ),
            );
          },
        ),
      for (final ref in topics)
        ListTile(
          leading: const Icon(Icons.topic_outlined),
          title: Text('${ref.topic.titleUr} · ${ref.topic.titleEn}'),
          subtitle: Text(
            '${ref.subject.nameEn} · ${ref.topic.questionIds.length} MCQs',
          ),
          onTap: () => openTopic(context, controller, ref),
        ),
      for (final paper in papers)
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: Text(paper.title),
          subtitle: Text(
            '${paper.service} · ${paper.post} · ${paper.year} · Sample',
          ),
          onTap: () => openPaper(
            context,
            controller,
            paper,
            ContentSourceType.pastPaper,
          ),
        ),
    ];

    if (children.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off_outlined,
        title: 'Nothing found',
        message: 'Try a subject, topic, post, service, or year.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 24),
      children: children,
    );
  }
}

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key, required this.controller});

  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final saved = controller.data.questions
            .where((question) => controller.isSaved(question.id))
            .toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Saved · محفوظ سوالات')),
          body: saved.isEmpty
              ? const EmptyState(
                  icon: Icons.bookmark_border,
                  title: 'No saved questions yet',
                  message:
                      'During practice, tap the bookmark to save a question '
                      'for revision.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: controller.isAssessment
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => PracticeScreen(
                                          controller: controller,
                                          title: 'Saved Questions',
                                          questions: saved,
                                          sourceType: ContentSourceType.saved,
                                        ),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.school_outlined),
                            label: const Text('Practice Saved'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CreateTestScreen(
                                    controller: controller,
                                    title: 'Saved Questions Test',
                                    subtitle: 'Created from your revision list',
                                    initialPool: saved,
                                    sourceType: ContentSourceType.saved,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.timer_outlined),
                            label: const Text('Create Test'),
                          ),
                        ),
                      ],
                    ),
                    if (controller.isAssessment) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Switch to Preparation to practise saved questions '
                        'with hints.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: PrepColors.muted, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 18),
                    for (var i = 0; i < saved.length; i++) ...[
                      Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          title: SmartText(
                            saved[i].text,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: SmartText(
                              'Answer: ${saved[i].correctAnswer}',
                              style: const TextStyle(
                                color: PrepColors.green,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Remove saved question',
                            onPressed: () =>
                                controller.toggleSaved(saved[i].id),
                            icon: const Icon(Icons.bookmark),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
        );
      },
    );
  }
}
