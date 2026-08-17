import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/data/passport/passport_store.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/domain/passport/stamp_record.dart';

/// 여권 저장소. 앱에서는 [HivePassportStore]로, 테스트에서는 in-memory로 override.
///
/// 기본값을 in-memory로 두는 이유: hive가 초기화되지 않은 환경(위젯 테스트,
/// `dart run` 도구)에서 프로바이더를 읽어도 **터지지 않아야** 한다. 앱은
/// `main()`에서 hive 구현으로 덮는다.
final Provider<PassportStore> passportStoreProvider = Provider<PassportStore>(
  (Ref ref) => InMemoryPassportStore(),
);

/// 현재 여권. 스탬프를 적립하면 여기가 갱신되고 화면이 따라온다.
class PassportNotifier extends AsyncNotifier<Passport> {
  @override
  Future<Passport> build() => ref.watch(passportStoreProvider).load();

  /// 스탬프를 적립한다.
  ///
  /// 저장이 실패해도 **throw하지 않는다** — 체크인 화면이 저장 오류 때문에
  /// 깨지면 안 된다(규칙 6). 대신 결과를 돌려 화면이 사실을 말할 수 있게 한다.
  Future<StampSaveResult> collect(StampRecord stamp) async {
    final PassportStore store = ref.read(passportStoreProvider);
    final bool added;
    try {
      added = await store.add(stamp);
    } catch (_) {
      return StampSaveResult.failed;
    }
    if (!added) {
      return StampSaveResult.alreadyHad;
    }
    // 디스크를 다시 읽지 않고 메모리에서 합친다 — 화면 반응이 즉시여야 한다.
    final Passport current = state.value ?? Passport.empty;
    state = AsyncData<Passport>(current.withStamp(stamp));
    return StampSaveResult.collected;
  }

  Future<void> reset() async {
    await ref.read(passportStoreProvider).clear();
    state = AsyncData<Passport>(Passport.empty);
  }
}

/// 타입 표기를 생략한다 — `AsyncNotifierProvider`의 제네릭 별칭이
/// flutter_riverpod 3.3.2의 공개 export에서 일관되지 않다(M2에서 겪은 것과 동일).
final passportProvider =
    AsyncNotifierProvider<PassportNotifier, Passport>(PassportNotifier.new);
