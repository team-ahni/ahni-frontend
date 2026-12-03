import 'package:ahni_mobile/core/presentation/ahni_mascot.dart';
import 'package:ahni_mobile/core/presentation/labeled_field.dart';
import 'package:ahni_mobile/core/presentation/friendly_states.dart';
import 'package:ahni_mobile/core/presentation/whitespace_wrapped_text.dart';
import 'package:ahni_mobile/features/graduation/application/graduation_controller.dart';
import 'package:ahni_mobile/features/graduation/domain/graduation_overview.dart';
import 'package:flutter/material.dart';
import 'package:ahni_mobile/features/graduation/domain/multi_major_overview.dart';

class GraduationPage extends StatefulWidget {
  const GraduationPage({
    required this.controller,
    required this.onAuthenticationRequired,
    required this.bottomNavigationBar,
    super.key,
  });
  final GraduationController controller;
  final VoidCallback onAuthenticationRequired;
  final Widget bottomNavigationBar;
  @override
  State<GraduationPage> createState() => _GraduationPageState();
}

class _GraduationPageState extends State<GraduationPage> {
  String _major = 'ALL';
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.load();
    });
  }

  void _changed() {
    if (!mounted) return;
    if (widget.controller.status == GraduationStatus.unauthorized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onAuthenticationRequired();
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      key: const Key('graduation-progress-page'),
      appBar: AppBar(
        title: const Text('졸업 준비'),
        actions: [
          IconButton(
            onPressed: controller.status == GraduationStatus.loading
                ? null
                : controller.load,
            tooltip: '새로고침',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: widget.bottomNavigationBar,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const NoticeCallout(
                  icon: Icons.flag_outlined,
                  message: '등록한 성적과 학과 기준을 비교해 봐요. 학교의 최종 졸업 판정과는 다를 수 있어요.',
                ),
                const SizedBox(height: 20),
                if (controller.status == GraduationStatus.loading ||
                    controller.status == GraduationStatus.initial)
                  const Center(child: CircularProgressIndicator()),
                // 기준이 아직 없는 건 실패가 아니라 빈 상태라 '아띠'의 궁금한 표정으로 알린다.
                if (controller.status == GraduationStatus.missing)
                  EmptyStateView(
                    mood: AhniMood.curious,
                    title: '아직 등록된 졸업 기준이 없어요',
                    message: controller.message ?? '학과와 입학연도를 확인해 주세요.',
                    action: OutlinedButton(
                      onPressed: controller.load,
                      child: const Text('다시 확인'),
                    ),
                  ),
                if (controller.status == GraduationStatus.failure)
                  LoadFailureView(
                    title: '졸업 정보를 불러오지 못했어요',
                    message: controller.message,
                    onRetry: controller.load,
                  ),
                if (controller.multiMajor case final multi?)
                  _MultiMajorView(overview: multi),
                if (controller.overview.length > 1) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in [
                        'ALL',
                        ...controller.overview.map((item) => item.majorType),
                      ])
                        ChoiceChip(
                          label: Text(
                            option == 'ALL'
                                ? '전공 전체'
                                : controller.overview
                                      .firstWhere(
                                        (item) => item.majorType == option,
                                      )
                                      .majorLabel,
                          ),
                          selected: _major == option,
                          onSelected: (_) => setState(() => _major = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                for (final item in controller.overview.where(
                  (item) => _major == 'ALL' || item.majorType == _major,
                ))
                  _OverviewCard(item: item),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.item});
  final GraduationOverview item;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WhitespaceWrappedText(
            '${item.majorLabel} · ${item.departmentName}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          WhitespaceWrappedText(
            '${item.admissionYear}년 입학 기준 · ${item.creditsMet ? '학점 기준 충족' : '학점 확인 필요'}',
          ),
          const SizedBox(height: 8),
          WhitespaceWrappedText(
            !item.evaluationComplete
                ? item.policyEvaluation == null
                      ? '영어 선택과 대체 이수 등 일부 조건은 별도 확인이 필요해요. 표시된 학점만으로 졸업 충족을 확정하지 않아요.'
                      : '남은 이수 조건을 확인해 주세요. 개인 학적 이력에 따른 면제는 별도 확인이 필요해요.'
                : item.requirementsMet
                ? '등록된 학점·필수과목 기준을 모두 충족했어요.'
                : '남은 학점과 필수과목을 확인해 주세요.',
          ),
          const SizedBox(height: 20),
          _CreditRow(label: '총 학점', credit: item.total),
          _CreditRow(label: '전공 학점', credit: item.department),
          if (item.foundation.required > 0)
            _CreditRow(label: '전공기초 학점 (별도)', credit: item.foundation),
          _CreditRow(label: '교양 학점', credit: item.general),
          if (item.coreGeneral case final core?)
            _CoreGeneralSection(progress: core),
          if (item.policyEvaluation case final evaluation?)
            _PolicyEvaluationSection(evaluation: evaluation),
          _RequiredCourses(
            key: ValueKey(item.entityId),
            courses: item.requiredCourses,
          ),
          const Divider(height: 32),
          WhitespaceWrappedText(
            '기준 출처: ${item.sourceTitle}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (item.sourceUrl case final url?)
            SelectableText(url, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class _RequiredCourses extends StatefulWidget {
  const _RequiredCourses({required this.courses, super.key});
  final List<RequiredCourseCompletion> courses;
  @override
  State<_RequiredCourses> createState() => _RequiredCoursesState();
}

class _RequiredCoursesState extends State<_RequiredCourses> {
  String _category = 'ALL';
  String _completion = 'ALL';
  @override
  Widget build(BuildContext context) {
    final filtered = widget.courses
        .where(
          (course) =>
              (_category == 'ALL' || course.category == _category) &&
              (_completion == 'ALL' ||
                  course.completed == (_completion == 'DONE')),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 32),
        Text(
          '필수과목 ${widget.courses.where((course) => course.completed).length}/${widget.courses.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (widget.courses.isEmpty)
          const WhitespaceWrappedText('이 기준에는 필수과목이 등록되어 있지 않아요.'),
        if (widget.courses.isNotEmpty) ...[
          LabeledField(
            label: '필수과목 분류',
            child: DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('분류 전체')),
                DropdownMenuItem(
                  value: 'MAJOR_FOUNDATION',
                  child: Text('전공 기초'),
                ),
                DropdownMenuItem(value: 'MAJOR_REQUIRED', child: Text('전공 필수')),
                DropdownMenuItem(
                  value: 'GENERAL_REQUIRED',
                  child: Text('교양 필수'),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final option in const {
                'ALL': '전체',
                'MISSING': '미이수',
                'DONE': '이수',
              }.entries)
                ChoiceChip(
                  label: Text(option.value),
                  selected: _completion == option.key,
                  onSelected: (_) => setState(() => _completion = option.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const WhitespaceWrappedText('선택한 조건에 맞는 과목이 없어요.'),
          for (final course in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WhitespaceWrappedText(
                    course.courseName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      Text(course.courseCode),
                      Text(course.categoryLabel),
                      Text(
                        course.waived
                            ? '필수 제외'
                            : course.completed
                            ? '이수 완료'
                            : '이수 필요',
                      ),
                      if (course.matchedCourseCode != null &&
                          course.matchedCourseCode != course.courseCode)
                        Text('대체 인정: ${course.matchedCourseCode}'),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _CreditRow extends StatelessWidget {
  const _CreditRow({required this.label, required this.credit});
  final String label;
  final CreditProgress credit;
  String _format(double value) => value == value.truncateToDouble()
      ? value.toInt().toString()
      : value.toString();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            WhitespaceWrappedText(
              label,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${_format(credit.completed)} / ${_format(credit.required)}학점',
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: credit.required == 0
              ? 1
              : (credit.completed / credit.required).clamp(0, 1),
          semanticsLabel:
              '$label · ${credit.met ? "충족" : "${_format(credit.remaining)}학점 남음"}',
        ),
        const SizedBox(height: 8),
        Text(
          credit.met
              ? '충족'
              : credit.remaining == 0
              ? '필수 과목 확인 필요'
              : '${_format(credit.remaining)}학점 남았어요',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _CoreGeneralSection extends StatelessWidget {
  const _CoreGeneralSection({required this.progress});
  final CoreGeneralProgress progress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WhitespaceWrappedText(
          '핵심교양 · ${progress.met ? '충족' : '이수 필요'}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        const WhitespaceWrappedText(
          '아래 두 방법 중 하나를 충족하면 돼요. 방법 간 실적은 합산하지 않아요.',
        ),
        const SizedBox(height: 12),
        WhitespaceWrappedText(
          '방법 A · 지정 과목 ${progress.designated.completedCourseCount}/4개 · ${progress.designated.met ? '충족' : '이수 필요'}',
        ),
        const WhitespaceWrappedText(
          '그래픽 디자인 이야기, 동북아와 한일관계, 지속가능성을 위한 화학 이야기, 희곡의 이해, 생활과 과학, 영화로 보는 문학세계 중 4개',
        ),
        _CreditRow(label: '방법 A 인정 학점', credit: progress.designated.credits),
        const SizedBox(height: 12),
        WhitespaceWrappedText(
          '방법 B · 서로 다른 영역 ${progress.areas.completedAreas.length}/4개 · ${progress.areas.met ? '충족' : '이수 필요'}',
        ),
        WhitespaceWrappedText(
          '${progress.areas.allowedAreas.map((area) => 'GED$area').join('·')} 중 서로 다른 4영역에서 각 1과목',
        ),
        WhitespaceWrappedText(
          '이수 영역: ${progress.areas.completedAreas.isEmpty ? '없음' : progress.areas.completedAreas.map((area) => 'GED$area').join('·')}',
        ),
        _CreditRow(label: '방법 B 인정 학점', credit: progress.areas.credits),
      ],
    ),
  );
}

class _PolicyEvaluationSection extends StatelessWidget {
  const _PolicyEvaluationSection({required this.evaluation});
  final GraduationPolicyEvaluation evaluation;
  static const _labels = {
    'FOCUS': '중점교양',
    'BASIC': '기초교양',
    'TRACK': '계열교양',
    'CORE': '핵심교양',
  };
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Divider(height: 32),
      WhitespaceWrappedText(
        '영어·교양·대체 이수',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const WhitespaceWrappedText(
        '분류별 학점과 필수 과목을 모두 충족해야 해요. 대체 과목은 같은 요건에서 한 번만 인정해요.',
      ),
      const SizedBox(height: 12),
      for (final entry in evaluation.generalCategories.entries)
        if (entry.value.required > 0)
          _CreditRow(label: _labels[entry.key]!, credit: entry.value),
      for (final english in evaluation.requirements.where(
        (r) => r.code == 'ENGLISH',
      )) ...[
        WhitespaceWrappedText('영어 · ${english.completed ? '충족' : '이수 필요'}'),
        WhitespaceWrappedText(
          '인정 과목 중 택1: ${english.acceptedCodes.join(' · ')}',
        ),
        if (english.matchedCode case final code?)
          WhitespaceWrappedText('인정된 성적: $code'),
      ],
      for (final reason in evaluation.reviewReasons) ...[
        const SizedBox(height: 8),
        WhitespaceWrappedText(
          reason,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          title: const Text('과목별 인정·필수 제외 내역'),
          tilePadding: EdgeInsets.zero,
          children: [
            for (final row in evaluation.requirements)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WhitespaceWrappedText(
                      '${row.name} · ${row.waived
                          ? '문서상 필수 제외'
                          : row.completed
                          ? '충족'
                          : '이수 필요'}',
                    ),
                    if (!row.waived)
                      WhitespaceWrappedText(
                        '인정 코드: ${row.acceptedCodes.join(' · ')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (!row.waived && row.matchedCode != null)
                      WhitespaceWrappedText(
                        '이수 성적: ${row.matchedCode}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _MultiMajorView extends StatelessWidget {
  const _MultiMajorView({required this.overview});
  final MultiMajorOverview overview;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      WhitespaceWrappedText(
        overview.requirementsMet ? '다중전공 기준 충족' : '다중전공 이수·확인 항목',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      _CreditRow(label: '총 학점 (한 번만 합산)', credit: overview.total),
      for (final reason in overview.reviewReasons)
        WhitespaceWrappedText(reason),
      if (overview.overlapCodes.isNotEmpty)
        WhitespaceWrappedText(
          '중복 인정 확인 과목: ${overview.overlapCodes.join(' · ')}',
        ),
      for (final major in overview.majors)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(),
              WhitespaceWrappedText(
                '${major.label} · ${major.departmentName}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              WhitespaceWrappedText('${major.entryYear}년 입학 기준'),
              if (major.admissionYear != null)
                WhitespaceWrappedText(
                  '다중전공 합격: ${major.admissionYear}년 ${major.admissionTerm == 'FIRST' ? '1' : '2'}학기',
                ),
              if (major.department case final credit?)
                _CreditRow(label: '전공 학점', credit: credit)
              else
                const WhitespaceWrappedText('전공 학점 기준 확인 필요'),
              if (major.general case final credit?)
                _CreditRow(label: '주전공 교양 학점', credit: credit),
              if (major.foundation case final credit?)
                if (credit.required > 0)
                  _CreditRow(label: '별도 전공기초', credit: credit),
              if (major.core case final core?)
                _CoreGeneralSection(progress: core),
              for (final reason in major.reviewReasons)
                WhitespaceWrappedText(reason),
              if (major.status == 'ADMISSION_REQUIRED')
                const WhitespaceWrappedText(
                  '내 정보 → 전공 정보에서 합격 연도·학기를 입력해 주세요.',
                ),
              if (major.prerequisites.isNotEmpty)
                Material(
                  type: MaterialType.transparency,
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('${major.label} 필수·선수과목'),
                    children: [
                      for (final row in major.prerequisites)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              WhitespaceWrappedText(
                                '${row.name} · ${row.completed ? '충족' : '이수 필요'}',
                              ),
                              WhitespaceWrappedText(
                                '인정 코드: ${row.acceptedCodes.join(' · ')}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (row.matchedCode != null)
                                WhitespaceWrappedText(
                                  '이수 성적: ${row.matchedCode}',
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}
