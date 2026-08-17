import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/guides/guide_repository.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/guides/guide_house.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 지역 화면의 「문화관광해설」 섹션.
///
/// 데이터: **부산관광공사** 문화관광해설사의 집 (공공데이터포털 15112288).
///
/// **없는 것도 보여준다.** 흰여울(영도구)에는 걸어갈 거리에 해설사의 집이 없고,
/// 감천에는 있지만 **중국어 안내를 제공하지 않는다.** 이 사실을 숨기면 사용자는
/// 현장에서 헛걸음하고, 앱이 4로케일 해설을 제공하는 이유도 드러나지 않는다(규칙 7).
class GuideSection extends ConsumerWidget {
  const GuideSection({required this.region, super.key});

  final Region region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);

    // 로딩·실패 시에는 섹션을 아예 그리지 않는다 — 부가 정보이므로
    // 화면을 스피너나 오류로 어지럽히지 않는다.
    return foldAsync<GuideHouses, Widget>(
      ref.watch(guideHousesProvider),
      loading: () => const SizedBox.shrink(),
      error: (Object _) => const SizedBox.shrink(),
      data: (GuideHouses data) {
        if (data.houses.isEmpty) {
          return const SizedBox.shrink();
        }
        final LatLng from = region.bounds.center;
        return _Body(
          near: data.near(from),
          from: from,
          locale: locale,
          l10n: l10n,
          sourceLabel: l10n.guideSourceNote,
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.near,
    required this.from,
    required this.locale,
    required this.l10n,
    required this.sourceLabel,
  });

  final List<GuideHouse> near;
  final LatLng from;
  final AppLocale locale;
  final AppL10n l10n;
  final String sourceLabel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Card(
      key: const ValueKey<String>('guide-section'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.record_voice_over, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  l10n.guideSectionTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (near.isEmpty)
              // 해설사의 집이 없는 지역(흰여울). 사실을 말하고 대안을 제시한다.
              Row(
                key: const ValueKey<String>('guide-none'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.info_outline, size: 14, color: scheme.outline),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.guideNone,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              )
            else
              for (final GuideHouse h in near)
                _GuideTile(
                  house: h,
                  from: from,
                  locale: locale,
                  l10n: l10n,
                ),
            const SizedBox(height: 10),
            Text(
              sourceLabel,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideTile extends StatelessWidget {
  const _GuideTile({
    required this.house,
    required this.from,
    required this.locale,
    required this.l10n,
  });

  final GuideHouse house;
  final LatLng from;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool ok = house.supportsLocale(locale);
    final List<String> hours = house.summerHours;

    return Padding(
      key: ValueKey<String>('guide-${house.name}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(house.name, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 2),
          Text(
            <String>[
              l10n.guideDistance(house.distanceTo(from).round()),
              if (hours.length >= 2) l10n.guideHours(hours.first, hours.last),
              // 휴무일은 로케일 언어로 옮긴다 — 원본은 한국어만 준다.
              if (house.closedDays.isNotEmpty)
                l10n.guideClosed(house.closedDaysIn(locale)),
            ].join(' · '),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 4),
          // **핵심 정보**: 내 언어로 해설을 받을 수 있는지.
          Row(
            key: ValueKey<String>('guide-lang-${ok ? 'ok' : 'no'}'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                ok ? Icons.check_circle_outline : Icons.translate,
                size: 14,
                color: ok ? scheme.primary : scheme.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  ok ? l10n.guideLangOk : l10n.guideLangNo,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
