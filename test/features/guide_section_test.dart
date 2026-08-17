import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/guides/guide_repository.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/guides/guide_section.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

class _DiskBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final File f = File(key);
    if (!f.existsSync()) {
      throw StateError('테스트 번들에 없는 에셋: $key');
    }
    return ByteData.view(utf8.encode(f.readAsStringSync()).buffer);
  }
}

/// 항상 실패하는 저장소 — 부가 정보가 화면을 깨뜨리지 않는지 확인용.
class _FailingGuideRepository extends GuideRepository {
  _FailingGuideRepository();

  @override
  Future<Never> load() async => throw StateError('에셋 없음');
}

class _PresetLocale extends SelectedLocaleNotifier {
  _PresetLocale(this._locale);

  final AppLocale _locale;

  @override
  AppLocale? build() => _locale;
}

Region _loadRegion(String file) => Region.fromJson(
  json.decode(File('assets/regions/$file').readAsStringSync())
      as Map<String, dynamic>,
);

Widget _app({
  required Region region,
  AppLocale locale = AppLocale.ko,
  GuideRepository? repository,
}) => ProviderScope(
  overrides: [
    guideRepositoryProvider.overrideWithValue(
      repository ?? GuideRepository(bundle: _DiskBundle()),
    ),
    selectedLocaleProvider.overrideWith(() => _PresetLocale(locale)),
  ],
  child: MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: locale == AppLocale.zhHant
        ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
        : Locale(locale.languageCode),
    home: Scaffold(
      body: SingleChildScrollView(child: GuideSection(region: region)),
    ),
  ),
);

/// 에셋 로드가 실제 파일 I/O라 runAsync가 필요하다.
Future<void> _pump(WidgetTester tester, Widget app) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(app);
    for (int i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
  });
}

void main() {
  late Region huinnyeoul;
  late Region gamcheon;

  setUpAll(() {
    huinnyeoul = _loadRegion('huinnyeoul.json');
    gamcheon = _loadRegion('gamcheon.json');
  });

  testWidgets('감천은 해설사의 집과 운영시간·거리를 보여준다', (WidgetTester tester) async {
    await _pump(tester, _app(region: gamcheon));

    expect(find.byKey(const ValueKey<String>('guide-section')), findsOneWidget);
    expect(find.text('문화관광해설'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('guide-감천문화마을')), findsOneWidget);
    // 운영 10:00~16:30 · 휴무 월,설,추석 (부산관광공사 데이터 원문 값)
    expect(find.textContaining('10:00~16:30'), findsOneWidget);
    expect(find.textContaining('월,설,추석'), findsOneWidget);
    // 출처를 화면에 남긴다
    expect(find.textContaining('부산관광공사'), findsOneWidget);
  });

  testWidgets('⭐ 한국어는 해설을 받을 수 있다고 말한다', (WidgetTester tester) async {
    await _pump(tester, _app(region: gamcheon));

    expect(
      find.byKey(const ValueKey<String>('guide-lang-ok')),
      findsOneWidget,
    );
    expect(find.textContaining('내 언어로 해설을 받을 수 있습니다'), findsOneWidget);
  });

  testWidgets('⭐ 간체 사용자에게는 중국어 해설이 없다고 사실대로 말한다', (
    WidgetTester tester,
  ) async {
    // 감천 해설사의 집은 영어·일본어만 제공한다(부산관광공사 데이터).
    // 숨기면 사용자가 현장에서 헛걸음한다(규칙 7).
    await _pump(tester, _app(region: gamcheon, locale: AppLocale.zhHans));

    expect(
      find.byKey(const ValueKey<String>('guide-lang-no')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('guide-lang-ok')),
      findsNothing,
    );
    expect(find.textContaining('不提供该语言的解说'), findsOneWidget);
    // ⭐ 휴무일도 중국어로 나와야 한다 — 한국어로 남으면 못 읽는다(실기 발견).
    expect(find.textContaining('周一'), findsOneWidget);
    expect(find.textContaining('中秋节'), findsOneWidget);
    expect(find.textContaining('월,설,추석'), findsNothing);
  });

  testWidgets('⭐ 번체 사용자에게도 같은 사실을 번체 어휘로 말한다', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _app(region: gamcheon, locale: AppLocale.zhHant));

    expect(
      find.byKey(const ValueKey<String>('guide-lang-no')),
      findsOneWidget,
    );
    // 번체판은 간체와 다른 낱말을 쓴다 (解說/應用 vs 解说/应用)
    expect(find.textContaining('不提供該語言的解說'), findsOneWidget);
    expect(find.textContaining('資料來源'), findsOneWidget);
    // 번체 휴무일 — 간체와 자형이 다르다
    expect(find.textContaining('週一'), findsOneWidget);
    expect(find.textContaining('中秋節'), findsOneWidget);
  });

  testWidgets('⭐ 흰여울에는 해설사의 집이 없다고 밝히고 대안을 준다', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _app(region: huinnyeoul));

    expect(find.byKey(const ValueKey<String>('guide-section')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('guide-none')), findsOneWidget);
    expect(find.textContaining('해설사의 집이 없습니다'), findsOneWidget);
    expect(find.textContaining('4개 언어 해설을 제공합니다'), findsOneWidget);
  });

  testWidgets('⭐ 데이터를 못 읽어도 화면이 깨지지 않는다 (섹션만 빠진다)', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _app(region: gamcheon, repository: _FailingGuideRepository()),
    );

    expect(find.byKey(const ValueKey<String>('guide-section')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
