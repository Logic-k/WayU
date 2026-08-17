import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/llm/llm_client.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/planner/planner_providers.dart';
import 'package:wayu/features/planner/planner_screen.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

class _DiskBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final File f = File(key);
    if (!f.existsSync()) {
      throw StateError('테스트 번들에 없는 에셋: $key');
    }
    final Uint8List bytes = f.readAsBytesSync();
    return ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.length);
  }
}

class _StubLlm implements LlmClient {
  _StubLlm(this._result);

  final LlmResult _result;
  int calls = 0;

  @override
  String get modelId => 'stub';

  @override
  Future<LlmResult> describeCourse(LlmPromptPayload payload) async {
    calls++;
    return _result;
  }
}

class _PresetLocale extends SelectedLocaleNotifier {
  _PresetLocale(this._locale);

  final AppLocale _locale;

  @override
  AppLocale? build() => _locale;
}

Region _loadSeed(String fileName) => Region.fromJson(
  json.decode(File('assets/regions/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

Widget _app({
  required Region region,
  LlmClient? llm,
  AppLocale locale = AppLocale.ko,
}) => ProviderScope(
  overrides: [
    plannerBundleProvider.overrideWithValue(_DiskBundle()),
    llmClientProvider.overrideWithValue(llm ?? const DisabledLlmClient()),
    selectedLocaleProvider.overrideWith(() => _PresetLocale(locale)),
  ],
  child: MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: locale == AppLocale.zhHant
        ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
        : Locale(locale.languageCode),
    home: PlannerScreen(region: region),
  ),
);

/// 에셋 로드가 실제 파일 I/O라 runAsync가 필요하다.
Future<void> _tapGenerate(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.tap(find.byKey(const ValueKey<String>('generate-course')));
    for (int i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await tester.pump();
    }
  });
}

void main() {
  late Region huinnyeoul;

  setUpAll(() {
    huinnyeoul = _loadSeed('huinnyeoul.json');
  });

  testWidgets('조건 입력 UI가 4로케일 문자열로 뜬다', (WidgetTester tester) async {
    await tester.pumpWidget(_app(region: huinnyeoul));
    await tester.pumpAndSettle();

    expect(find.text('코스 만들기'), findsAtLeast(1));
    expect(find.text('쓸 수 있는 시간'), findsOneWidget);
    expect(find.text('보행 조건'), findsOneWidget);
    expect(find.text('관심사'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('minutes-60')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('mobility-wheelchair')),
      findsOneWidget,
    );
  });

  testWidgets('번체를 고르면 번체 어휘가 뜬다 (간체와 다름)', (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(region: huinnyeoul, locale: AppLocale.zhHant),
    );
    await tester.pumpAndSettle();

    expect(find.text('產生路線'), findsAtLeast(1));
    expect(find.text('步行條件'), findsOneWidget);
    expect(find.text('生成路线'), findsNothing, reason: '간체가 새면 안 된다');
  });

  testWidgets('⭐ LLM 없이도 코스가 나온다 (규칙 기반 완결)', (WidgetTester tester) async {
    await tester.pumpWidget(_app(region: huinnyeoul));
    await tester.pumpAndSettle();

    await _tapGenerate(tester);

    expect(find.byKey(const ValueKey<String>('course-result')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('course-narrative')),
      findsNothing,
      reason: 'LLM이 없으면 설명문 카드가 없다',
    );
    expect(
      find.byKey(const ValueKey<String>('course-reasons')),
      findsOneWidget,
      reason: '근거는 규칙 기반이므로 항상 있다',
    );
  });

  group('⭐ R-06: 설명문이 없으면 왜 없는지 말한다 (규칙 7)', () {
    // 예전에는 설명문 카드만 조용히 빠져서, 사용자는 AI 문장이 원래 없는
    // 기능인지 실패한 것인지 알 수 없었다. `llmEnabledProvider`가 선언만 되고
    // 아무도 안 쓰던 것이 이 증상의 원인이었다(실기 확인).

    testWidgets('LLM 미설정(키 없음) → 규칙 기반이라고 밝힌다', (WidgetTester tester) async {
      await tester.pumpWidget(_app(region: huinnyeoul)); // DisabledLlmClient
      await tester.pumpAndSettle();
      await _tapGenerate(tester);

      expect(
        find.byKey(const ValueKey<String>('narrative-off')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('narrative-failed')),
        findsNothing,
      );
      expect(find.textContaining('AI 설명문 없이'), findsOneWidget);
    });

    testWidgets('LLM 설정됨인데 실패 → 못 받았다고 밝힌다 (오류코드는 숨긴다)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          region: huinnyeoul,
          llm: _StubLlm(const LlmFailure(LlmFailureKind.offline, 'no net')),
        ),
      );
      await tester.pumpAndSettle();
      await _tapGenerate(tester);

      expect(
        find.byKey(const ValueKey<String>('narrative-failed')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('narrative-off')),
        findsNothing,
      );
      expect(find.textContaining('AI 설명문을 받지 못했습니다'), findsOneWidget);
      expect(find.textContaining('no net'), findsNothing, reason: '내부 사유는 숨긴다');
    });

    testWidgets('설명문이 있으면 이 안내는 뜨지 않는다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: huinnyeoul,
          llm: _StubLlm(const LlmSuccess('절벽 위 골목을 걸어 보세요.')),
        ),
      );
      await tester.pumpAndSettle();
      await _tapGenerate(tester);

      expect(
        find.byKey(const ValueKey<String>('narrative-off')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('narrative-failed')),
        findsNothing,
      );
    });
  });

  testWidgets('⭐ LLM 쿼터 소진에도 코스가 나온다', (WidgetTester tester) async {
    final _StubLlm llm = _StubLlm(
      const LlmFailure(LlmFailureKind.quotaExceeded, '429'),
    );
    await tester.pumpWidget(_app(region: huinnyeoul, llm: llm));
    await tester.pumpAndSettle();

    await _tapGenerate(tester);

    expect(llm.calls, 1);
    expect(find.byKey(const ValueKey<String>('course-result')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('course-narrative')),
      findsNothing,
    );
    // 오류 문구를 사용자에게 들이밀지 않는다 — 설명문만 없는 정상 코스다.
    expect(find.textContaining('429'), findsNothing);
  });

  testWidgets('LLM이 성공하면 설명문과 출처 안내가 붙는다', (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(
        region: huinnyeoul,
        llm: _StubLlm(const LlmSuccess('절벽 위 골목을 천천히 걸어 보세요.')),
      ),
    );
    await tester.pumpAndSettle();

    await _tapGenerate(tester);

    expect(
      find.byKey(const ValueKey<String>('course-narrative')),
      findsOneWidget,
    );
    expect(find.text('절벽 위 골목을 천천히 걸어 보세요.'), findsOneWidget);
    expect(find.textContaining('AI가 붙인 설명'), findsOneWidget);
  });

  testWidgets('⭐ 모델이 엉뚱한 언어로 답하면 설명문을 버린다', (WidgetTester tester) async {
    // 한국어를 골랐는데 영어가 왔다
    await tester.pumpWidget(
      _app(
        region: huinnyeoul,
        llm: _StubLlm(const LlmSuccess('Walk the cliffside alleys slowly.')),
      ),
    );
    await tester.pumpAndSettle();

    await _tapGenerate(tester);

    expect(
      find.byKey(const ValueKey<String>('course-narrative')),
      findsNothing,
      reason: '기대 언어와 다른 설명문을 화면에 붙이면 안 된다',
    );
    expect(find.byKey(const ValueKey<String>('course-result')), findsOneWidget);
  });

  testWidgets('휠체어 조건을 고르면 제외 목록이 보인다', (WidgetTester tester) async {
    await tester.pumpWidget(_app(region: huinnyeoul));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('mobility-wheelchair')),
    );
    await tester.pumpAndSettle();
    await _tapGenerate(tester);

    expect(
      find.byKey(const ValueKey<String>('course-excluded')),
      findsOneWidget,
    );
    expect(find.textContaining('제외된'), findsOneWidget);
  });

  testWidgets('공공데이터 근거가 출처와 함께 표시된다 (심사 항목)', (WidgetTester tester) async {
    await tester.pumpWidget(_app(region: huinnyeoul));
    await tester.pumpAndSettle();
    await _tapGenerate(tester);

    expect(find.textContaining('관광실태조사'), findsOneWidget);
    expect(find.textContaining('busan-tourstat:15056572'), findsOneWidget);
  });

  testWidgets('시간을 줄이면 지점 수가 줄어든다', (WidgetTester tester) async {
    await tester.pumpWidget(_app(region: huinnyeoul));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('minutes-120')));
    await tester.pumpAndSettle();
    await _tapGenerate(tester);
    final int longCount = tester
        .widgetList(find.byType(CircleAvatar))
        .length;

    await tester.tap(find.byKey(const ValueKey<String>('minutes-30')));
    await tester.pumpAndSettle();
    await _tapGenerate(tester);
    final int shortCount = tester
        .widgetList(find.byType(CircleAvatar))
        .length;

    expect(shortCount, lessThan(longCount));
  });

  testWidgets('통계 에셋 로드가 실패해도 코스는 나온다', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // 어떤 에셋도 못 읽는 번들
          plannerBundleProvider.overrideWithValue(_EmptyBundle()),
          llmClientProvider.overrideWithValue(const DisabledLlmClient()),
          selectedLocaleProvider.overrideWith(
            () => _PresetLocale(AppLocale.ko),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: const Locale('ko'),
          home: PlannerScreen(region: huinnyeoul),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tapGenerate(tester);

    expect(find.byKey(const ValueKey<String>('course-result')), findsOneWidget);
    expect(
      find.textContaining('관광실태조사'),
      findsNothing,
      reason: '데이터가 없으면 그 근거를 주장하지 않아야 한다',
    );
  });
}

class _EmptyBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw StateError('에셋 없음: $key');
}
