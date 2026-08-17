import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_repository.dart';
import 'package:wayu/data/settings/settings_store.dart';
import 'package:wayu/domain/models/region.dart';

/// 저장소. 테스트에서는 override로 교체한다.
final Provider<RegionRepository> regionRepositoryProvider =
    Provider<RegionRepository>((Ref ref) => RegionRepository());

/// 번들 지역 목록. 오프라인에서도 항상 성공해야 한다(규칙 6).
final FutureProvider<List<Region>> regionsProvider =
    FutureProvider<List<Region>>(
      (Ref ref) => ref.watch(regionRepositoryProvider).loadAll(),
    );

/// 앱 설정 저장소. 앱에서는 hive 구현으로 override한다.
///
/// 기본값을 in-memory로 두는 이유: hive가 초기화되지 않은 환경(위젯 테스트,
/// `dart run` 도구)에서도 프로바이더를 읽을 수 있어야 한다.
final Provider<SettingsStore> settingsStoreProvider = Provider<SettingsStore>(
  (Ref ref) => InMemorySettingsStore(),
);

/// 사용자가 고른 로케일.
///
/// 초기값은 null — "아직 고르지 않음"을 뜻하며, 언어 선택 화면이 먼저 뜬다.
///
/// **저장소를 동기적으로 읽지 않는다**: `build()`는 동기라서 디스크를 기다릴 수
/// 없다. 그래서 null로 시작해 언어 선택 화면을 띄우고, 저장된 값이 도착하면
/// 갱신한다. 저장값이 있으면 선택 화면이 한 프레임 스쳐 지나간다 — 스플래시가
/// 그 구간을 덮으므로 사용자에게는 보이지 않는다.
/// (동기 로드를 위해 앱 시작을 붙잡으면 규칙 6의 "즉시 동작"과 어긋난다)
class SelectedLocaleNotifier extends Notifier<AppLocale?> {
  @override
  AppLocale? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    try {
      final AppLocale? saved = await ref
          .read(settingsStoreProvider)
          .loadLocale();
      // 그 사이 사용자가 직접 골랐으면 그 선택을 이긴다고 보지 않는다.
      if (saved != null && state == null) {
        state = saved;
      }
    } catch (_) {
      // 설정을 못 읽어도 앱은 떠야 한다 — 언어 선택 화면이 그대로 남는다.
    }
  }

  void select(AppLocale locale) {
    state = locale;
    // 저장 실패는 무시한다. 이번 세션의 선택은 이미 반영됐다.
    ref.read(settingsStoreProvider).saveLocale(locale).catchError((Object _) {});
  }

  void clear() {
    state = null;
    ref.read(settingsStoreProvider).clearLocale().catchError((Object _) {});
  }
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
