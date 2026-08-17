import 'package:wayu/domain/passport/stamp_record.dart';

/// 스탬프 적립을 시도한 결과.
///
/// **"이미 있었다"와 "저장 실패"를 구분한다** — 화면이 같은 문구로 뭉개면
/// 사용자는 스탬프가 남았는지 알 수 없다(규칙 7).
enum StampSaveResult {
  /// 새로 적립됐다
  collected,

  /// 이미 가지고 있었다 (재방문)
  alreadyHad,

  /// 저장에 실패했다 — 체크인 판정 자체는 유효하다
  failed,
}

/// 모아둔 스탬프 전체. **순수 Dart**(Flutter 임포트 금지).
///
/// 진행률·완주 판정은 여기서만 계산한다 — 화면이 세는 방식과 인증서가 세는
/// 방식이 갈리면 "완주했는데 인증서가 안 나온다"는 종류의 버그가 생긴다.
class Passport {
  Passport(List<StampRecord> stamps)
    : _byKey = <String, StampRecord>{
        for (final StampRecord s in stamps) s.key: s,
      };

  const Passport._(this._byKey);

  static const Passport empty = Passport._(<String, StampRecord>{});

  final Map<String, StampRecord> _byKey;

  /// 적립 시각 오름차순. 화면 순서를 여기서 고정한다.
  List<StampRecord> get all {
    final List<StampRecord> list = _byKey.values.toList();
    list.sort((StampRecord a, StampRecord b) => a.at.compareTo(b.at));
    return List<StampRecord>.unmodifiable(list);
  }

  int get count => _byKey.length;

  bool get isEmpty => _byKey.isEmpty;

  bool has(String regionId, String checkpointId) =>
      _byKey.containsKey('$regionId/$checkpointId');

  StampRecord? stampFor(String regionId, String checkpointId) =>
      _byKey['$regionId/$checkpointId'];

  /// 이 지역에서 모은 스탬프.
  List<StampRecord> forRegion(String regionId) => List<StampRecord>.unmodifiable(
    all.where((StampRecord s) => s.regionId == regionId),
  );

  int countForRegion(String regionId) =>
      _byKey.values.where((StampRecord s) => s.regionId == regionId).length;

  /// [checkpointIds] 전부를 모았는가.
  ///
  /// 코스 완주와 지역 완주를 같은 함수로 판정한다 — 부르는 쪽이 대상 id 목록만
  /// 바꾼다. 빈 목록은 완주가 아니다(코스가 비어 있으면 완주할 것이 없다).
  bool hasAll(String regionId, Iterable<String> checkpointIds) {
    final List<String> ids = checkpointIds.toList(growable: false);
    if (ids.isEmpty) {
      return false;
    }
    return ids.every((String id) => has(regionId, id));
  }

  /// [checkpointIds] 중 모은 개수.
  int progress(String regionId, Iterable<String> checkpointIds) =>
      checkpointIds.where((String id) => has(regionId, id)).length;

  /// [checkpointIds]를 전부 모은 시각(= 마지막 스탬프). 미완주면 null.
  DateTime? completedAt(String regionId, Iterable<String> checkpointIds) {
    final List<String> ids = checkpointIds.toList(growable: false);
    if (!hasAll(regionId, ids)) {
      return null;
    }
    DateTime latest = _byKey['$regionId/${ids.first}']!.at;
    for (final String id in ids.skip(1)) {
      final DateTime at = _byKey['$regionId/$id']!.at;
      if (at.isAfter(latest)) {
        latest = at;
      }
    }
    return latest;
  }

  Passport withStamp(StampRecord stamp) {
    // 이미 있으면 **먼저 찍은 시각을 지킨다** — 다시 방문해도 첫 방문이 기록이다.
    if (_byKey.containsKey(stamp.key)) {
      return this;
    }
    return Passport._(<String, StampRecord>{..._byKey, stamp.key: stamp});
  }
}
