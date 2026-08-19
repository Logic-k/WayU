import 'package:latlong2/latlong.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/planner/planned_course.dart';
import 'package:wayu/domain/planner/planner_request.dart';
import 'package:wayu/domain/citytour/city_tour.dart';
import 'package:wayu/domain/planner/persona.dart';
import 'package:wayu/domain/planner/visitor_profile.dart';

/// 온디바이스 규칙 기반 플래너. **항상 동작한다** — 네트워크·LLM·권한 무관.
///
/// AI 2계층 중 1계층. LLM은 설명문만 보강하며, 실패해도 이 결과가 그대로 완결된
/// 코스다(규칙 6·9). 순수 Dart라 Flutter 없이 테스트한다.
///
/// 가중치의 근거:
/// - 접근성: 시드의 `accessibility{stairs, steepGrade, wheelchair}` — 하드 필터
/// - 관심사: 시드의 `tags` — 가점
/// - 방문 성향: **관광실태조사(15056572)** 실측 — 지역별로 다른 가점
/// - 혼잡: 시드의 `crowdHint.peak` — 출발 시각과 겹치면 감점
/// - 시간: 도보 속도 + 지점당 체류로 예산을 맞춘다
class RuleBasedPlanner {
  const RuleBasedPlanner({
    this.stats = VisitorStats.empty,
    this.personas = Personas.empty,
    this.cityTour = CityTour.empty,
  });

  final VisitorStats stats;

  /// 부산관광공사 페르소나 분석(15152102). 관심사 가중치의 근거.
  final Personas personas;

  /// 부산관광공사 시티투어(15139527·15139526). 시간 예산과 휴무 안내의 근거.
  final CityTour cityTour;

  static const Distance _distance = Distance();

  /// 골목·계단이 많아 느리게 잡는다(km/h).
  static const double walkingSpeedKmh = 2.5;

  /// 지점당 기본 체류 시간(분).
  static const int dwellMinutesPerStop = 5;

  /// 사진·전망 지점은 더 머문다.
  static const int photoBonusDwellMinutes = 3;

  PlannedCourse plan({
    required Region region,
    required PlannerRequest request,
  }) {
    final List<ExcludedCheckpoint> excluded = <ExcludedCheckpoint>[];
    final List<PlannerReason> reasons = <PlannerReason>[];

    // 1) 접근성 하드 필터 — 가점으로 처리하지 않는다. 못 가는 곳을 넣으면 안 된다.
    final List<Checkpoint> reachable = <Checkpoint>[];
    for (final Checkpoint c in region.checkpoints) {
      if (_isReachable(c, request.mobility)) {
        reachable.add(c);
      } else {
        excluded.add(
          ExcludedCheckpoint(
            checkpoint: c,
            reason: ExclusionReason.mobility,
          ),
        );
      }
    }
    if (excluded.isNotEmpty) {
      reasons.add(
        PlannerReason(
          kind: PlannerReasonKind.mobility,
          detail: '${excluded.length}',
        ),
      );
    }

    if (reachable.isEmpty) {
      return PlannedCourse(
        regionId: region.id,
        stops: const <Checkpoint>[],
        estimatedMinutes: 0,
        walkingMetres: 0,
        reasons: reasons,
        excluded: excluded,
      );
    }

    // 2) 점수 계산
    final VisitorProfile? profile = stats.forRegion(region.id);
    final Persona? persona = personas.match(request.interests);
    final Map<String, double> scores = <String, double>{};
    for (final Checkpoint c in reachable) {
      scores[c.id] = _score(c, request, profile, persona);
    }
    if (persona != null) {
      reasons.add(
        PlannerReason(
          kind: PlannerReasonKind.persona,
          detail: persona.name,
          source: personas.source,
        ),
      );
    }

    if (request.interests.isNotEmpty) {
      reasons.add(
        PlannerReason(
          kind: PlannerReasonKind.interest,
          detail: request.interests.map((Interest i) => i.name).join(','),
        ),
      );
    }
    if (profile != null) {
      reasons.add(
        PlannerReason(
          kind: PlannerReasonKind.visitorProfile,
          detail:
              '${profile.topAgeGroup ?? "-"}/${profile.topSpendCategory ?? "-"}',
          source: stats.source,
        ),
      );
    }
    if (request.startHour != null) {
      final int avoided = reachable
          .where((Checkpoint c) => _isPeakAt(c, request.startHour!))
          .length;
      if (avoided > 0) {
        reasons.add(
          PlannerReason(
            kind: PlannerReasonKind.crowdAvoidance,
            detail: '$avoided',
          ),
        );
      }
    }

    // 3) 시간 예산을 정한다.
    //    시티투어로 왔다면 **사용자가 고른 값이 아니라 버스가 서 있는 시간**이
    //    예산이다. 서부산테마 노선은 감천에 60분을 준다 — 90분을 골랐더라도
    //    60분짜리 코스를 줘야 버스를 놓치지 않는다.
    int budget = request.availableMinutes;
    final CityTourRegionInfo? tour = cityTour.forRegion(region.id);
    if (request.arrivedByCityTour && tour?.freeTime != null) {
      final CityTourFreeTime ft = tour!.freeTime!;
      budget = ft.minutes;
      reasons.add(
        PlannerReason(
          kind: PlannerReasonKind.cityTourFreeTime,
          detail: '${ft.route}/${ft.minutes}',
          source: cityTour.source,
        ),
      );
    }
    if (request.weekday != null &&
        (tour?.isServed ?? false) &&
        !cityTour.runsOn(request.weekday!)) {
      reasons.add(
        PlannerReason(
          kind: PlannerReasonKind.cityTourClosed,
          detail: cityTour.closedDays.join(','),
          source: cityTour.source,
        ),
      );
    }

    //    점수 높은 순으로 후보를 넣되, 실제 경로는 지리 순서로 정렬해 걷는 거리를
    //    줄인다. 그 다음 예산을 넘으면 점수 낮은 것부터 뺀다.
    final List<Checkpoint> ranked = List<Checkpoint>.from(reachable)
      ..sort((Checkpoint a, Checkpoint b) {
        final int byScore = (scores[b.id] ?? 0).compareTo(scores[a.id] ?? 0);
        return byScore != 0 ? byScore : a.id.compareTo(b.id);
      });

    List<Checkpoint> selected = List<Checkpoint>.from(ranked);
    while (selected.length > 1) {
      final List<Checkpoint> ordered = _orderGeographically(selected);
      if (_estimateMinutes(ordered) <= budget) {
        break;
      }
      // 점수가 가장 낮은 지점을 뺀다.
      final Checkpoint drop = selected.reduce(
        (Checkpoint a, Checkpoint b) =>
            (scores[a.id] ?? 0) <= (scores[b.id] ?? 0) ? a : b,
      );
      selected.remove(drop);
      excluded.add(
        ExcludedCheckpoint(
          checkpoint: drop,
          reason: ExclusionReason.timeBudget,
        ),
      );
    }

    selected = _orderGeographically(selected);
    final double metres = _walkingMetres(selected);
    final int minutes = _estimateMinutes(selected);

    reasons.insert(
      0,
      PlannerReason(
        kind: PlannerReasonKind.timeBudget,
        detail: '${selected.length}/$budget',
      ),
    );

    return PlannedCourse(
      regionId: region.id,
      stops: selected,
      estimatedMinutes: minutes,
      walkingMetres: metres,
      reasons: reasons,
      excluded: excluded,
    );
  }

  bool _isReachable(Checkpoint c, Mobility mobility) {
    final Accessibility a = c.accessibility;
    if (mobility.requiresWheelchairAccess && !a.wheelchair) {
      return false;
    }
    if (!mobility.allowsSteepGrade && a.steepGrade) {
      return false;
    }
    final int? maxStairs = mobility.maxStairs;
    if (maxStairs != null && a.stairs > maxStairs) {
      return false;
    }
    return true;
  }

  double _score(
    Checkpoint c,
    PlannerRequest request,
    VisitorProfile? profile,
    Persona? persona,
  ) {
    double score = 1;

    // 관심사 태그 일치
    for (final Interest interest in request.interests) {
      final int hits = c.tags.where(interest.tags.contains).length;
      // 부산관광공사 페르소나 분석이 관심사별 비중을 준다. 데이터가 없으면
      // 1.0으로 두어 기존과 같게 동작한다(데이터가 빠져도 코스는 나온다).
      final double w = persona?.weightFor(interest) ?? 1.0;
      score += hits * 2.0 * (0.5 + w);
    }

    // 공공데이터 방문 성향: 젊은층 비중이 높은 지역이면 사진·전망에 가점,
    // 유통 소비가 큰 지역이면 상점·기념품에 가점.
    if (profile != null) {
      if (profile.youthShare > 0.45) {
        score += c.tags.where(<String>['photo', 'viewpoint', 'sunset'].contains).length * 1.5;
      }
      if (profile.spendShare('distribution') > 0.3) {
        score += c.tags.where(<String>['shop', 'tax-refund'].contains).length * 1.5;
      }
      if (profile.spendShare('entertainment') > 0.3) {
        score += c.tags.where(<String>['cafe', 'food', 'shop'].contains).length * 1.5;
      }
    }

    // 시작·종료 지점은 동선상 유용하므로 약한 가점
    if (c.tags.contains('start') || c.tags.contains('info')) {
      score += 1.0;
    }
    // 화장실·쉼터는 긴 코스에서 가치가 있다
    if (request.availableMinutes >= 60 &&
        (c.tags.contains('restroom') || c.tags.contains('rest'))) {
      score += 0.8;
    }

    // 혼잡 시간대와 겹치면 감점 (제외하지는 않는다 — 명소를 빼버리면 안 되므로)
    final int? startHour = request.startHour;
    if (startHour != null && _isPeakAt(c, startHour)) {
      score -= 1.0;
    }

    // 공식 좌표가 있는 지점을 살짝 우대 — 추정 좌표보다 안내 신뢰도가 높다
    if (c.coordSource.isVerified) {
      score += 0.5;
    }

    return score;
  }

  /// `crowdHint.peak`("HH:MM-HH:MM")이 [hour]를 포함하는가.
  bool _isPeakAt(Checkpoint c, int hour) {
    final List<String> parts = c.crowdHint.peak.split('-');
    if (parts.length != 2) {
      return false;
    }
    final int? from = int.tryParse(parts[0].split(':').first);
    final int? to = int.tryParse(parts[1].split(':').first);
    if (from == null || to == null) {
      return false;
    }
    return hour >= from && hour < to;
  }

  /// 지리적으로 이어지는 순서로 정렬 (최근접 이웃).
  ///
  /// 완벽한 최단 경로는 아니지만 골목 20곳 규모에서 충분하고, 결과가 **결정적**
  /// 이어야 하므로(테스트·재현성) 시작점을 고정한다.
  List<Checkpoint> _orderGeographically(List<Checkpoint> input) {
    if (input.length <= 2) {
      return List<Checkpoint>.from(input);
    }
    final List<Checkpoint> remaining = List<Checkpoint>.from(input)
      ..sort((Checkpoint a, Checkpoint b) => a.id.compareTo(b.id));

    // 시작점: 'start'/'info' 태그가 있으면 그것, 없으면 id 순 첫 번째.
    Checkpoint current = remaining.firstWhere(
      (Checkpoint c) => c.tags.contains('start') || c.tags.contains('info'),
      orElse: () => remaining.first,
    );
    remaining.remove(current);

    final List<Checkpoint> ordered = <Checkpoint>[current];
    while (remaining.isNotEmpty) {
      Checkpoint nearest = remaining.first;
      double best = _distance.as(
        LengthUnit.Meter,
        current.coord,
        nearest.coord,
      );
      for (final Checkpoint candidate in remaining.skip(1)) {
        final double d = _distance.as(
          LengthUnit.Meter,
          current.coord,
          candidate.coord,
        );
        if (d < best) {
          best = d;
          nearest = candidate;
        }
      }
      ordered.add(nearest);
      remaining.remove(nearest);
      current = nearest;
    }
    return ordered;
  }

  double _walkingMetres(List<Checkpoint> stops) {
    double total = 0;
    for (int i = 0; i < stops.length - 1; i++) {
      total += _distance.as(
        LengthUnit.Meter,
        stops[i].coord,
        stops[i + 1].coord,
      );
    }
    return total;
  }

  int _estimateMinutes(List<Checkpoint> stops) {
    if (stops.isEmpty) {
      return 0;
    }
    final double km = _walkingMetres(stops) / 1000;
    final double walkMinutes = km / walkingSpeedKmh * 60;
    int dwell = 0;
    for (final Checkpoint c in stops) {
      dwell += dwellMinutesPerStop;
      if (c.tags.contains('photo') || c.tags.contains('viewpoint')) {
        dwell += photoBonusDwellMinutes;
      }
    }
    return (walkMinutes + dwell).round();
  }
}
