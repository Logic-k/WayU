import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_repository.dart';
import 'package:wayu/domain/models/region.dart';

/// 저장소. 테스트에서는 override로 교체한다.
final Provider<RegionRepository> regionRepositoryProvider =
    Provider<RegionRepository>((Ref ref) => RegionRepository());

/// 번들 지역 목록. 오프라인에서도 항상 성공해야 한다(규칙 6).
final FutureProvider<List<Region>> regionsProvider =
    FutureProvider<List<Region>>(
      (Ref ref) => ref.watch(regionRepositoryProvider).loadAll(),
    );

/// 사용자가 고른 로케일.
///
/// 초기값은 null — "아직 고르지 않음"을 뜻하며, 언어 선택 화면이 먼저 뜬다.
/// M6에서 hive_ce에 영속화한다.
class SelectedLocaleNotifier extends Notifier<AppLocale?> {
  @override
  AppLocale? build() => null;

  void select(AppLocale locale) => state = locale;

  void clear() => state = null;
}

final NotifierProvider<SelectedLocaleNotifier, AppLocale?>
selectedLocaleProvider =
    NotifierProvider<SelectedLocaleNotifier, AppLocale?>(
      SelectedLocaleNotifier.new,
    );

/// 화면 표시에 쓸 로케일. 미선택이면 한국어로 시작한다.
final Provider<AppLocale> effectiveLocaleProvider = Provider<AppLocale>(
  (Ref ref) => ref.watch(selectedLocaleProvider) ?? AppLocale.ko,
);
