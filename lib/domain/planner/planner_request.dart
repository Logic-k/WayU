import 'package:wayu/core/locale/app_locale.dart';

/// 보행 조건. 접근성 필터의 입력.
enum Mobility {
  /// 계단·급경사 상관없음
  anyStairs,

  /// 계단을 최소화하고 싶다 (유모차·무릎)
  avoidStairs,

  /// 휠체어로 갈 수 있는 곳만
  wheelchair;

  /// 이 조건에서 허용되는 계단 수 상한. null이면 제한 없음.
  int? get maxStairs => switch (this) {
    Mobility.anyStairs => null,
    Mobility.avoidStairs => 20,
    Mobility.wheelchair => 0,
  };

  bool get allowsSteepGrade => this == Mobility.anyStairs;
  bool get requiresWheelchairAccess => this == Mobility.wheelchair;
}

/// 관심사. 시드의 `tags`와 맞춰 점수를 준다.
enum Interest {
  photo(tags: <String>['photo', 'viewpoint', 'sunset', 'landmark']),
  food(tags: <String>['food', 'cafe', 'shop']),
  history(tags: <String>['history', 'museum', 'art']),
  sea(tags: <String>['sea', 'walk', 'viewpoint']),
  rest(tags: <String>['rest', 'restroom', 'cafe']);

  const Interest({required this.tags});

  /// 이 관심사가 가점을 주는 태그들.
  final List<String> tags;
}

/// 플래너 입력.
///
/// **규칙 4(LLM 프라이버시)**: 이 객체에는 좌표·기기 식별자·체크인 이력이
/// 들어가지 않는다. LLM에 보내는 것은 여기서 파생된 익명 값뿐이다.
class PlannerRequest {
  const PlannerRequest({
    required this.regionId,
    required this.availableMinutes,
    required this.mobility,
    required this.interests,
    required this.locale,
    this.startHour,
    this.arrivedByCityTour = false,
    this.weekday,
  });

  final String regionId;

  /// 쓸 수 있는 시간(분).
  final int availableMinutes;

  final Mobility mobility;
  final Set<Interest> interests;
  final AppLocale locale;

  /// 출발 시각(0~23). 주면 혼잡 시간대를 회피 가중치에 쓴다. null이면 무시.
  final int? startHour;

  /// 부산관광공사 시티투어로 왔는가.
  ///
  /// 참이면 **시간 예산을 사용자가 고른 값이 아니라 시티투어 자유시간으로 잡는다.**
  /// 서부산테마 노선은 감천에 60분을 준다 — 그 안에 버스로 돌아가야 하므로
  /// 사용자가 90분을 골랐어도 60분짜리 코스를 만들어야 한다.
  final bool arrivedByCityTour;

  /// 요일(`DateTime.weekday`, 월=1 … 일=7). 시티투어 휴무일 판단에 쓴다.
  final int? weekday;

  /// LLM에 보낼 때 쓰는 시간 구간. **분 단위 원값을 보내지 않는다** —
  /// 정밀한 값은 개인 일정을 추정할 여지를 준다.
  String get durationBucket => switch (availableMinutes) {
    < 45 => 'short',
    < 90 => 'medium',
    _ => 'long',
  };

  @override
  String toString() =>
      'PlannerRequest($regionId, ${availableMinutes}m, ${mobility.name}, '
      '${interests.map((Interest i) => i.name).join("+")})';
}
