import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/checkin/checkin_screen.dart';
import 'package:wayu/features/guides/guide_section.dart';
import 'package:wayu/features/map/map_screen.dart';
import 'package:wayu/features/planner/planner_screen.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 지역의 코스·체크포인트 목록. 지도(M3)·체크인(M4) 전 단계의 스모크 화면.
class CheckpointListScreen extends ConsumerWidget {
  const CheckpointListScreen({required this.regionId, super.key});

  final String regionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);
    final AsyncValue<List<Region>> regions = ref.watch(regionsProvider);

    return foldAsync<List<Region>, Widget>(
      regions,
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (Object error) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('$error')),
      ),
      data: (List<Region> data) {
        final Region region = data.firstWhere(
          (Region r) => r.id == regionId,
          orElse: () => throw StateError('알 수 없는 지역: $regionId'),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(region.name.resolve(locale)),
            actions: <Widget>[
              IconButton(
                key: const ValueKey<String>('open-planner'),
                tooltip: l10n.plannerTitle,
                icon: const Icon(Icons.auto_awesome),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) =>
                        PlannerScreen(region: region),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('open-region-map'),
                tooltip: l10n.mapSectionTitle,
                icon: const Icon(Icons.map_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) =>
                        MapScreen(regionId: region.id),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              _SectionTitle(text: l10n.coursesSectionTitle),
              for (final Course course in region.courses)
                _CourseTile(
                  course: course,
                  locale: locale,
                  regionId: region.id,
                ),
              const SizedBox(height: 16),
              // 부산관광공사 문화관광해설사의 집(15112288) — 사람 해설과 앱 해설을 잇는다.
              GuideSection(region: region),
              const SizedBox(height: 16),
              _SectionTitle(text: l10n.checkpointsSectionTitle),
              for (final Checkpoint checkpoint in region.checkpoints)
                _CheckpointTile(
                  checkpoint: checkpoint,
                  locale: locale,
                  region: region,
                ),
              const SizedBox(height: 16),
              Text(
                l10n.seedCoordNotice,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({
    required this.course,
    required this.locale,
    required this.regionId,
  });

  final Course course;
  final AppLocale locale;
  final String regionId;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final String difficultyLabel = switch (course.difficulty) {
      CourseDifficulty.easy => l10n.difficultyEasy,
      CourseDifficulty.normal => l10n.difficultyNormal,
      CourseDifficulty.hard => l10n.difficultyHard,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        key: ValueKey<String>('course-${course.id}'),
        trailing: const Icon(Icons.map_outlined),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                MapScreen(regionId: regionId, courseId: course.id),
          ),
        ),
        title: Text(course.name.resolve(locale)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 4),
            Text(course.description.resolve(locale)),
            const SizedBox(height: 6),
            Text(
              '${l10n.durationMinutes(course.durationMin)} · '
              '$difficultyLabel · '
              '${l10n.checkpointCount(course.checkpointIds.length)}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }
}

class _CheckpointTile extends StatelessWidget {
  const _CheckpointTile({
    required this.checkpoint,
    required this.locale,
    required this.region,
  });

  final Checkpoint checkpoint;
  final AppLocale locale;
  final Region region;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final Accessibility access = checkpoint.accessibility;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        key: ValueKey<String>('checkpoint-${checkpoint.id}'),
        title: Text(checkpoint.name.resolve(locale)),
        subtitle: Text(
          l10n.crowdPeakLabel(checkpoint.crowdHint.peak),
          style: Theme.of(context).textTheme.labelSmall,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(checkpoint.story.resolve(locale)),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              const Icon(Icons.qr_code_2, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  checkpoint.qrLocationHint.resolve(locale),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: ValueKey<String>('checkin-${checkpoint.id}'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) =>
                      CheckinScreen(region: region, checkpoint: checkpoint),
                ),
              ),
              icon: const Icon(Icons.how_to_reg),
              label: Text(l10n.checkinTitle),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              if (access.stairs > 0)
                Chip(
                  label: Text('${l10n.accessibilityStairs} ${access.stairs}'),
                  visualDensity: VisualDensity.compact,
                ),
              if (access.steepGrade)
                Chip(
                  label: Text(l10n.accessibilitySteep),
                  visualDensity: VisualDensity.compact,
                ),
              if (access.wheelchair)
                Chip(
                  label: Text(l10n.accessibilityWheelchair),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
