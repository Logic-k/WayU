/// 스탬프 한 개 — "이 지점에 갔다"는 사실.
///
/// **순수 Dart다**(Flutter 임포트 금지 — `tool/` CLI가 `dart run`으로 돌아야 한다).
///
/// 저장 형식은 코드 생성 없이 JSON Map이다(D-04). `hive_ce`의 어댑터 생성을
/// 도입하면 스키마 변경마다 build_runner가 필요해지는데, 여권 모델은 필드가
/// 적고 변경도 드물어 그 비용이 아깝다.
library;

/// 무엇으로 확인했는가. 규칙 5에 따라 두 경로는 **동급**이다.
enum StampMethod {
  /// GPS 반경 안 + 정확도 신뢰 가능
  gps,

  /// 현장 QR 스캔
  qr;

  static StampMethod fromName(String name) => values.firstWhere(
    (StampMethod m) => m.name == name,
    // 알 수 없는 값은 버리지 않고 qr로 읽는다 — 저장된 스탬프를 잃는 것이
    // 잘못된 방법 표기보다 나쁘다.
    orElse: () => StampMethod.qr,
  );
}

class StampRecord {
  const StampRecord({
    required this.regionId,
    required this.checkpointId,
    required this.at,
    required this.method,
  });

  factory StampRecord.fromJson(Map<String, dynamic> json) => StampRecord(
    regionId: json['regionId'] as String,
    checkpointId: json['checkpointId'] as String,
    at: DateTime.parse(json['at'] as String),
    method: StampMethod.fromName(json['method'] as String),
  );

  final String regionId;
  final String checkpointId;

  /// 적립 시각. UTC로 저장한다 — 기기 시간대가 바뀌어도 순서가 유지된다.
  final DateTime at;

  final StampMethod method;

  /// 저장 키. 같은 지점을 두 번 찍어도 **한 개**로 유지된다.
  String get key => '$regionId/$checkpointId';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'regionId': regionId,
    'checkpointId': checkpointId,
    'at': at.toUtc().toIso8601String(),
    'method': method.name,
  };

  @override
  bool operator ==(Object other) =>
      other is StampRecord &&
      other.regionId == regionId &&
      other.checkpointId == checkpointId &&
      other.at.isAtSameMomentAs(at) &&
      other.method == method;

  @override
  int get hashCode => Object.hash(regionId, checkpointId, at, method);

  @override
  String toString() => 'StampRecord($key, ${method.name}, $at)';
}
