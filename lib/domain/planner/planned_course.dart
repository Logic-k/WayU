import 'package:wayu/domain/models/region.dart';

/// 플래너가 만든 코스.
///
/// `narrative`는 LLM이 채울 수 있는 **유일한 필드**다. 나머지는 전부 온디바이스
/// 규칙 기반으로 결정되며, LLM이 실패해도 이 객체 그대로 화면에 쓸 수 있다.
class PlannedCourse {
  const PlannedCourse({
    required this.regionId,
    required this.stops,
    required this.estimatedMinutes,
    required this.walkingMetres,
    required this.reasons,
    required this.excluded,
    this.narrative,
    this.narrativeSource = NarrativeSource.none,
  });

  final String regionId;

  /// 방문 순서.
  final List<Checkpoint> stops;

  /// 예상 소요 시간(분) — 도보 + 체류.
  final int estimatedMinutes;

  /// 총 도보 거리(m).
  final double walkingMetres;

  /// 왜 이 코스인지. **규칙 기반으로 만들어진 근거**이며 LLM이 만든 문장이 아니다.
  /// 화면과 pitch에서 "공공데이터가 엔진"임을 보여주는 부분.
  final List<PlannerReason> reasons;

  /// 제외된 지점과 이유 (접근성·시간). 숨기지 않고 보여준다.
  final List<ExcludedCheckpoint> excluded;

  /// LLM이 보강한 설명문. null이면 화면은 [reasons]만 보여준다.
  final String? narrative;

  final NarrativeSource narrativeSource;

  bool get isEmpty => stops.isEmpty;

  PlannedCourse withNarrative(String? text, NarrativeSource source) =>
      PlannedCourse(
        regionId: regionId,
        stops: stops,
        estimatedMinutes: estimatedMinutes,
        walkingMetres: walkingMetres,
        reasons: reasons,
        excluded: excluded,
        narrative: text,
        narrativeSource: source,
      );

  @override
  String toString() =>
      'PlannedCourse($regionId, ${stops.length}곳, $estimatedMinutes분, '
      '${walkingMetres.round()}m)';
}

enum NarrativeSource {
  /// 설명문 없음 (규칙 기반 근거만 표시)
  none,

  /// 무료 LLM이 보강
  llm,

  /// LLM 실패·쿼터소진·오프라인 → 규칙 기반으로 완결
  fallback,
}

/// 코스 선정 근거 한 줄. 데이터 출처를 함께 들고 다닌다.
class PlannerReason {
  const PlannerReason({
    required this.kind,
    required this.detail,
    this.source,
  });

  final PlannerReasonKind kind;

  /// 사람이 읽는 값(숫자·시간대 등). 로케일 문구는 UI가 붙인다.
  final String detail;

  /// 이 근거를 받치는 공공데이터 식별자.
  final String? source;

  @override
  String toString() => '${kind.name}: $detail${source == null ? '' : ' ($source)'}';
}

enum PlannerReasonKind {
  /// 가용 시간에 맞춰 지점 수를 정했다
  timeBudget,

  /// 보행 조건으로 걸러냈다
  mobility,

  /// 관심사 태그로 가중치를 줬다
  interest,

  /// 관광실태조사 방문 성향을 반영했다
  visitorProfile,

  /// 혼잡 시간대를 피했다
  crowdAvoidance,

  /// 부산관광공사 페르소나 분석으로 관심사 가중치를 잡았다
  persona,

  /// 부산관광공사 시티투어 시간표에 맞춰 시간 예산을 잡았다
  cityTourFreeTime,

  /// 오늘은 시티투어가 쉬는 날이다
  cityTourClosed,
}

class ExcludedCheckpoint {
  const ExcludedCheckpoint({required this.checkpoint, required this.reason});

  final Checkpoint checkpoint;
  final ExclusionReason reason;

  @override
  String toString() => '${checkpoint.id}: ${reason.name}';
}

enum ExclusionReason {
  /// 계단·급경사가 보행 조건에 맞지 않음
  mobility,

  /// 시간이 부족함
  timeBudget,
}
