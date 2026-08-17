import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/regions/checkpoint_list_screen.dart';
import 'package:wayu/features/passport/passport_screen.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 지역 목록. M1의 스모크 화면 — 시드 JSON이 4로케일로 살아 있음을 보여준다.
class RegionListScreen extends ConsumerWidget {
  const RegionListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);
    final AsyncValue<List<Region>> regions = ref.watch(regionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.regionListTitle),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('open-passport'),
            tooltip: l10n.passportTitle,
            icon: const Icon(Icons.approval),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const PassportScreen(),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey<String>('change-language'),
            tooltip: l10n.languageSelectTitle,
            icon: const Icon(Icons.translate),
            onPressed: () => ref.read(selectedLocaleProvider.notifier).clear(),
          ),
        ],
      ),
      // when()이 아니라 foldAsync — Riverpod 3의 "loading + error" 상태에서
      // 오류가 가려지는 것을 막는다 (lib/core/ui/async_view.dart 참조).
      body: foldAsync<List<Region>, Widget>(
        regions,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error) => _ErrorView(error: error),
        data: (List<Region> data) => ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            for (final Region region in data)
              _RegionCard(region: region, locale: locale),
            const SizedBox(height: 16),
            Text(
              l10n.dataAttribution,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.offlineReadyNotice,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _RegionCard extends StatelessWidget {
  const _RegionCard({required this.region, required this.locale});

  final Region region;
  final AppLocale locale;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: ValueKey<String>('region-${region.id}'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                CheckpointListScreen(regionId: region.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                region.name.resolve(locale),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                region.districtName.resolve(locale),
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 8),
              Text(
                region.description.resolve(locale),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  Chip(
                    label: Text(l10n.checkpointCount(region.checkpoints.length)),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(l10n.courseCount(region.courses.length)),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(Icons.error_outline, size: 48),
          const SizedBox(height: 16),
          // 데이터가 깨졌으면 숨기지 않고 그대로 보여준다(개발 단계 조기 발견).
          Text('$error', textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
