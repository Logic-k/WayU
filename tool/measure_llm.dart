// 개발기 전용 — 무료 LLM의 실제 동작과 쿼터를 실측한다.
//
// docs/known-unknowns.md ④의 "Gemini 무료 티어 쿼터 실측"을 이 도구로 채운다.
// 2차 출처들이 1,000~1,500 RPD로 서로 다르고 Google 공식 문서는 고정 표를
// 더 이상 싣지 않으므로, **직접 쳐 보는 것만이 사실**이다.
//
// 실행:
//   dart run tool/measure_llm.dart                 # 4로케일 1회씩 (권장 첫 실행)
//   dart run tool/measure_llm.dart --burst 30      # 분당 한도 확인
//   dart run tool/measure_llm.dart --model gemini-2.5-flash
//
// ignore_for_file: avoid_print — CLI 도구다.

import 'dart:convert';
import 'dart:io';

import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/llm/gemini_llm_client.dart';
import 'package:wayu/data/llm/llm_client.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/planner/planner_request.dart';
import 'package:wayu/domain/planner/planner_service.dart';
import 'package:wayu/domain/planner/rule_based_planner.dart';
import 'package:wayu/domain/planner/visitor_profile.dart';

const String _envPath = '.env';

void main(List<String> args) async {
  final String? key = _loadKey();
  if (key == null) {
    stderr.writeln(
      '$_envPath 에 GEMINI_API_KEY 가 없습니다.\n'
      'Google AI Studio(https://aistudio.google.com/apikey)에서 발급해\n'
      'GEMINI_API_KEY=... 한 줄을 추가하세요.',
    );
    exit(2);
  }

  final int burst = _intArg(args, '--burst') ?? 0;
  final String model =
      _stringArg(args, '--model') ?? GeminiLlmClient.defaultModel;

  final GeminiLlmClient client = GeminiLlmClient(apiKey: key, model: model);
  final PlannerService service = PlannerService(
    planner: RuleBasedPlanner(stats: _stats()),
    llm: client,
    stats: _stats(),
  );
  final Region region = _region('huinnyeoul.json');

  print('=' * 76);
  print('무료 LLM 실측  model=$model');
  print('=' * 76);

  if (burst > 0) {
    await _burst(client, service, region, burst);
    return;
  }

  // 4로케일 각 1회 — 언어 지시를 지키는지, 설명문이 쓸 만한지 본다.
  int ok = 0;
  int failed = 0;
  for (final AppLocale locale in AppLocale.ordered) {
    final PlannerRequest request = PlannerRequest(
      regionId: region.id,
      availableMinutes: 60,
      mobility: Mobility.anyStairs,
      interests: <Interest>{Interest.photo, Interest.sea},
      locale: locale,
    );
    final LlmPromptPayload payload = service.buildPayload(
      region: region,
      request: request,
      course: service.planner.plan(region: region, request: request),
    );

    print('');
    print('── ${locale.jsonKey} ──');
    print('  보낸 페이로드: ${jsonEncode(payload.toJson())}');
    final Stopwatch sw = Stopwatch()..start();
    final LlmResult result = await client.describeCourse(payload);
    sw.stop();

    switch (result) {
      case LlmSuccess(text: final String text):
        ok++;
        final bool langOk = NarrativeLanguageCheck.looksRight(text, locale);
        print('  ✓ ${sw.elapsedMilliseconds}ms  언어검사=${langOk ? "통과" : "실패"}');
        print('  설명문: $text');
        if (!langOk) {
          print('  ⚠ 기대 언어(${locale.jsonKey})와 다릅니다 — 화면에 붙이지 않아야 함');
        }
      case LlmFailure(kind: final LlmFailureKind kind, message: final String m):
        failed++;
        print('  ✗ ${kind.name}: $m');
    }
  }

  print('');
  print('=' * 76);
  print('성공 $ok / 실패 $failed');
  print('');
  print('docs/known-unknowns.md ④ 와 docs/verification.md M5 에 위 결과를 기록하세요.');
  print('쿼터(RPM/RPD)는 --burst 로 확인하거나 AI Studio 대시보드에서 봅니다.');
  print('=' * 76);
}

Future<void> _burst(
  GeminiLlmClient client,
  PlannerService service,
  Region region,
  int count,
) async {
  const PlannerRequest request = PlannerRequest(
    regionId: 'huinnyeoul',
    availableMinutes: 60,
    mobility: Mobility.anyStairs,
    interests: <Interest>{Interest.photo},
    locale: AppLocale.ko,
  );
  final LlmPromptPayload payload = service.buildPayload(
    region: region,
    request: request,
    course: service.planner.plan(region: region, request: request),
  );

  print('연속 $count회 호출 — 분당 한도(RPM)와 429 시점을 찾는다.');
  print('');
  int ok = 0;
  final Map<String, int> failures = <String, int>{};
  final Stopwatch total = Stopwatch()..start();

  for (int i = 1; i <= count; i++) {
    final LlmResult result = await client.describeCourse(payload);
    bool hitQuota = false;
    switch (result) {
      case LlmSuccess():
        ok++;
        stdout.write('.');
      case LlmFailure(kind: final LlmFailureKind kind, message: final String m):
        failures.update(kind.name, (int v) => v + 1, ifAbsent: () => 1);
        stdout.write(kind == LlmFailureKind.quotaExceeded ? 'Q' : 'x');
        if (kind == LlmFailureKind.quotaExceeded) {
          print('');
          print('→ $i번째에서 쿼터 소진');
          print('  $m');
          print('  경과 ${total.elapsed.inSeconds}초, 그 전까지 성공 $ok회');
          hitQuota = true;
        }
    }
    // switch 안의 break는 switch만 빠져나온다 — 루프를 끊으려면 플래그가 필요하다.
    // (처음에 break로 썼다가 429 메시지가 반복 출력되는 버그를 겪었다)
    if (hitQuota) {
      break;
    }
    if (i % 50 == 0) {
      print(' ($i)');
    }
  }
  total.stop();

  print('');
  print('성공 $ok / $count, 경과 ${total.elapsed.inSeconds}초');
  failures.forEach((String kind, int n) => print('  $kind: $n회'));
}

Region _region(String fileName) => Region.fromJson(
  jsonDecode(File('assets/regions/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

VisitorStats _stats() {
  final File f = File('assets/planner/visitor_stats.json');
  if (!f.existsSync()) {
    return VisitorStats.empty;
  }
  return VisitorStats.fromJson(
    jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
  );
}

String? _loadKey() {
  final File env = File(_envPath);
  if (!env.existsSync()) {
    return null;
  }
  for (final String line in env.readAsLinesSync()) {
    if (line.startsWith('GEMINI_API_KEY=')) {
      final String key = line.split('=').skip(1).join('=').trim();
      return key.isEmpty ? null : key;
    }
  }
  return null;
}

int? _intArg(List<String> args, String name) {
  final int i = args.indexOf(name);
  if (i < 0 || i + 1 >= args.length) {
    return null;
  }
  return int.tryParse(args[i + 1]);
}

String? _stringArg(List<String> args, String name) {
  final int i = args.indexOf(name);
  if (i < 0 || i + 1 >= args.length) {
    return null;
  }
  return args[i + 1];
}
