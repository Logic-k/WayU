import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/app.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/regions/region_repository.dart';

/// 실제 시드 파일을 디스크에서 읽어 번들처럼 제공한다.
/// (테스트 환경의 rootBundle에는 pubspec 에셋이 실려 있지 않다.)
class _SeedFileBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final File file = File(key);
    if (!file.existsSync()) {
      throw StateError('테스트 번들에 없는 에셋: $key');
    }
    return ByteData.view(utf8.encode(file.readAsStringSync()).buffer);
  }
}

// Override 타입은 flutter_riverpod 3.3.2의 공개 export에 없어 타입 인자를 생략한다.
Widget _app() => ProviderScope(
  overrides: [
    regionRepositoryProvider.overrideWithValue(
      RegionRepository(bundle: _SeedFileBundle()),
    ),
  ],
  child: const WayUApp(),
);

/// 지역 카드가 그려질 때까지 기다린다.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('첫 화면은 언어 선택이며 4개 로케일을 자국어로 보여준다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    for (final AppLocale locale in AppLocale.ordered) {
      expect(
        find.byKey(ValueKey<String>('language-${locale.jsonKey}')),
        findsOneWidget,
        reason: '${locale.jsonKey} 버튼이 없습니다',
      );
      expect(find.text(locale.endonym), findsOneWidget);
    }

    // 간체와 번체가 한 항목으로 뭉뚱그려지지 않았는지 — 제품의 핵심 주장.
    expect(find.text('简体中文'), findsOneWidget);
    expect(find.text('繁體中文'), findsOneWidget);
  });

  testWidgets('언어를 고르면 지역 목록이 그 언어로 뜬다 (간체)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-zh-Hans')));
    await _settle(tester);

    expect(find.text('选择目的地'), findsOneWidget); // ARB: regionListTitle
    // 시드: D-09 확정 표기 (TourAPI 계열)
    expect(find.text('白浅滩文化村'), findsOneWidget);
    expect(find.text('甘川文化村'), findsOneWidget);
    expect(find.text('10 个打卡点'), findsOneWidget); // ARB 복수형 + 시드 개수
  });

  testWidgets('번체를 고르면 번체 어휘가 나온다 (간체와 다름)', (WidgetTester tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-zh-Hant')));
    await _settle(tester);

    expect(find.text('選擇目的地'), findsOneWidget);
    expect(find.text('10 個打卡點'), findsOneWidget);
    // 간체 어휘가 새어나오지 않았는지
    expect(find.text('选择目的地'), findsNothing);
    expect(find.text('10 个打卡点'), findsNothing);
  });

  testWidgets('한국어를 고르면 한국어 시드가 나오고, 다시 언어를 바꿀 수 있다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-ko')));
    await _settle(tester);

    expect(find.text('여행지 선택'), findsOneWidget);
    expect(find.text('흰여울문화마을'), findsOneWidget);
    expect(find.text('감천문화마을'), findsOneWidget);
    expect(find.text('영도구'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('change-language')));
    await _settle(tester);

    expect(find.text('언어를 선택하세요'), findsOneWidget);
  });

  testWidgets('영어를 고르면 영어 시드가 나온다', (WidgetTester tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-en')));
    await _settle(tester);

    expect(find.text('Choose a destination'), findsOneWidget);
    expect(find.text('Huinnyeoul Culture Village'), findsOneWidget);
    expect(find.text('12 checkpoints'), findsOneWidget);
  });

  testWidgets('지역을 누르면 코스·체크포인트 목록으로 들어간다', (WidgetTester tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-ko')));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('region-huinnyeoul')));
    await _settle(tester);

    expect(find.text('추천 코스'), findsOneWidget);
    expect(find.text('체크포인트'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('course-hy-course-full')),
      findsOneWidget,
    );
    expect(find.text('흰여울 완주 코스'), findsOneWidget);
  });

  testWidgets('체크포인트를 펼치면 이야기와 QR 안내가 나온다', (WidgetTester tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-ko')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('region-huinnyeoul')));
    await _settle(tester);

    // hy-08 = 흰여울해안터널 (TourAPI cid 2606221 좌표로 승격됨)
    final Finder tile = find.byKey(const ValueKey<String>('checkpoint-hy-08'));
    await tester.scrollUntilVisible(tile, 200);
    await tester.tap(tile);
    await _settle(tester);

    expect(find.textContaining('터널 입구 왼쪽 벽'), findsOneWidget);
    // 공식 명칭(TourAPI cid 2606221) 그대로 사용
    expect(find.text('영도 흰여울해안터널'), findsOneWidget);
  });

  testWidgets('데이터가 깨지면 화면에 원인을 드러낸다', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          regionRepositoryProvider.overrideWithValue(
            RegionRepository(
              bundle: _SeedFileBundle(),
              assetPaths: <String>['assets/regions/does-not-exist.json'],
            ),
          ),
        ],
        child: const WayUApp(),
      ),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('language-ko')));
    await _settle(tester);

    expect(find.textContaining('에셋을 읽지 못했습니다'), findsOneWidget);
  });
}
