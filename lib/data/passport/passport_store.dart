import 'package:hive_ce/hive.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/domain/passport/stamp_record.dart';

/// 여권 저장소.
///
/// **왜 인터페이스를 두는가**: `hive_ce`는 초기화된 디스크 경로를 요구한다.
/// 위젯 테스트에서 그것을 붙이면 느리고 불안정하다. 화면·컨트롤러는 이 타입에만
/// 의존하고, 테스트는 [InMemoryPassportStore]를 끼운다.
abstract class PassportStore {
  Future<Passport> load();

  /// 스탬프를 적립한다. **이미 있으면 덮지 않는다** — 첫 방문 시각이 기록이다.
  /// 실제로 새로 적립됐으면 true.
  Future<bool> add(StampRecord stamp);

  Future<void> clear();
}

/// 테스트·폴백용. 앱을 닫으면 사라진다.
class InMemoryPassportStore implements PassportStore {
  InMemoryPassportStore([List<StampRecord> initial = const <StampRecord>[]])
    : _stamps = <String, StampRecord>{
        for (final StampRecord s in initial) s.key: s,
      };

  final Map<String, StampRecord> _stamps;

  @override
  Future<Passport> load() async => Passport(_stamps.values.toList());

  @override
  Future<bool> add(StampRecord stamp) async {
    if (_stamps.containsKey(stamp.key)) {
      return false;
    }
    _stamps[stamp.key] = stamp;
    return true;
  }

  @override
  Future<void> clear() async => _stamps.clear();
}

const String kPassportBoxName = 'wayu_passport';

/// hive_ce 구현 — `Box<Map>`에 JSON Map을 넣는다(D-04, 코드 생성 없음).
///
/// 키는 `regionId/checkpointId`라서 같은 지점을 다시 찍어도 행이 늘지 않는다.
class HivePassportStore implements PassportStore {
  HivePassportStore({required this.boxName});

  final String boxName;

  Future<Box<Map<dynamic, dynamic>>> _box() =>
      Hive.isBoxOpen(boxName)
      ? Future<Box<Map<dynamic, dynamic>>>.value(
          Hive.box<Map<dynamic, dynamic>>(boxName),
        )
      : Hive.openBox<Map<dynamic, dynamic>>(boxName);

  @override
  Future<Passport> load() async {
    final Box<Map<dynamic, dynamic>> box = await _box();
    final List<StampRecord> stamps = <StampRecord>[];
    for (final Map<dynamic, dynamic> raw in box.values) {
      try {
        stamps.add(StampRecord.fromJson(raw.cast<String, dynamic>()));
      } catch (_) {
        // 한 행이 깨졌다고 여권 전체를 버리지 않는다. 나머지는 살린다.
        // (스키마가 바뀌었거나 부분 기록된 경우)
      }
    }
    return Passport(stamps);
  }

  @override
  Future<bool> add(StampRecord stamp) async {
    final Box<Map<dynamic, dynamic>> box = await _box();
    if (box.containsKey(stamp.key)) {
      return false;
    }
    await box.put(stamp.key, stamp.toJson());
    return true;
  }

  @override
  Future<void> clear() async {
    final Box<Map<dynamic, dynamic>> box = await _box();
    await box.clear();
  }
}
