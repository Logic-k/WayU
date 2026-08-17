import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/llm/llm_client.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/planner/planned_course.dart';
import 'package:wayu/domain/planner/planner_request.dart';
import 'package:wayu/domain/planner/rule_based_planner.dart';
import 'package:wayu/domain/planner/visitor_profile.dart';

/// AI 2계층을 합친다.
///
/// 1계층: [RuleBasedPlanner] — 온디바이스, 항상 동작, 코스를 **결정한다**
/// 2계층: [LlmClient] — 설명문만 **보강한다**. 실패·쿼터소진·오프라인이면
///        1계층 결과가 그대로 완결된 코스다 (규칙 6·9)
///
/// LLM이 코스 구성을 바꾸는 경로는 없다 — 의도된 설계다. 무료 티어가 죽어도
/// 제품이 죽지 않고, 심사에서 "AI가 없으면 안 되는 앱"이라는 약점을 피한다.
class PlannerService {
  const PlannerService({
    required this.planner,
    this.llm = const DisabledLlmClient(),
    this.stats = VisitorStats.empty,
  });

  final RuleBasedPlanner planner;
  final LlmClient llm;
  final VisitorStats stats;

  /// 코스를 만들고, 가능하면 설명문을 붙인다.
  ///
  /// [enrich]가 false면 LLM을 아예 호출하지 않는다(오프라인·설정 off).
  Future<PlannedCourse> createCourse({
    required Region region,
    required PlannerRequest request,
    bool enrich = true,
  }) async {
    final PlannedCourse base = planner.plan(region: region, request: request);

    if (!enrich || base.isEmpty) {
      return base;
    }

    final LlmResult result = await llm.describeCourse(
      buildPayload(region: region, request: request, course: base),
    );

    return switch (result) {
      LlmSuccess(text: final String text) => base.withNarrative(
        text,
        NarrativeSource.llm,
      ),
      // 실패는 화면에 오류로 띄우지 않는다 — 설명문만 없는 정상 코스다.
      LlmFailure() => base.withNarrative(null, NarrativeSource.fallback),
    };
  }

  /// LLM에 보낼 페이로드를 만든다. **규칙 4의 경계선이 여기다.**
  ///
  /// 좌표·기기 식별자·체크인 이력은 담지 않는다. 시간은 구간값으로 바꾼다.
  LlmPromptPayload buildPayload({
    required Region region,
    required PlannerRequest request,
    required PlannedCourse course,
  }) {
    final VisitorProfile? profile = stats.forRegion(region.id);
    return LlmPromptPayload(
      languageTag: request.locale.languageTag,
      // 지역·지점 이름은 공개 정보이며, 사용자가 고른 언어로 보낸다.
      regionName: region.name.resolve(request.locale),
      durationBucket: request.durationBucket,
      mobility: request.mobility.name,
      interests: request.interests
          .map((Interest i) => i.name)
          .toList(growable: false),
      stopNames: course.stops
          .map((Checkpoint c) => c.name.resolve(request.locale))
          .toList(growable: false),
      walkingMinutesBucket: _bucketMinutes(course.estimatedMinutes),
      visitorProfileHint: profile == null
          ? null
          : '${profile.topAgeGroup}/${profile.topSpendCategory}',
    );
  }

  static String _bucketMinutes(int minutes) => switch (minutes) {
    < 45 => 'short',
    < 90 => 'medium',
    _ => 'long',
  };
}

/// 로케일별 설명문이 실제로 그 언어인지 성의껏 확인한다.
///
/// 무료 티어 모델이 언어 지시를 무시하고 영어로 답하는 일이 흔하다. 화면에
/// 엉뚱한 언어를 그대로 붙이지 않기 위한 최소 검사.
class NarrativeLanguageCheck {
  const NarrativeLanguageCheck._();

  static final RegExp _hangul = RegExp(r'[가-힣]');
  static final RegExp _cjk = RegExp(r'[一-鿿]');
  static final RegExp _latin = RegExp(r'[A-Za-z]');

  /// 기대 언어와 대략 맞는가. 확실히 틀렸을 때만 false를 준다.
  static bool looksRight(String text, AppLocale locale) {
    if (text.trim().isEmpty) {
      return false;
    }
    return switch (locale) {
      AppLocale.ko => _hangul.hasMatch(text),
      // 중문은 한자가 있어야 하고 한글이 섞이면 안 된다.
      AppLocale.zhHans || AppLocale.zhHant =>
        _cjk.hasMatch(text) && !_hangul.hasMatch(text),
      // 영문은 라틴 문자가 주가 되어야 한다.
      AppLocale.en =>
        _latin.hasMatch(text) &&
            !_hangul.hasMatch(text) &&
            !_cjk.hasMatch(text),
    };
  }
}
