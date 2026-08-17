import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/llm/gemini_llm_client.dart';
import 'package:wayu/data/llm/llm_client.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/planner/planned_course.dart';
import 'package:wayu/domain/planner/planner_request.dart';
import 'package:wayu/domain/planner/planner_service.dart';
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

/// 지정한 결과를 돌려주는 가짜 LLM. 호출 페이로드를 기록한다.
class _StubLlm implements LlmClient {
  _StubLlm(this._result);

  final LlmResult _result;
  final List<LlmPromptPayload> calls = <LlmPromptPayload>[];

  @override
  String get modelId => 'stub';

  @override
  Future<LlmResult> describeCourse(LlmPromptPayload payload) async {
    calls.add(payload);
    return _result;
  }
}

PlannerRequest _req({
  String regionId = 'huinnyeoul',
  int minutes = 90,
  Mobility mobility = Mobility.anyStairs,
  Set<Interest> interests = const <Interest>{Interest.photo},
  AppLocale locale = AppLocale.ko,
}) => PlannerRequest(
  regionId: regionId,
  availableMinutes: minutes,
  mobility: mobility,
  interests: interests,
  locale: locale,
);

void main() {
  late Region huinnyeoul;
  late VisitorStats stats;
  late RuleBasedPlanner planner;

  setUpAll(() {
    huinnyeoul = _loadSeed('huinnyeoul.json');
    stats = _loadStats();
    planner = RuleBasedPlanner(stats: stats);
  });

  group('⭐ 규칙 9: LLM 실패는 코스를 죽이지 않는다', () {
    for (final LlmFailureKind kind in LlmFailureKind.values) {
      test('${kind.name} → 규칙 기반 코스가 그대로 완결된다', () async {
        final PlannerService service = PlannerService(
          planner: planner,
          llm: _StubLlm(LlmFailure(kind, '테스트')),
          stats: stats,
        );

        final PlannedCourse course = await service.createCourse(
          region: huinnyeoul,
          request: _req(),
        );

        expect(course.stops, isNotEmpty, reason: '코스는 남아야 한다');
        expect(course.estimatedMinutes, greaterThan(0));
        expect(course.reasons, isNotEmpty, reason: '근거는 규칙 기반이라 남는다');
        expect(course.narrative, isNull);
        expect(course.narrativeSource, NarrativeSource.fallback);
      });
    }

    test('쿼터 소진에서도 규칙 기반 결과가 LLM 성공과 동일하다', () async {
      final PlannedCourse ok = await PlannerService(
        planner: planner,
        llm: _StubLlm(const LlmSuccess('설명문입니다')),
        stats: stats,
      ).createCourse(region: huinnyeoul, request: _req());

      final PlannedCourse quota = await PlannerService(
        planner: planner,
        llm: _StubLlm(
          const LlmFailure(LlmFailureKind.quotaExceeded, '429'),
        ),
        stats: stats,
      ).createCourse(region: huinnyeoul, request: _req());

      expect(
        quota.stops.map((Checkpoint c) => c.id),
        ok.stops.map((Checkpoint c) => c.id),
        reason: 'LLM 성패가 코스 구성을 바꾸면 안 된다',
      );
      expect(quota.estimatedMinutes, ok.estimatedMinutes);
      expect(ok.narrative, '설명문입니다');
      expect(ok.narrativeSource, NarrativeSource.llm);
    });

    test('키가 없으면(DisabledLlmClient) 호출 없이 완결된다', () async {
      const PlannerService service = PlannerService(
        planner: RuleBasedPlanner(),
      );
      final PlannedCourse course = await service.createCourse(
        region: huinnyeoul,
        request: _req(),
      );
      expect(course.stops, isNotEmpty);
      expect(course.narrativeSource, NarrativeSource.fallback);
    });

    test('enrich=false면 LLM을 호출하지 않는다 (오프라인·설정 off)', () async {
      final _StubLlm llm = _StubLlm(const LlmSuccess('불려서는 안 된다'));
      final PlannerService service = PlannerService(
        planner: planner,
        llm: llm,
        stats: stats,
      );

      final PlannedCourse course = await service.createCourse(
        region: huinnyeoul,
        request: _req(),
        enrich: false,
      );

      expect(llm.calls, isEmpty);
      expect(course.narrative, isNull);
      expect(course.stops, isNotEmpty);
    });

    test('빈 코스면 LLM을 호출하지 않는다 (쿼터 낭비 방지)', () async {
      final _StubLlm llm = _StubLlm(const LlmSuccess('x'));
      final PlannerService service = PlannerService(
        planner: planner,
        llm: llm,
        stats: stats,
      );

      // 휠체어 조건에서 갈 곳이 없는 인공 지역
      final Region harsh = _allSteep(huinnyeoul);
      final PlannedCourse course = await service.createCourse(
        region: harsh,
        request: _req(mobility: Mobility.wheelchair),
      );

      expect(course.isEmpty, isTrue);
      expect(llm.calls, isEmpty);
    });
  });

  group('⭐ 규칙 4: LLM에 보내는 것은 익명 값뿐이다', () {
    test('페이로드에 좌표가 없다', () async {
      final _StubLlm llm = _StubLlm(const LlmSuccess('ok'));
      await PlannerService(
        planner: planner,
        llm: llm,
        stats: stats,
      ).createCourse(region: huinnyeoul, request: _req());

      final LlmPromptPayload sent = llm.calls.single;
      final String blob = sent.toJson().toString();

      expect(blob, isNot(contains('35.0')), reason: '위도가 새면 안 된다');
      expect(blob, isNot(contains('129.0')), reason: '경도가 새면 안 된다');
      expect(sent.privacyViolations(), isEmpty);
    });

    test('시간은 분 단위가 아니라 구간값으로 나간다', () async {
      final _StubLlm llm = _StubLlm(const LlmSuccess('ok'));
      await PlannerService(
        planner: planner,
        llm: llm,
        stats: stats,
      ).createCourse(region: huinnyeoul, request: _req(minutes: 73));

      final LlmPromptPayload sent = llm.calls.single;
      expect(sent.durationBucket, 'medium');
      expect(sent.toJson().toString(), isNot(contains('73')));
      expect(
        const <String>{'short', 'medium', 'long'},
        contains(sent.walkingMinutesBucket),
      );
    });

    test('페이로드 필드가 화이트리스트로 고정되어 있다', () async {
      final _StubLlm llm = _StubLlm(const LlmSuccess('ok'));
      await PlannerService(
        planner: planner,
        llm: llm,
        stats: stats,
      ).createCourse(region: huinnyeoul, request: _req());

      // 필드를 늘리면 이 테스트가 깨지고, 프라이버시 판단이 강제된다.
      expect(llm.calls.single.toJson().keys.toSet(), <String>{
        'language',
        'region',
        'duration',
        'mobility',
        'interests',
        'stops',
        'walking',
        'visitorProfile',
      });
    });

    test('visitorProfile 힌트는 지역 통계이며 개인 데이터가 아니다', () async {
      final _StubLlm llm = _StubLlm(const LlmSuccess('ok'));
      await PlannerService(
        planner: planner,
        llm: llm,
        stats: stats,
      ).createCourse(region: huinnyeoul, request: _req());

      expect(llm.calls.single.visitorProfileHint, 'twenties/entertainment');
    });

    test('선택한 로케일이 그대로 전달된다', () async {
      for (final AppLocale locale in AppLocale.ordered) {
        final _StubLlm llm = _StubLlm(const LlmSuccess('ok'));
        await PlannerService(
          planner: planner,
          llm: llm,
          stats: stats,
        ).createCourse(region: huinnyeoul, request: _req(locale: locale));

        expect(llm.calls.single.languageTag, locale.languageTag);
      }
    });

    test('privacyViolations가 좌표 누출을 잡는다 (가드 자체 검증)', () {
      const LlmPromptPayload bad = LlmPromptPayload(
        languageTag: 'ko',
        regionName: '흰여울',
        durationBucket: 'medium',
        mobility: 'anyStairs',
        interests: <String>[],
        stopNames: <String>['35.07885, 129.04402 지점'],
        walkingMinutesBucket: 'medium',
      );
      final List<String> problems = bad.privacyViolations();
      expect(problems, hasLength(2));
      expect(problems.join(), contains('위도'));
      expect(problems.join(), contains('경도'));
    });

    test('구간값이 아닌 duration도 잡는다', () {
      const LlmPromptPayload bad = LlmPromptPayload(
        languageTag: 'ko',
        regionName: 'x',
        durationBucket: '73분',
        mobility: 'anyStairs',
        interests: <String>[],
        stopNames: <String>[],
        walkingMinutesBucket: 'medium',
      );
      expect(bad.privacyViolations(), isNotEmpty);
    });
  });

  group('GeminiLlmClient — 전송 전 차단과 응답 해석', () {
    test('키가 없으면 네트워크를 타지 않는다', () async {
      final GeminiLlmClient client = GeminiLlmClient(
        apiKey: '',
        httpClientFactory: () => throw StateError('호출되어서는 안 된다'),
      );
      final LlmResult result = await client.describeCourse(
        _samplePayload(),
      );
      expect(result, isA<LlmFailure>());
      expect((result as LlmFailure).kind, LlmFailureKind.noApiKey);
    });

    test('프라이버시 위반 페이로드는 전송하지 않는다', () async {
      final GeminiLlmClient client = GeminiLlmClient(
        apiKey: 'k',
        httpClientFactory: () => throw StateError('전송되어서는 안 된다'),
      );
      const LlmPromptPayload leaky = LlmPromptPayload(
        languageTag: 'ko',
        regionName: 'x',
        durationBucket: 'medium',
        mobility: 'anyStairs',
        interests: <String>[],
        stopNames: <String>['위치 35.07885'],
        walkingMinutesBucket: 'medium',
      );

      final LlmResult result = await client.describeCourse(leaky);
      expect(result, isA<LlmFailure>());
      expect(
        (result as LlmFailure).message,
        contains('전송하지 않음'),
      );
    });

    test('프롬프트에 익명 값만 들어간다', () {
      final String prompt = GeminiLlmClient.buildPrompt(_samplePayload());
      expect(prompt, contains('zh-Hant'));
      expect(prompt, contains('medium'));
      expect(prompt, isNot(contains('35.0')));
      expect(prompt, isNot(contains('129.0')));
    });

    test('모델 식별자가 기록용으로 노출된다', () {
      expect(
        GeminiLlmClient(apiKey: 'k').modelId,
        GeminiLlmClient.defaultModel,
      );
      expect(const DisabledLlmClient().modelId, 'disabled');
    });

    test('실측으로 고른 모델이 lite 계열이다', () {
      // 사고 토큰이 출력 예산을 먹는 비-lite 모델은 빈 응답을 낸다(실측).
      expect(GeminiLlmClient.defaultModel, contains('flash-lite'));
      expect(
        GeminiLlmClient.defaultModel,
        isNot(contains('latest')),
        reason: '알리아스는 시간에 따라 동작이 바뀌어 재현이 안 된다',
      );
    });

    test('429 본문에서 어떤 한도인지·언제 되는지 뽑아낸다 (실측 응답)', () {
      final String body = File(
        'test/fixtures/api/gemini_error_quota_429.json',
      ).readAsStringSync();

      final String described = GeminiLlmClient.describeQuotaFailure(body);

      expect(described, contains('RequestsPerMinute'));
      expect(described, contains('limit=15'), reason: '무료 티어 RPM 실측값');
      expect(described, contains('retryAfter=17s'));
    });

    test('429 본문이 예상 형태가 아니어도 죽지 않는다', () {
      expect(
        GeminiLlmClient.describeQuotaFailure('not json at all'),
        isNotEmpty,
      );
      expect(
        GeminiLlmClient.describeQuotaFailure('{"error":{"code":429}}'),
        isNotEmpty,
      );
    });
  });

  group('NarrativeLanguageCheck — 모델이 언어를 무시했는지 본다', () {
    test('한국어 기대에 한글이 있으면 통과', () {
      expect(
        NarrativeLanguageCheck.looksRight('흰여울 골목을 걷습니다', AppLocale.ko),
        isTrue,
      );
    });

    test('한국어 기대에 영어만 오면 거부', () {
      expect(
        NarrativeLanguageCheck.looksRight('Walk the alleys', AppLocale.ko),
        isFalse,
      );
    });

    test('중문 기대에 한글이 섞이면 거부', () {
      expect(
        NarrativeLanguageCheck.looksRight('白淺灘 골목', AppLocale.zhHant),
        isFalse,
      );
      expect(
        NarrativeLanguageCheck.looksRight('漫步白淺灘街巷', AppLocale.zhHant),
        isTrue,
      );
    });

    test('영문 기대에 한자가 섞이면 거부', () {
      expect(
        NarrativeLanguageCheck.looksRight('Walk 白淺灘', AppLocale.en),
        isFalse,
      );
      expect(
        NarrativeLanguageCheck.looksRight('Walk the coastal alleys', AppLocale.en),
        isTrue,
      );
    });

    test('빈 문자열은 거부', () {
      for (final AppLocale locale in AppLocale.ordered) {
        expect(NarrativeLanguageCheck.looksRight('   ', locale), isFalse);
      }
    });
  });
}

LlmPromptPayload _samplePayload() => const LlmPromptPayload(
  languageTag: 'zh-Hant',
  regionName: '白淺灘文化村',
  durationBucket: 'medium',
  mobility: 'avoidStairs',
  interests: <String>['photo'],
  stopNames: <String>['白淺灘文化村遊客中心', 'CC With Book 書店'],
  walkingMinutesBucket: 'medium',
  visitorProfileHint: 'twenties/entertainment',
);

Region _allSteep(Region source) => Region(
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
