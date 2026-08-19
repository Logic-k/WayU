import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/planner/planned_course.dart';
import 'package:wayu/domain/planner/planner_request.dart';
import 'package:wayu/domain/planner/planner_service.dart';
import 'package:wayu/features/checkin/checkin_screen.dart';
import 'package:wayu/features/planner/planner_providers.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 조건 입력 → 코스 생성 화면.
///
/// AI 2계층 중 1계층(규칙 기반)이 코스를 결정하고, 2계층(LLM)은 설명문만 붙인다.
/// LLM이 없거나 실패하면 근거 목록만 보이고 코스는 그대로 쓸 수 있다.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({required this.region, super.key});

  final Region region;

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  int _minutes = 60;
  Mobility _mobility = Mobility.anyStairs;
  final Set<Interest> _interests = <Interest>{Interest.photo};

  PlannedCourse? _course;
  bool _running = false;

  Future<void> _generate() async {
    final AppLocale locale = ref.read(effectiveLocaleProvider);
    setState(() => _running = true);
    try {
      final PlannerService service = await ref.read(
        plannerServiceProvider.future,
      );
      final PlannedCourse course = await service.createCourse(
        region: widget.region,
        request: PlannerRequest(
          regionId: widget.region.id,
          availableMinutes: _minutes,
          mobility: _mobility,
          interests: _interests,
          locale: locale,
          startHour: DateTime.now().hour,
        ),
      );
      // 모델이 언어 지시를 무시했으면 설명문을 버린다 — 엉뚱한 언어를 붙이지 않는다.
      final String? narrative = course.narrative;
      final PlannedCourse checked =
          narrative != null &&
              !NarrativeLanguageCheck.looksRight(narrative, locale)
          ? course.withNarrative(null, NarrativeSource.fallback)
          : course;
      if (mounted) {
        setState(() => _course = checked);
      }
    } finally {
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.plannerTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(
            widget.region.name.resolve(locale),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          _MinutesField(
            minutes: _minutes,
            l10n: l10n,
            onChanged: (int v) => setState(() => _minutes = v),
          ),
          const SizedBox(height: 16),
          _MobilityField(
            value: _mobility,
            l10n: l10n,
            onChanged: (Mobility v) => setState(() => _mobility = v),
          ),
          const SizedBox(height: 16),
          _InterestField(
            selected: _interests,
            l10n: l10n,
            onToggle: (Interest i) => setState(() {
              if (!_interests.remove(i)) {
                _interests.add(i);
              }
            }),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey<String>('generate-course'),
              onPressed: _running ? null : _generate,
              icon: _running
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(l10n.plannerGenerate),
            ),
          ),
          const SizedBox(height: 24),
          if (_course case final PlannedCourse course)
            _CourseResult(
              course: course,
              region: widget.region,
              locale: locale,
              l10n: l10n,
            ),
        ],
      ),
    );
  }
}

class _MinutesField extends StatelessWidget {
  const _MinutesField({
    required this.minutes,
    required this.l10n,
    required this.onChanged,
  });

  final int minutes;
  final AppL10n l10n;
  final ValueChanged<int> onChanged;

  static const List<int> options = <int>[30, 45, 60, 90, 120];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(l10n.plannerTimeLabel, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: <Widget>[
          for (final int m in options)
            ChoiceChip(
              key: ValueKey<String>('minutes-$m'),
              label: Text(l10n.durationMinutes(m)),
              selected: minutes == m,
              onSelected: (_) => onChanged(m),
            ),
        ],
      ),
    ],
  );
}

class _MobilityField extends StatelessWidget {
  const _MobilityField({
    required this.value,
    required this.l10n,
    required this.onChanged,
  });

  final Mobility value;
  final AppL10n l10n;
  final ValueChanged<Mobility> onChanged;

  String _label(Mobility m) => switch (m) {
    Mobility.anyStairs => l10n.plannerMobilityAny,
    Mobility.avoidStairs => l10n.plannerMobilityAvoidStairs,
    Mobility.wheelchair => l10n.plannerMobilityWheelchair,
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        l10n.plannerMobilityLabel,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          for (final Mobility m in Mobility.values)
            ChoiceChip(
              key: ValueKey<String>('mobility-${m.name}'),
              label: Text(_label(m)),
              selected: value == m,
              onSelected: (_) => onChanged(m),
            ),
        ],
      ),
    ],
  );
}

class _InterestField extends StatelessWidget {
  const _InterestField({
    required this.selected,
    required this.l10n,
    required this.onToggle,
  });

  final Set<Interest> selected;
  final AppL10n l10n;
  final ValueChanged<Interest> onToggle;

  String _label(Interest i) => switch (i) {
    Interest.photo => l10n.plannerInterestPhoto,
    Interest.food => l10n.plannerInterestFood,
    Interest.history => l10n.plannerInterestHistory,
    Interest.sea => l10n.plannerInterestSea,
    Interest.rest => l10n.plannerInterestRest,
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        l10n.plannerInterestLabel,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          for (final Interest i in Interest.values)
            FilterChip(
              key: ValueKey<String>('interest-${i.name}'),
              label: Text(_label(i)),
              selected: selected.contains(i),
              onSelected: (_) => onToggle(i),
            ),
        ],
      ),
    ],
  );
}

class _CourseResult extends ConsumerWidget {
  const _CourseResult({
    required this.course,
    required this.region,
    required this.locale,
    required this.l10n,
  });

  final PlannedCourse course;
  final Region region;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (course.isEmpty) {
      return Card(
        key: const ValueKey<String>('course-empty'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              const Icon(Icons.sentiment_dissatisfied),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.plannerNoResult)),
            ],
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey<String>('course-result'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.plannerResultSummary(
            course.stops.length,
            course.estimatedMinutes,
            course.walkingMetres.round(),
          ),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        // LLM 설명문 — 없으면 **왜 없는지**를 한 줄로 밝힌다.
        //
        // 예전에는 그냥 블록을 빼서, 사용자는 AI 문장이 원래 없는 기능인지
        // 실패한 것인지 알 수 없었다(규칙 7 위반, 실기 확인 R-06).
        if (course.narrative case final String narrative)
          Card(
            key: const ValueKey<String>('course-narrative'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(narrative),
                  const SizedBox(height: 6),
                  Text(
                    l10n.plannerNarrativeByAi,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          )
        else
          _NarrativeAbsentNote(
            // LLM을 아예 안 쓰는 빌드인지, 쓰려다 못 받은 것인지를 구분한다.
            llmEnabled: ref.watch(llmEnabledProvider),
            l10n: l10n,
          ),
        const SizedBox(height: 8),
        _ReasonList(course: course, l10n: l10n),
        const SizedBox(height: 12),
        for (int i = 0; i < course.stops.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              key: ValueKey<String>('planned-${course.stops[i].id}'),
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(course.stops[i].name.resolve(locale)),
              subtitle: Text(
                l10n.crowdPeakLabel(course.stops[i].crowdHint.peak),
              ),
              trailing: const Icon(Icons.how_to_reg),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => CheckinScreen(
                    region: region,
                    checkpoint: course.stops[i],
                  ),
                ),
              ),
            ),
          ),
        if (course.excluded.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          _ExcludedList(course: course, locale: locale, l10n: l10n),
        ],
      ],
    );
  }
}

/// AI 설명문이 없는 이유를 밝힌다. **오류로 띄우지 않는다** — 코스는 정상이고
/// 설명문만 없는 상태이므로, 사용자를 불안하게 만들지 않는 톤을 쓴다.
class _NarrativeAbsentNote extends StatelessWidget {
  const _NarrativeAbsentNote({required this.llmEnabled, required this.l10n});

  final bool llmEnabled;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) => Padding(
    key: ValueKey<String>(
      llmEnabled ? 'narrative-failed' : 'narrative-off',
    ),
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          llmEnabled ? Icons.cloud_off : Icons.rule,
          size: 14,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            llmEnabled
                ? l10n.plannerNarrativeFailed
                : l10n.plannerNarrativeOff,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}

/// 코스 선정 근거. **규칙 기반으로 만들어진 사실**이며 LLM 문장이 아니다.
class _ReasonList extends StatelessWidget {
  const _ReasonList({required this.course, required this.l10n});

  final PlannedCourse course;
  final AppL10n l10n;

  String? _text(PlannerReason r) => switch (r.kind) {
    PlannerReasonKind.timeBudget => null, // 요약에 이미 있다
    PlannerReasonKind.mobility => l10n.plannerReasonMobility(
      int.tryParse(r.detail) ?? 0,
    ),
    PlannerReasonKind.interest => l10n.plannerReasonInterest,
    PlannerReasonKind.visitorProfile => l10n.plannerReasonVisitorProfile,
    PlannerReasonKind.crowdAvoidance => l10n.plannerReasonCrowd(
      int.tryParse(r.detail) ?? 0,
    ),
    // 아래 셋은 부산관광공사 데이터가 코스에 직접 개입한 자리다.
    PlannerReasonKind.persona => l10n.plannerReasonPersona(r.detail),
    PlannerReasonKind.cityTourFreeTime => _cityTourFreeText(r.detail),
    PlannerReasonKind.cityTourClosed => l10n.plannerReasonCityTourClosed(
      r.detail.replaceAll(',', ', '),
    ),
  };

  /// detail은 `노선명/분` 형태다. 형식이 어긋나면 문장을 만들지 않는다.
  String? _cityTourFreeText(String detail) {
    final List<String> parts = detail.split('/');
    if (parts.length != 2) {
      return null;
    }
    final int? minutes = int.tryParse(parts[1]);
    if (minutes == null) {
      return null;
    }
    return l10n.plannerReasonCityTourFree(parts[0], minutes);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> rows = <Widget>[];
    for (final PlannerReason r in course.reasons) {
      final String? text = _text(r);
      if (text == null) {
        continue;
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.check, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  r.source == null ? text : '$text (${r.source})',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      key: const ValueKey<String>('course-reasons'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }
}

class _ExcludedList extends StatelessWidget {
  const _ExcludedList({
    required this.course,
    required this.locale,
    required this.l10n,
  });

  final PlannedCourse course;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final List<ExcludedCheckpoint> byMobility = course.excluded
        .where((ExcludedCheckpoint e) => e.reason == ExclusionReason.mobility)
        .toList();
    if (byMobility.isEmpty) {
      return const SizedBox.shrink();
    }
    return ExpansionTile(
      key: const ValueKey<String>('course-excluded'),
      title: Text(
        l10n.plannerExcludedTitle(byMobility.length),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      children: <Widget>[
        for (final ExcludedCheckpoint e in byMobility)
          ListTile(
            dense: true,
            leading: const Icon(Icons.block, size: 18),
            title: Text(e.checkpoint.name.resolve(locale)),
            subtitle: Text(
              l10n.plannerExcludedMobility(
                e.checkpoint.accessibility.stairs,
              ),
            ),
          ),
      ],
    );
  }
}
