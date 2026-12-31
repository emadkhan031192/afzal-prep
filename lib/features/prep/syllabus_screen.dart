import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Syllabus (existing Home option, redesigned v1.3.2): Popular
/// Departments first in the user's exact order, then search + all
/// departments. Department -> syllabi year-wise newest first ->
/// detail (post/subjects/marks/total/year, subject tap = practice).
/// No official links anywhere (user rule).
class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({super.key, required this.controller, this.postFilter});
  final PrepController controller;

  /// When opened from a position page, matching syllabi show first.
  final String? postFilter;

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

enum SyllabusWhen { all, upcoming, previous }

class _SyllabusScreenState extends State<SyllabusScreen> {
  SyllabusWhen when = SyllabusWhen.all;
  String query = '';
  final searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<SyllabusEntry> get _filtered {
    final q = query.trim().toLowerCase();
    return widget.controller.data.syllabus.where((e) {
      if (when == SyllabusWhen.upcoming &&
          !e.isUpcomingOn(DateTime.now())) {
        return false;
      }
      if (when == SyllabusWhen.previous && e.isUpcomingOn(DateTime.now())) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.post.toLowerCase().contains(q) ||
          e.department.toLowerCase().contains(q) ||
          e.appearancesLabel.toLowerCase().contains(q) ||
          e.title.toLowerCase().contains(q) ||
          '${e.year ?? ''}'.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final entries = _filtered;
    final postMatches = widget.postFilter == null
        ? const <SyllabusEntry>[]
        : _matchPost(c.data.syllabus, widget.postFilter!);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.syllabus,
              subtitle:
                  '${c.s.syllabusTextForm} · ${c.s.syllabusCount(c.data.syllabus.length)}',
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 8),
            DisclaimerStrip(controller: c),
            if (widget.postFilter != null) ...[
              SectionTitle(text: widget.postFilter!),
              if (postMatches.isEmpty)
                Text(
                  c.s.noSyllabusForPost,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: PrepColors.muted,
                  ),
                ),
              for (final e in postMatches)
                _SyllabusRow(controller: c, entry: e),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _whenChip(c.s.allSyllabus, SyllabusWhen.all),
                _whenChip(c.s.upcoming, SyllabusWhen.upcoming),
                _whenChip(c.s.previous, SyllabusWhen.previous),
              ],
            ),
            const SizedBox(height: 10),
            SearchField(
              key: const Key('syllabus-search'),
              controller: searchController,
              hint: c.s.searchSyllabus,
              onChanged: (v) => setState(() => query = v),
            ),
            if (query.trim().isNotEmpty) ...[
              SectionTitle(text: c.s.syllabusCount(entries.length)),
              if (entries.isEmpty)
                EmptyState(icon: Icons.search_off, title: c.s.noResults),
              ..._groupedSearchRows(c, entries),
            ] else ...[
              SectionTitle(text: c.s.popularPosts),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final post in const [
                      'Constable',
                      'PST',
                      'CT',
                      'Junior Clerk',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ActionChip(
                          key: Key('syllabus-popular-post-$post'),
                          avatar: const Icon(
                            Icons.star,
                            size: 14,
                            color: PrepColors.gold,
                          ),
                          label: Text(
                            post,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: PrepColors.ink,
                            ),
                          ),
                          backgroundColor: PrepColors.goldSoft,
                          side: const BorderSide(color: PrepColors.gold),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onPressed: () => setState(() {
                            query = post;
                            searchController.text = post;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              SectionTitle(text: c.s.popularDepartments),
              _popularGrid(c, entries),
              SectionTitle(text: c.s.allDepartments),
              ..._allDepartmentRows(c, entries),
            ],
          ],
        ),
      ),
    );
  }

  Widget _whenChip(String label, SyllabusWhen value) {
    final selected = when == value;
    return ChoiceChip(
      key: Key('syllabus-when-${value.name}'),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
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
      onSelected: (_) => setState(() => when = value),
    );
  }

  Widget _popularGrid(PrepController c, List<SyllabusEntry> entries) {
    final counts = <String, int>{};
    for (final e in entries) {
      counts[e.departmentId] = (counts[e.departmentId] ?? 0) + 1;
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 82,
      ),
      itemCount: popularSyllabusDepartments.length,
      itemBuilder: (context, i) {
        final (id, nameEn, nameUr) = popularSyllabusDepartments[i];
        final count = counts[id] ?? 0;
        final (icon, color) = syllabusDeptStyle(id);
        return Card(
          key: Key('syllabus-dept-$id'),
          margin: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: count == 0
                ? null
                : () => _openDepartment(c, id, c.s.ur ? nameUr : nameEn),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: color,
                    child: Icon(icon, size: 18, color: Colors.white),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.s.ur ? nameUr : nameEn,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          c.s.syllabusCount(count),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: PrepColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _allDepartmentRows(
    PrepController c,
    List<SyllabusEntry> entries,
  ) {
    final byDept = <String, List<SyllabusEntry>>{};
    for (final e in entries) {
      byDept.putIfAbsent(e.departmentId, () => []).add(e);
    }
    final popularIds = popularSyllabusDepartments.map((d) => d.$1).toSet();
    final others =
        byDept.entries.where((e) => !popularIds.contains(e.key)).toList()
          ..sort((a, b) => b.value.length.compareTo(a.value.length));
    if (others.isEmpty) {
      return [
        Text(
          c.s.noResults,
          style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
        ),
      ];
    }
    return [
      for (final dept in others)
        Card(
          key: Key('syllabus-dept-${dept.key}'),
          margin: const EdgeInsets.only(bottom: 7),
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: syllabusDeptStyle(dept.key).$2,
              child: Icon(
                syllabusDeptStyle(dept.key).$1,
                size: 17,
                color: Colors.white,
              ),
            ),
            title: Text(
              dept.value.first.department.isEmpty
                  ? c.s.departments
                  : dept.value.first.department,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              c.s.syllabusCount(dept.value.length),
              style: const TextStyle(fontSize: 11),
            ),
            trailing: const Icon(Icons.chevron_left, size: 18),
            onTap: () =>
                _openDepartment(c, dept.key, dept.value.first.department),
          ),
        ),
    ];
  }

  /// Search results grouped under department headers so same-named
  /// posts (Assistant, Assistant, …) are clearly told apart.
  List<Widget> _groupedSearchRows(
    PrepController c,
    List<SyllabusEntry> entries,
  ) {
    final byDept = <String, List<SyllabusEntry>>{};
    for (final e in _yearSorted(entries)) {
      byDept.putIfAbsent(syllabusDeptLabel(c, e), () => []).add(e);
    }
    final groups = byDept.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    var shown = 0;
    final widgets = <Widget>[];
    for (final group in groups) {
      if (shown >= 60) break;
      final first = group.value.first;
      widgets.add(
        Padding(
          key: Key('syllabus-search-group-${first.departmentId}'),
          padding: const EdgeInsets.only(top: 12, bottom: 7),
          child: Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: syllabusDeptStyle(first.departmentId).$2,
                child: Icon(
                  syllabusDeptStyle(first.departmentId).$1,
                  size: 14,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  group.key,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                c.s.syllabusCount(group.value.length),
                style: const TextStyle(fontSize: 11, color: PrepColors.muted),
              ),
            ],
          ),
        ),
      );
      for (final e in group.value) {
        if (shown >= 60) break;
        widgets.add(_SyllabusRow(controller: c, entry: e));
        shown++;
      }
    }
    return widgets;
  }

  void _openDepartment(PrepController c, String deptId, String name) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SyllabusDepartmentScreen(
          controller: c,
          departmentId: deptId,
          departmentName: name,
          when: when,
        ),
      ),
    );
  }
}

/// Position-page syllabus matching: exact post first, then shared
/// significant words (e.g. "Constable (KPK Police)" ~ "Police
/// Constable (BPS-07)"), newest year first.
List<SyllabusEntry> _matchPost(List<SyllabusEntry> all, String post) {
  final target = post.toLowerCase();
  final words = target
      .replaceAll(RegExp(r'[^a-z ]'), ' ')
      .split(' ')
      .where((w) => w.length > 3)
      .toSet();
  final scored = <(int, SyllabusEntry)>[];
  for (final e in all) {
    final p = e.post.toLowerCase();
    var score = 0;
    if (p == target) score += 100;
    for (final w in words) {
      if (p.contains(w)) score += 10;
    }
    if (score >= 20) scored.add((score, e));
  }
  scored.sort((a, b) {
    final byScore = b.$1.compareTo(a.$1);
    return byScore != 0 ? byScore : (b.$2.year ?? 0).compareTo(a.$2.year ?? 0);
  });
  return scored.take(8).map((e) => e.$2).toList();
}

List<SyllabusEntry> _yearSorted(List<SyllabusEntry> entries) {
  return [...entries]..sort((a, b) {
    final byYear = (b.year ?? 0).compareTo(a.year ?? 0);
    return byYear != 0 ? byYear : a.post.compareTo(b.post);
  });
}

/// Distinct icon + colour per syllabus department.
(IconData, Color) syllabusDeptStyle(String deptId) => switch (deptId) {
  'police' => (Icons.local_police_outlined, const Color(0xFF1E3A8A)),
  'education' => (Icons.school_outlined, const Color(0xFF1B6B3A)),
  'health' => (Icons.local_hospital_outlined, const Color(0xFFC0392B)),
  'judiciary' => (Icons.gavel_outlined, const Color(0xFF4A2C6D)),
  'revenue' => (Icons.landscape_outlined, const Color(0xFF8A6D1B)),
  'bise' => (Icons.assignment_outlined, const Color(0xFF0F766E)),
  'universities' => (Icons.account_balance_outlined, const Color(0xFF7C2D12)),
  'agriculture' => (Icons.agriculture_outlined, const Color(0xFF4D7C0F)),
  'cw' => (Icons.construction_outlined, const Color(0xFF9A3412)),
  'local_govt' => (Icons.location_city_outlined, const Color(0xFF155E75)),
  'excise' => (Icons.receipt_long_outlined, const Color(0xFF831843)),
  'prisons' => (Icons.lock_outlined, const Color(0xFF374151)),
  'rescue1122' => (Icons.emergency_outlined, const Color(0xFFB91C1C)),
  'forest' => (Icons.forest_outlined, const Color(0xFF166534)),
  _ => (Icons.apartment_outlined, PrepColors.navy),
};

/// Clear department label for a syllabus (v1.3.4): the real
/// department name, or an honest "not named in advertisement ·
/// ETEA Project N" when the source did not name one.
String syllabusDeptLabel(PrepController c, SyllabusEntry e) =>
    e.departmentUnknown
    ? c.s.departmentUnknownLabel(e.projectCode)
    : e.department;

class SyllabusDepartmentScreen extends StatelessWidget {
  const SyllabusDepartmentScreen({
    super.key,
    required this.controller,
    required this.departmentId,
    required this.departmentName,
    this.when = SyllabusWhen.all,
  });
  final PrepController controller;
  final String departmentId;
  final String departmentName;
  final SyllabusWhen when;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final entries = _yearSorted(
      c.data.syllabus.where((e) {
        if (e.departmentId != departmentId) return false;
        if (when == SyllabusWhen.upcoming &&
            !e.isUpcomingOn(DateTime.now())) {
          return false;
        }
        if (when == SyllabusWhen.previous &&
            e.isUpcomingOn(DateTime.now())) {
          return false;
        }
        return true;
      }).toList(),
    );
    final years = <int?>[];
    for (final e in entries) {
      if (!years.contains(e.year)) years.add(e.year);
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          children: [
            PrepHeader(
              controller: c,
              title: departmentName,
              subtitle:
                  '${c.s.syllabusCount(entries.length)} · ${c.s.yearWise}',
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 8),
            DisclaimerStrip(controller: c),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: EmptyState(
                  icon: Icons.description_outlined,
                  title: c.s.noResults,
                ),
              ),
            for (final year in years) ...[
              SectionTitle(text: year == null ? '—' : '$year'),
              for (final e in entries.where((x) => x.year == year))
                _SyllabusRow(controller: c, entry: e),
            ],
          ],
        ),
      ),
    );
  }
}

class _SyllabusRow extends StatelessWidget {
  const _SyllabusRow({required this.controller, required this.entry});
  final PrepController controller;
  final SyllabusEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final (icon, color) = syllabusDeptStyle(entry.departmentId);
    final meta = [
      if (entry.year != null) '${entry.year}',
      if (entry.projectCode.isNotEmpty) c.s.eteaProject(entry.projectCode),
      if (entry.totalMarks > 0)
        '${c.s.totalMarksLabel} ${entry.totalMarks}'
            '${entry.unit == '%' ? '%' : ' ${c.s.marksUnit}'}',
    ].join(' · ');
    return Card(
      key: Key('syllabus-${entry.id}'),
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SyllabusDetailScreen(controller: c, entry: entry),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: color,
                child: Icon(icon, size: 17, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.post.isEmpty ? entry.title : entry.post,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      key: Key('syllabus-dept-label-${entry.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: color.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 12, color: color),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              '${c.s.departmentLabel}: '
                              '${syllabusDeptLabel(c, entry)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        meta,
                        style: const TextStyle(
                          fontSize: 11,
                          color: PrepColors.muted,
                        ),
                      ),
                    ],
                    if (entry.mergedCount > 1 &&
                        entry.appearancesLabel.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${c.s.alsoInLabel}: ${entry.appearancesLabel}',
                        key: Key('syllabus-appearances-${entry.id}'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: PrepColors.muted,
                        ),
                      ),
                    ],
                    if (entry.subjectSplitSummary.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        entry.subjectSplitSummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: PrepColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (entry.isUpcomingOn(DateTime.now()))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: PrepColors.greenSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    c.s.upcomingBadge,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: PrepColors.green,
                    ),
                  ),
                )
              else
                const Icon(Icons.chevron_left, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class SyllabusDetailScreen extends StatelessWidget {
  const SyllabusDetailScreen({
    super.key,
    required this.controller,
    required this.entry,
  });
  final PrepController controller;
  final SyllabusEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          children: [
            PrepHeader(
              controller: c,
              title:
                  '${entry.post.isEmpty ? entry.title : entry.post}'
                  '${entry.departmentUnknown ? '' : ' — ${entry.department}'}',
              subtitle: [
                '${c.s.departmentLabel}: ${syllabusDeptLabel(c, entry)}',
                if (entry.year != null) '${entry.year}',
                if (entry.projectCode.isNotEmpty)
                  c.s.eteaProject(entry.projectCode),
                if (entry.service.isNotEmpty) entry.service,
              ].join(' · '),
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 8),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.s.syllabusSummary,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: PrepColors.green,
                            ),
                          ),
                        ),
                        if (entry.isUpcomingOn(DateTime.now()))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: PrepColors.greenSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              c.s.upcomingBadge,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: PrepColors.green,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (entry.lastDateLabel.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          c.s.lastDate(entry.lastDateLabel),
                          style: const TextStyle(
                            fontSize: 12,
                            color: PrepColors.muted,
                          ),
                        ),
                      ),
                    if (entry.testDateLabel.isNotEmpty)
                      Text(
                        c.s.testDate(entry.testDateLabel),
                        style: const TextStyle(
                          fontSize: 12,
                          color: PrepColors.muted,
                        ),
                      ),
                    const Divider(height: 20),
                    for (final sub in entry.subjects)
                      InkWell(
                        key: Key('syllabus-subject-${sub.nameEn}'),
                        onTap: sub.subjectId.isEmpty
                            ? null
                            : () {
                                final subject =
                                    c.data.subjectById[sub.subjectId];
                                if (subject != null) {
                                  openSubject(context, c, subject);
                                }
                              },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.s.ur && sub.nameUr.isNotEmpty
                                      ? sub.nameUr
                                      : sub.nameEn,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: sub.subjectId.isEmpty
                                        ? PrepColors.ink
                                        : PrepColors.navy,
                                  ),
                                ),
                              ),
                              Text(
                                sub.questions == 0
                                    ? '—'
                                    : '${sub.questions}'
                                          '${entry.unit == '%' ? '%' : ''}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              if (sub.subjectId.isNotEmpty)
                                const Icon(
                                  Icons.chevron_left,
                                  size: 16,
                                  color: PrepColors.muted,
                                ),
                            ],
                          ),
                        ),
                      ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.s.totalMarksLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          entry.totalMarks == 0
                              ? '—'
                              : '${entry.totalMarks}'
                                    '${entry.unit == '%' ? '%' : ' ${c.s.marksUnit}'}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.s.verifyDates,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PrepColors.muted,
                        height: 1.55,
                      ),
                    ),
                    if (entry.sourceLabel.isNotEmpty)
                      Text(
                        '${c.s.source}: ${entry.sourceLabel}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: PrepColors.muted,
                          height: 1.55,
                        ),
                      ),
                    if (entry.projectCode.isNotEmpty)
                      Text(
                        '${c.s.projectCodeLabel}: ${entry.projectCode}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: PrepColors.muted,
                        ),
                      ),
                    if (entry.note.isNotEmpty)
                      Text(
                        entry.note,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: PrepColors.muted,
                          height: 1.55,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
