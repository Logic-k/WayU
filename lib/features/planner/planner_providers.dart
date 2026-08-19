import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/data/llm/gemini_llm_client.dart';
import 'package:wayu/data/llm/llm_client.dart';
import 'package:wayu/domain/citytour/city_tour.dart';
import 'package:wayu/domain/planner/persona.dart';
import 'package:wayu/domain/planner/planner_service.dart';
import 'package:wayu/domain/planner/rule_based_planner.dart';
import 'package:wayu/domain/planner/visitor_profile.dart';

/// 관광실태조사 번들 경로. 출처: 15056572 실호출 발췌.
const String kVisitorStatsAsset = 'assets/planner/visitor_stats.json';

/// 부산관광공사 페르소나 분석 번들 경로 (15152102).
const String kPersonasAsset = 'assets/planner/personas.json';

/// 부산관광공사 시티투어 번들 경로 (15139527 + 15139526).
const String kCityTourAsset = 'assets/citytour/city_tour.json';

final Provider<AssetBundle> plannerBundleProvider = Provider<AssetBundle>(
  (Ref ref) => rootBundle,
);

/// 지역별 방문 성향. **로드 실패해도 플래너는 동작해야 하므로** 빈 값으로 떨어진다.
final FutureProvider<VisitorStats> visitorStatsProvider =
    FutureProvider<VisitorStats>((Ref ref) async {
      try {
        final String raw = await ref
            .watch(plannerBundleProvider)
            .loadString(kVisitorStatsAsset);
        final Object? decoded = json.decode(raw);
        if (decoded is! Map<String, dynamic>) {
          return VisitorStats.empty;
        }
        return VisitorStats.fromJson(decoded);
      } catch (_) {
        // 가중치가 없어도 코스는 나온다 — 여기서 앱을 죽이지 않는다.
        return VisitorStats.empty;
      }
    });

/// 부산관광공사 페르소나 9유형. **실패해도 플래너는 동작한다**(가중치만 빠진다).
final FutureProvider<Personas> personasProvider = FutureProvider<Personas>((
  Ref ref,
) async {
  try {
    final String raw = await ref
        .watch(plannerBundleProvider)
        .loadString(kPersonasAsset);
    final Object? decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) {
      return Personas.empty;
    }
    return Personas.fromJson(decoded);
  } catch (_) {
    return Personas.empty;
  }
});

/// 부산관광공사 시티투어. 실패해도 코스는 나온다(시간 예산이 사용자 선택으로 돌아간다).
final FutureProvider<CityTour> cityTourProvider = FutureProvider<CityTour>((
  Ref ref,
) async {
  try {
    final String raw = await ref
        .watch(plannerBundleProvider)
        .loadString(kCityTourAsset);
    final Object? decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) {
      return CityTour.empty;
    }
    return CityTour.fromJson(decoded);
  } catch (_) {
    return CityTour.empty;
  }
});

/// Gemini API 키. `--dart-define=GEMINI_API_KEY=...` 로만 주입한다.
///
/// 소스·에셋에 키를 넣지 않는다. 비어 있으면 LLM 계층이 통째로 비활성화되고
/// 규칙 기반 결과가 그대로 쓰인다(규칙 9).
const String kGeminiApiKey = String.fromEnvironment(
  'GEMINI_API_KEY',
  defaultValue: '',
);

final Provider<LlmClient> llmClientProvider = Provider<LlmClient>((Ref ref) {
  if (kGeminiApiKey.isEmpty) {
    return const DisabledLlmClient();
  }
  return GeminiLlmClient(apiKey: kGeminiApiKey);
});

/// LLM 보강을 쓸 수 있는 상태인가 (화면 표시용).
final Provider<bool> llmEnabledProvider = Provider<bool>(
  (Ref ref) => ref.watch(llmClientProvider) is! DisabledLlmClient,
);

final FutureProvider<PlannerService> plannerServiceProvider =
    FutureProvider<PlannerService>((Ref ref) async {
      final VisitorStats stats = await ref.watch(visitorStatsProvider.future);
      final Personas personas = await ref.watch(personasProvider.future);
      final CityTour cityTour = await ref.watch(cityTourProvider.future);
      return PlannerService(
        planner: RuleBasedPlanner(
          stats: stats,
          personas: personas,
          cityTour: cityTour,
        ),
        llm: ref.watch(llmClientProvider),
        stats: stats,
      );
    });
