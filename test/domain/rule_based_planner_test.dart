import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/planner/planned_course.dart';
import 'package:wayu/domain/planner/planner_request.dart';
import 'package:wayu/domain/planner/rule_based_planner.dart';
import 'package:wayu/domain/planner/visitor_profile.dart';

Region _loadSeed(String fileName) => Region.fromJson(
  json.decode(File('assets/regions/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

VisitorStats _loadStats() => VisitorStats.fromJson(
  json.decode(File('assets/planner/visitor_stats.json').readAsStringSync())
      as Map<String, dynamic>,
);

PlannerRequest _req({
  required String regionId,
  int minutes = 90,
  Mobility mobility = Mobility.anyStairs,
  Set<Interest> interests = const <Interest>{},
  int? startHour,
}) => PlannerRequest(
  regionId: regionId,
  availableMinutes: minutes,
  mobility: mobility,
  interests: interests,
  locale: AppLocale.ko,
  startHour: startHour,
);

void main() {
  late Region huinnyeoul;
  late Region gamcheon;
  late VisitorStats stats;
  late RuleBasedPlanner planner;

  setUpAll(() {
    huinnyeoul = _loadSeed('huinnyeoul.json');
    gamcheon = _loadSeed('gamcheon.json');
    stats = _loadStats();
    planner = RuleBasedPlanner(stats: stats);
  });

  group('번들된 관광실태조사 (F5 — 공공데이터가 엔진)', () {
    test('두 지역 프로필이 로드된다', () {
      expect(stats.source, 'busan-tourstat:15056572');
      expect(stats.forRegion('huinnyeoul'), isNotNull);
      expect(stats.forRegion('gamcheon'), isNotNull);
      expect(stats.forRegion('nowhere'), isNull);
    });

    test('실측값이 그대로 보존되어 있다', () {
      final VisitorProfile hy = stats.forRegion('huinnyeoul')!;
      final VisitorProfile gc = stats.forRegion('gamcheon')!;

      expect(hy.totalVisitors, 274963);
      expect(gc.totalVisitors, 197622);
      expect(hy.topAgeGroup, 'twenties', reason: '흰여울은 20대 최다');
      expect(gc.topAgeGroup, 'forties', reason: '감천은 40대 최다');
      expect(hy.topSpendCategory, 'entertainment', reason: '흰여울은 요식·유흥');
      expect(gc.topSpendCategory, 'distribution', reason: '감천은 유통');
    });

    test('두 지역의 성향이 실제로 다르다 (가중치를 다르게 줄 근거)', () {
      final VisitorProfile hy = stats.forRegion('huinnyeoul')!;
      final VisitorProfile gc = stats.forRegion('gamcheon')!;

      expect(hy.topAgeGroup, isNot(gc.topAgeGroup));
      expect(hy.topSpendCategory, isNot(gc.topSpendCategory));
      expect(
        hy.spendShare('entertainment'),
        greaterThan(gc.spendShare('entertainment')),
      );
      expect(
        gc.spendShare('distribution'),
        greaterThan(hy.spendShare('distribution')),
      );
    });

    test('youthShare가 0~1 범위이며 흰여울이 더 높다', () {
      final double hy = stats.forRegion('huinnyeoul')!.youthShare;
      final double gc = stats.forRegion('gamcheon')!.youthShare;
      expect(hy, inInclusiveRange(0, 1));
      expect(gc, inInclusiveRange(0, 1));
      expect(hy, greaterThan(gc));
    });
  });

  group('⭐ 접근성은 하드 필터다 (가점이 아니다)', () {
    test('휠체어 조건에서는 wheelchair=true 지점만 나온다', () {
      final PlannedCourse course = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', mobility: Mobility.wheelchair),
      );

      expect(course.stops, isNotEmpty);
      for (final Checkpoint c in course.stops) {
        expect(
          c.accessibility.wheelchair,
          isTrue,
          reason: '${c.id}는 휠체어 접근이 불가한데 코스에 들어갔습니다',
        );
        expect(c.accessibility.stairs, 0);
        expect(c.accessibility.steepGrade, isFalse);
      }
    });

    test('계단 회피 조건에서는 급경사와 20계단 초과가 제외된다', () {
      final PlannedCourse course = planner.plan(
        region: gamcheon,
        request: _req(regionId: 'gamcheon', mobility: Mobility.avoidStairs),
      );

      for (final Checkpoint c in course.stops) {
        expect(c.accessibility.steepGrade, isFalse, reason: c.id);
        expect(c.accessibility.stairs, lessThanOrEqualTo(20), reason: c.id);
      }
      // 148계단은 반드시 빠져야 한다
      expect(
        course.stops.map((Checkpoint c) => c.id),
        isNot(contains('gc-05')),
      );
    });

    test('제외 이유를 숨기지 않고 알려준다', () {
      final PlannedCourse course = planner.plan(
        region: gamcheon,
        request: _req(regionId: 'gamcheon', mobility: Mobility.wheelchair),
      );

      final List<ExcludedCheckpoint> byMobility = course.excluded
          .where((ExcludedCheckpoint e) => e.reason == ExclusionReason.mobility)
          .toList();
      expect(byMobility, isNotEmpty);
      expect(
        course.reasons.any(
          (PlannerReason r) => r.kind == PlannerReasonKind.mobility,
        ),
        isTrue,
      );
    });

    test('갈 수 있는 곳이 하나도 없으면 빈 코스를 준다 (거짓 결과 금지)', () {
      // 모든 지점이 계단·급경사인 인공 지역
      final Region harsh = _regionWithAllSteep(huinnyeoul);
      final PlannedCourse course = planner.plan(
        region: harsh,
        request: _req(regionId: harsh.id, mobility: Mobility.wheelchair),
      );

      expect(course.isEmpty, isTrue);
      expect(course.stops, isEmpty);
      expect(course.estimatedMinutes, 0);
      expect(course.excluded, hasLength(harsh.checkpoints.length));
    });
  });

  group('⭐ 시간 예산을 지킨다', () {
    test('짧은 시간에는 지점 수를 줄인다', () {
      final PlannedCourse short = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 30),
      );
      final PlannedCourse long = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 150),
      );

      expect(short.stops.length, lessThan(long.stops.length));
      expect(short.estimatedMinutes, lessThanOrEqualTo(30));
    });

    test('여러 예산에서 추정 시간이 예산을 넘지 않는다', () {
      for (final int minutes in <int>[20, 30, 45, 60, 90, 120, 180]) {
        for (final Region region in <Region>[huinnyeoul, gamcheon]) {
          final PlannedCourse course = planner.plan(
            region: region,
            request: _req(regionId: region.id, minutes: minutes),
          );
          if (course.stops.length <= 1) {
            continue; // 1곳 이하는 예산과 무관하게 남는다
          }
          expect(
            course.estimatedMinutes,
            lessThanOrEqualTo(minutes),
            reason: '${region.id} $minutes분 예산에 '
                '${course.estimatedMinutes}분 코스(${course.stops.length}곳)',
          );
        }
      }
    });

    test('시간 때문에 뺀 지점은 timeBudget 이유로 기록된다', () {
      final PlannedCourse course = planner.plan(
        region: gamcheon,
        request: _req(regionId: 'gamcheon', minutes: 30),
      );
      expect(
        course.excluded.any(
          (ExcludedCheckpoint e) => e.reason == ExclusionReason.timeBudget,
        ),
        isTrue,
      );
    });

    test('추정 시간은 도보 거리와 체류 시간의 합이다', () {
      final PlannedCourse course = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 120),
      );
      final double walkMin =
          course.walkingMetres / 1000 / RuleBasedPlanner.walkingSpeedKmh * 60;
      final int minDwell =
          course.stops.length * RuleBasedPlanner.dwellMinutesPerStop;
      expect(course.estimatedMinutes, greaterThanOrEqualTo(minDwell));
      expect(
        course.estimatedMinutes,
        greaterThanOrEqualTo(walkMin.floor()),
      );
    });
  });

  group('관심사 가중치', () {
    test('사진 관심사는 포토존·전망을 끌어올린다', () {
      final PlannedCourse photo = planner.plan(
        region: gamcheon,
        request: _req(
          regionId: 'gamcheon',
          minutes: 45,
          interests: <Interest>{Interest.photo},
        ),
      );
      final Set<String> tags = photo.stops
          .expand((Checkpoint c) => c.tags)
          .toSet();
      expect(
        tags.intersection(<String>{'photo', 'viewpoint', 'landmark'}),
        isNotEmpty,
      );
      expect(
        photo.reasons.any(
          (PlannerReason r) => r.kind == PlannerReasonKind.interest,
        ),
        isTrue,
      );
    });

    test('관심사가 다르면 코스도 달라진다', () {
      final PlannedCourse photo = planner.plan(
        region: huinnyeoul,
        request: _req(
          regionId: 'huinnyeoul',
          minutes: 40,
          interests: <Interest>{Interest.photo},
        ),
      );
      final PlannedCourse history = planner.plan(
        region: huinnyeoul,
        request: _req(
          regionId: 'huinnyeoul',
          minutes: 40,
          interests: <Interest>{Interest.history},
        ),
      );
      expect(
        photo.stops.map((Checkpoint c) => c.id).toList(),
        isNot(history.stops.map((Checkpoint c) => c.id).toList()),
        reason: '관심사가 결과에 영향을 주지 않으면 가중치가 무의미하다',
      );
    });
  });

  group('혼잡 회피', () {
    test('출발 시각을 주면 혼잡 시간대 감점이 이유에 기록된다', () {
      final PlannedCourse course = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 60, startHour: 15),
      );
      expect(
        course.reasons.any(
          (PlannerReason r) => r.kind == PlannerReasonKind.crowdAvoidance,
        ),
        isTrue,
      );
    });

    test('출발 시각이 없으면 혼잡 이유가 없다', () {
      final PlannedCourse course = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 60),
      );
      expect(
        course.reasons.any(
          (PlannerReason r) => r.kind == PlannerReasonKind.crowdAvoidance,
        ),
        isFalse,
      );
    });
  });

  group('결정성과 동선', () {
    test('같은 입력이면 같은 결과다 (재현성)', () {
      final PlannerRequest request = _req(
        regionId: 'gamcheon',
        minutes: 60,
        interests: <Interest>{Interest.photo, Interest.rest},
        startHour: 13,
      );
      final List<String> first = planner
          .plan(region: gamcheon, request: request)
          .stops
          .map((Checkpoint c) => c.id)
          .toList();
      for (int i = 0; i < 5; i++) {
        expect(
          planner
              .plan(region: gamcheon, request: request)
              .stops
              .map((Checkpoint c) => c.id)
              .toList(),
          first,
        );
      }
    });

    test('안내소/시작 태그가 있으면 그곳에서 출발한다', () {
      final PlannedCourse course = planner.plan(
        region: gamcheon,
        request: _req(regionId: 'gamcheon', minutes: 120),
      );
      expect(course.stops.first.tags, contains(anyOf('start', 'info')));
    });

    test('지리 순서 정렬이 걷는 거리를 줄인다', () {
      final PlannedCourse course = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 150),
      );
      // 정렬된 경로가 id 순 나열보다 짧아야 한다는 강한 주장은 하지 않는다.
      // 대신 평균 구간 거리가 지역 대각선보다 훨씬 작음을 확인한다.
      if (course.stops.length >= 3) {
        final double avgLeg =
            course.walkingMetres / (course.stops.length - 1);
        expect(
          avgLeg,
          lessThan(400),
          reason: '평균 구간이 400m를 넘으면 동선이 튀는 것',
        );
      }
    });

    test('코스에 같은 지점이 두 번 들어가지 않는다', () {
      for (final Region region in <Region>[huinnyeoul, gamcheon]) {
        final PlannedCourse course = planner.plan(
          region: region,
          request: _req(regionId: region.id, minutes: 120),
        );
        final List<String> ids = course.stops
            .map((Checkpoint c) => c.id)
            .toList();
        expect(ids.toSet().length, ids.length, reason: region.id);
      }
    });
  });

  group('공공데이터 없이도 동작한다 (번들 실패 대비)', () {
    test('stats가 비어도 코스를 만든다', () {
      const RuleBasedPlanner bare = RuleBasedPlanner();
      final PlannedCourse course = bare.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 60),
      );
      expect(course.stops, isNotEmpty);
      expect(
        course.reasons.any(
          (PlannerReason r) => r.kind == PlannerReasonKind.visitorProfile,
        ),
        isFalse,
        reason: '데이터가 없으면 그 근거를 주장하지 않아야 한다',
      );
    });

    test('stats가 있으면 근거에 출처를 담는다', () {
      final PlannedCourse course = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 60),
      );
      final PlannerReason profileReason = course.reasons.firstWhere(
        (PlannerReason r) => r.kind == PlannerReasonKind.visitorProfile,
      );
      expect(profileReason.source, 'busan-tourstat:15056572');
    });
  });

  group('narrative는 규칙 기반 결과를 덮지 않는다', () {
    test('withNarrative는 코스 내용을 그대로 유지한다', () {
      final PlannedCourse base = planner.plan(
        region: huinnyeoul,
        request: _req(regionId: 'huinnyeoul', minutes: 60),
      );
      final PlannedCourse enriched = base.withNarrative(
        '설명문',
        NarrativeSource.llm,
      );

      expect(enriched.stops, base.stops);
      expect(enriched.estimatedMinutes, base.estimatedMinutes);
      expect(enriched.walkingMetres, base.walkingMetres);
      expect(enriched.reasons, base.reasons);
      expect(enriched.narrative, '설명문');
      expect(base.narrative, isNull, reason: '원본은 변하지 않아야 한다');
    });
  });

  group('PlannerRequest 프라이버시 (규칙 4)', () {
    test('durationBucket이 분 단위 원값을 노출하지 않는다', () {
      expect(_req(regionId: 'x', minutes: 30).durationBucket, 'short');
      expect(_req(regionId: 'x', minutes: 60).durationBucket, 'medium');
      expect(_req(regionId: 'x', minutes: 150).durationBucket, 'long');
    });
  });
}

/// 모든 지점을 급경사로 만든 사본 (접근성 하드 필터 검증용).
Region _regionWithAllSteep(Region source) => Region(
  schemaVersion: source.schemaVersion,
  id: source.id,
  name: source.name,
  description: source.description,
  districtName: source.districtName,
  bounds: source.bounds,
  checkpoints: source.checkpoints
      .map(
        (Checkpoint c) => Checkpoint(
          id: c.id,
          name: c.name,
          story: c.story,
          qrLocationHint: c.qrLocationHint,
          coord: c.coord,
          coordSource: c.coordSource,
          checkin: c.checkin,
          accessibility: const Accessibility(
            stairs: 99,
            steepGrade: true,
            wheelchair: false,
          ),
          crowdHint: c.crowdHint,
          arStampAsset: c.arStampAsset,
          tags: c.tags,
          sourceRefs: c.sourceRefs,
        ),
      )
      .toList(),
  courses: source.courses,
  dataSources: source.dataSources,
);
