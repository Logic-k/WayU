import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/passport/passport_providers.dart';
import 'package:wayu/data/passport/passport_store.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/regions/region_repository.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/passport/stamp_record.dart';
import 'package:wayu/features/passport/certificate_view.dart';
import 'package:wayu/features/passport/passport_screen.dart';
import 'package:wayu/features/share/share_service.dart';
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

class _PresetLocale extends SelectedLocaleNotifier {
  _PresetLocale(this._locale);

  final AppLocale _locale;

  @override
  AppLocale? build() => _locale;
}

/// 공유 호출을 기록만 하는 구현. 플랫폼 채널을 타지 않는다.
class _RecordingShareService implements ShareService {
  final List<String> sharedCaptions = <String>[];
  final List<String> copiedCaptions = <String>[];
  final List<int> sharedByteCounts = <int>[];
  ShareOutcome shareResult = ShareOutcome.shared;

  @override
  Future<ShareOutcome> shareImage({
    required Uint8List png,
    required String fileName,
    required String caption,
  }) async {
    sharedCaptions.add(caption);
    sharedByteCounts.add(png.length);
    return shareResult;
  }

  @override
  Future<ShareOutcome> copyCaption(String caption) async {
    copiedCaptions.add(caption);
    return ShareOutcome.copied;
  }
}

Region _loadSeed(String fileName) => Region.fromJson(
  json.decode(File('assets/regions/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

List<StampRecord> _allStampsFor(Region region, {int startMinute = 0}) {
  int i = startMinute;
  return region.checkpoints
      .map(
        (Checkpoint c) => StampRecord(
          regionId: region.id,
          checkpointId: c.id,
          at: DateTime.utc(2026, 8, 17, 10, i++),
          method: StampMethod.gps,
        ),
      )
      .toList(growable: false);
}

Widget _app({
  required List<StampRecord> stamps,
  AppLocale locale = AppLocale.ko,
  ShareService? share,
}) => ProviderScope(
  overrides: [
    regionRepositoryProvider.overrideWithValue(
      RegionRepository(bundle: _DiskBundle()),
    ),
    passportStoreProvider.overrideWithValue(InMemoryPassportStore(stamps)),
    selectedLocaleProvider.overrideWith(() => _PresetLocale(locale)),
    if (share != null) shareServiceProvider.overrideWithValue(share),
  ],
  child: MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: locale == AppLocale.zhHant
        ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
        : Locale(locale.languageCode),
    home: const PassportScreen(),
  ),
);

/// 시드 로드가 실제 파일 I/O라 runAsync가 필요하다.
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

  setUpAll(() {
    huinnyeoul = _loadSeed('huinnyeoul.json');
  });

  testWidgets('스탬프가 없으면 비어 있음을 알린다', (WidgetTester tester) async {
    await _pump(tester, _app(stamps: <StampRecord>[]));

    expect(
      find.byKey(const ValueKey<String>('passport-empty')),
      findsOneWidget,
    );
    expect(find.textContaining('아직 스탬프가 없습니다'), findsOneWidget);
  });

  testWidgets('모은 스탬프와 진행률을 보여준다', (WidgetTester tester) async {
    await _pump(
      tester,
      _app(
        stamps: <StampRecord>[
          StampRecord(
            regionId: 'huinnyeoul',
            checkpointId: 'hy-01',
            at: DateTime.utc(2026, 8, 17, 10),
            method: StampMethod.gps,
          ),
          StampRecord(
            regionId: 'huinnyeoul',
            checkpointId: 'hy-02',
            at: DateTime.utc(2026, 8, 17, 10, 5),
            method: StampMethod.qr,
          ),
        ],
      ),
    );

    final int total = huinnyeoul.checkpoints.length;
    // 지역 헤더와 "완주 코스"(= 지역 전체 10곳)가 같은 값을 보여주므로 2개다.
    expect(find.text('2/$total 획득'), findsNWidgets(2));
    // 획득/미획득이 각각 그려진다 — 빈 칸이 다음 목적지를 보여준다.
    expect(
      find.byKey(const ValueKey<String>('stamp-tile-hy-01-on')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('stamp-tile-hy-03-off')),
      findsOneWidget,
    );
  });

  testWidgets('⭐ 미완주면 인증서가 잠긴다', (WidgetTester tester) async {
    await _pump(
      tester,
      _app(
        stamps: <StampRecord>[
          StampRecord(
            regionId: 'huinnyeoul',
            checkpointId: 'hy-01',
            at: DateTime.utc(2026, 8, 17, 10),
            method: StampMethod.gps,
          ),
        ],
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('completed-huinnyeoul')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      findsNothing,
    );
    // 지역 전체 버튼은 코스 목록 아래에 있어 800×600에서는 접힌다 —
    // ListView가 아직 만들지 않았으므로 스크롤해서 확인한다.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('certificate-locked-huinnyeoul')),
      200,
    );
    expect(
      find.byKey(const ValueKey<String>('certificate-locked-huinnyeoul')),
      findsOneWidget,
    );
  });

  testWidgets('⭐ 전부 모으면 완주 배지와 인증서가 열린다', (WidgetTester tester) async {
    await _pump(tester, _app(stamps: _allStampsFor(huinnyeoul)));

    expect(
      find.byKey(const ValueKey<String>('completed-huinnyeoul')),
      findsOneWidget,
    );
    // 지역 전체 완주면 3개 코스 인증서도 모두 열려 있다 (코스는 지역의 부분집합)
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      200,
    );
    expect(
      find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      findsOneWidget,
    );
    for (final String courseId in <String>[
      'hy-course-full',
      'hy-course-essential',
      'hy-course-easy',
    ]) {
      expect(
        find.byKey(ValueKey<String>('open-certificate-course-$courseId')),
        findsOneWidget,
        reason: '$courseId 인증서도 열려야 한다',
      );
    }
    // 다른 지역은 여전히 잠겨 있다
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('certificate-locked-gamcheon')),
      300,
    );
    expect(
      find.byKey(const ValueKey<String>('certificate-locked-gamcheon')),
      findsOneWidget,
    );
  });

  group('⭐ B-09: 코스 완주에도 인증서가 열린다', () {
    // 지역 전체(10곳)만 인정하면 45분 평탄 코스(4곳)를 완주한 사람은 아무것도
    // 받지 못한다. 실제 방문객 대부분이 그렇고 심사 데모에서도 볼 수 없다.
    const List<String> easyCourse = <String>['hy-05', 'hy-06', 'hy-09', 'hy-10'];

    List<StampRecord> stampsFor(List<String> ids) {
      int i = 0;
      return ids
          .map(
            (String id) => StampRecord(
              regionId: 'huinnyeoul',
              checkpointId: id,
              at: DateTime.utc(2026, 8, 17, 10, i++),
              method: StampMethod.gps,
            ),
          )
          .toList(growable: false);
    }

    testWidgets('평탄 코스 4곳만 모아도 그 코스 인증서가 열린다', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _app(stamps: stampsFor(easyCourse)));

      expect(
        find.byKey(
          const ValueKey<String>('open-certificate-course-hy-course-easy'),
        ),
        findsOneWidget,
      );
      // 지역 전체는 여전히 잠겨 있다 (4/10)
      expect(
        find.byKey(const ValueKey<String>('certificate-locked-huinnyeoul')),
        findsOneWidget,
      );
      // 아직 못 모은 코스는 인증서가 없다
      expect(
        find.byKey(
          const ValueKey<String>('open-certificate-course-hy-course-full'),
        ),
        findsNothing,
      );
    });

    testWidgets('코스 진행률을 코스마다 따로 센다', (WidgetTester tester) async {
      await _pump(tester, _app(stamps: stampsFor(easyCourse)));

      // 평탄 4/4, 핵심 6곳 중 hy-05·hy-06·hy-10 = 3/6, 완주 10곳 중 4/10
      expect(find.text('4/4 획득'), findsOneWidget);
      expect(find.text('3/6 획득'), findsOneWidget);
      expect(find.text('4/10 획득'), findsNWidgets(2), reason: '지역 헤더 + 완주 코스');
    });

    testWidgets('⭐ 코스 인증서는 어느 코스인지 밝히고 캡션도 다르다', (
      WidgetTester tester,
    ) async {
      final _RecordingShareService share = _RecordingShareService();
      await _pump(tester, _app(stamps: stampsFor(easyCourse), share: share));

      await tester.tap(
        find.byKey(
          const ValueKey<String>('open-certificate-course-hy-course-easy'),
        ),
      );
      await tester.pumpAndSettle();

      // 인증서에 지역명과 코스명이 함께 있다 — 지역 전체 완주와 구별돼야 한다
      expect(find.text('흰여울문화마을'), findsOneWidget);
      expect(find.text('흰여울 평탄 코스'), findsOneWidget);
      expect(find.text('스탬프 4개 완주'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('certificate-copy-caption')),
      );
      await tester.pumpAndSettle();

      final String caption = share.copiedCaptions.single;
      expect(caption, contains('흰여울 평탄 코스'));
      expect(
        caption,
        contains('완주하고'),
        reason: '코스 완주 문구 — "모두 모았습니다"는 사실과 다르다',
      );
    });
  });

  group('완주 인증서', () {
    testWidgets('인증서에 지역명·개수·날짜·출처가 들어간다', (WidgetTester tester) async {
      await _pump(tester, _app(stamps: _allStampsFor(huinnyeoul)));
      await tester.tap(
        find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CertificateView), findsOneWidget);
      expect(find.text('흰여울문화마을'), findsOneWidget);
      expect(
        find.text('스탬프 ${huinnyeoul.checkpoints.length}개 완주'),
        findsOneWidget,
      );
      expect(find.textContaining('2026-08-17'), findsOneWidget);
      // 공유되는 이미지에도 공공데이터 출처가 남는다 (심사 항목)
      expect(find.textContaining('부산명소정보'), findsOneWidget);
    });

    testWidgets('⭐ 공유 캡션에 로케일별 해시태그가 붙는다 (ko)', (
      WidgetTester tester,
    ) async {
      final _RecordingShareService share = _RecordingShareService();
      await _pump(
        tester,
        _app(stamps: _allStampsFor(huinnyeoul), share: share),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('certificate-copy-caption')),
      );
      await tester.pumpAndSettle();

      expect(share.copiedCaptions, hasLength(1));
      final String caption = share.copiedCaptions.single;
      expect(caption, contains('흰여울문화마을'));
      expect(caption, contains('#부산여행'));
      expect(caption, contains('#WayU'));
      expect(find.text('캡션을 복사했습니다'), findsOneWidget);
    });

    testWidgets('⭐ 번체는 대만 채널·해시태그를 안내한다 (간체와 다름)', (
      WidgetTester tester,
    ) async {
      final _RecordingShareService share = _RecordingShareService();
      await _pump(
        tester,
        _app(
          stamps: _allStampsFor(huinnyeoul),
          locale: AppLocale.zhHant,
          share: share,
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      );
      await tester.pumpAndSettle();

      // 번체 = Instagram·Threads / 간체 = 微信·小红书
      expect(find.textContaining('Instagram'), findsOneWidget);
      expect(find.textContaining('Threads'), findsOneWidget);
      expect(find.textContaining('微信'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('certificate-copy-caption')),
      );
      await tester.pumpAndSettle();

      final String caption = share.copiedCaptions.single;
      expect(caption, contains('白淺灘文化村'), reason: '번체 지명');
      expect(caption, contains('#釜山自由行'));
      expect(caption, isNot(contains('白浅滩')), reason: '간체 자형이 섞이면 안 된다');
    });

    testWidgets('간체는 본토 채널을 안내한다', (WidgetTester tester) async {
      await _pump(
        tester,
        _app(stamps: _allStampsFor(huinnyeoul), locale: AppLocale.zhHans),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      );
      await tester.pumpAndSettle();

      // 본토에서 인스타그램은 접속되지 않으므로 안내하지 않는다.
      expect(find.textContaining('微信'), findsOneWidget);
      expect(find.textContaining('小红书'), findsOneWidget);
      expect(find.textContaining('Instagram'), findsNothing);
    });

    testWidgets('⭐ 공유가 실패하면 캡션 복사를 안내한다 (규칙 7)', (
      WidgetTester tester,
    ) async {
      final _RecordingShareService share = _RecordingShareService()
        ..shareResult = ShareOutcome.failed;
      await _pump(
        tester,
        _app(stamps: _allStampsFor(huinnyeoul), share: share),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      );
      await tester.pumpAndSettle();

      // `pumpAndSettle`을 쓰면 안 된다 — 공유 중 버튼의 스피너가 계속 프레임을
      // 요청하고, 캡처(toImage)는 fake async에서 완료되지 않아 영구 대기한다.
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey<String>('certificate-share')),
        );
        for (int i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
          if (share.sharedCaptions.isNotEmpty) {
            break;
          }
        }
        // 스낵바가 뜨는 프레임까지 몇 번 더 돈다.
        for (int i = 0; i < 10; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
      });

      expect(share.sharedCaptions, hasLength(1), reason: '공유는 시도됐다');
      expect(find.textContaining('공유하지 못했습니다'), findsOneWidget);
    });

    testWidgets('⭐ 공유는 실제 PNG 바이트를 넘긴다 (캡처가 도는지)', (
      WidgetTester tester,
    ) async {
      final _RecordingShareService share = _RecordingShareService();
      await _pump(
        tester,
        _app(stamps: _allStampsFor(huinnyeoul), share: share),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('open-certificate-huinnyeoul')),
      );
      await tester.pumpAndSettle();

      // 캡처(RepaintBoundary.toImage)는 실제 래스터화를 해야 하므로 runAsync 안에서만
      // 완료된다 — fake async에서는 이미지 인코딩이 진행되지 않는다.
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey<String>('certificate-share')),
        );
        for (int i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
          if (share.sharedCaptions.isNotEmpty) {
            break;
          }
        }
      });

      expect(share.sharedCaptions, hasLength(1), reason: '공유가 호출돼야 한다');
      expect(
        share.sharedByteCounts.single,
        greaterThan(1000),
        reason: 'PNG가 실제로 만들어져야 한다 (빈 바이트면 캡처가 안 된 것)',
      );
      // 공유 시트가 떴으면 별도 안내를 띄우지 않는다
      expect(find.textContaining('공유하지 못했습니다'), findsNothing);
    });
  });

  testWidgets('CertificateView.formatDate는 로케일과 무관하게 같은 표기다', (
    WidgetTester tester,
  ) async {
    expect(
      CertificateView.formatDate(DateTime.utc(2026, 8, 7).toLocal()),
      matches(r'^\d{4}-\d{2}-\d{2}$'),
    );
  });
}
