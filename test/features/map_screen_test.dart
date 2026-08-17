import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/regions/region_repository.dart';
import 'package:wayu/data/tiles/tile_archive_service.dart';
import 'package:wayu/data/tiles/tile_cache.dart';
import 'package:wayu/data/tiles/tile_providers.dart';
import 'package:wayu/features/map/map_screen.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 시드와 타일 아카이브를 디스크에서 읽어 번들처럼 제공한다.
class _DiskBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final File f = File(key);
    if (!f.existsSync()) {
      throw StateError('테스트 번들에 없는 에셋: $key');
    }
    final Uint8List bytes = await f.readAsBytes();
    return ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.length);
  }
}

Widget _app({required String regionId, String? courseId, Directory? tileDir}) {
  return ProviderScope(
    overrides: [
      regionRepositoryProvider.overrideWithValue(
        RegionRepository(bundle: _DiskBundle()),
      ),
      tileArchiveServiceProvider.overrideWithValue(
        TileArchiveService(
          bundle: _DiskBundle(),
          directoryProvider: () async =>
              tileDir ?? Directory.systemTemp.createTempSync('wayu_map_test'),
        ),
      ),
      selectedLocaleProvider.overrideWith(_PresetLocale.new),
      // path_provider 플러그인이 없는 테스트 환경에서 렌더러의 디스크 캐시 경로를 주입.
      tileCacheFolderProvider.overrideWithValue(
        () async => tileDir ?? Directory.systemTemp.createTempSync('wayu_cache'),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('ko'),
      home: MapScreen(regionId: regionId, courseId: courseId),
    ),
  );
}

class _PresetLocale extends SelectedLocaleNotifier {
  @override
  AppLocale? build() => AppLocale.ko;
}

/// 지도 화면을 띄우고 렌더 가능한 상태까지 진행시킨다.
///
/// 두 가지를 동시에 피해야 한다:
/// 1. `pumpAndSettle`은 **반드시 타임아웃한다** — 벡터 타일 렌더러가 계속
///    프레임을 요청해 위젯 트리가 정지하지 않는다.
/// 2. 그냥 `pump`만 돌리면 **실제 파일 I/O가 완료되지 않는다** — 테스트의
///    fake async 안에서는 `File.readAsBytes`/`writeAsBytes`가 진행되지 않아
///    타일 아카이브 추출도, 지역 JSON 로드도 끝나지 않는다.
/// 그래서 `runAsync`로 감싼 뒤 실제 지연과 pump를 번갈아 준다.
/// 고정 횟수로 끊으면 첫 테스트가 웜업(2MB 파일 복사 + JIT) 때문에 미완으로
/// 끝난다. 화면이 결론(지도 또는 오류)에 도달할 때까지 기다린 뒤 몇 프레임 더 돈다.
Future<void> _pumpMap(WidgetTester tester, Widget app) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(app);
    const int maxSteps = 150; // 40ms × 150 = 최대 6초
    int settledFor = 0;
    for (int i = 0; i < maxSteps; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await tester.pump();
      final bool concluded =
          find.byType(FlutterMap).evaluate().isNotEmpty ||
          find.byIcon(Icons.map_outlined).evaluate().isNotEmpty ||
          find.textContaining('알 수 없는 지역').evaluate().isNotEmpty;
      if (concluded && ++settledFor >= 8) {
        return;
      }
    }
  });
}

/// 지역 시드에서 코스 stop 개수를 읽는다(기대값 하드코딩 방지).
int _courseStopCount(String regionFile, String courseId) {
  final Map<String, dynamic> json =
      jsonDecode(File('assets/regions/$regionFile').readAsStringSync())
          as Map<String, dynamic>;
  final List<dynamic> courses = json['courses'] as List<dynamic>;
  final Map<String, dynamic> course = courses
      .cast<Map<String, dynamic>>()
      .firstWhere((Map<String, dynamic> c) => c['id'] == courseId);
  return (course['checkpointIds'] as List<dynamic>).length;
}

void main() {
  late Directory tileDir;

  setUp(() {
    tileDir = Directory.systemTemp.createTempSync('wayu_map_tiles');
  });

  tearDown(() {
    if (tileDir.existsSync()) {
      tileDir.deleteSync(recursive: true);
    }
  });

  testWidgets('실제 PMTiles 아카이브로 지도가 뜬다 (네트워크 없음)', (
    WidgetTester tester,
  ) async {
    await _pumpMap(tester, _app(regionId: 'huinnyeoul', tileDir: tileDir));

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(VectorTileLayer), findsOneWidget);

    // 에셋이 실제 파일로 꺼내졌는지
    final List<String> files = tileDir
        .listSync()
        .map((FileSystemEntity e) => e.path.split(Platform.pathSeparator).last)
        .toList();
    expect(files, contains('wayu-busan.pmtiles'));
  });

  testWidgets('지역 전체 지도는 모든 체크포인트를 마커로 그린다', (WidgetTester tester) async {
    await _pumpMap(tester, _app(regionId: 'gamcheon', tileDir: tileDir));

    expect(find.byType(MarkerLayer), findsOneWidget);
    // 코스를 안 줬으므로 폴리라인은 없다
    expect(find.byType(PolylineLayer<Object>), findsNothing);
  });

  testWidgets('코스 지도는 폴리라인과 순서 번호를 그린다', (WidgetTester tester) async {
    await _pumpMap(
      tester,
      _app(
        regionId: 'huinnyeoul',
        courseId: 'hy-course-easy',
        tileDir: tileDir,
      ),
    );

    expect(find.byType(PolylineLayer<Object>), findsOneWidget);

    final int stops = _courseStopCount('huinnyeoul.json', 'hy-course-easy');
    for (int i = 1; i <= stops; i++) {
      expect(
        find.text('$i'),
        findsOneWidget,
        reason: '$i번 순서 마커가 없습니다 (총 $stops곳)',
      );
    }
  });

  testWidgets('저작자 표시가 항상 보인다 (ODbL 의무)', (WidgetTester tester) async {
    await _pumpMap(tester, _app(regionId: 'huinnyeoul', tileDir: tileDir));

    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    expect(find.textContaining('Protomaps'), findsOneWidget);
  });

  testWidgets('체크포인트 이름은 시드의 로케일 값으로 뜬다', (WidgetTester tester) async {
    await _pumpMap(
      tester,
      _app(
        regionId: 'huinnyeoul',
        courseId: 'hy-course-easy',
        tileDir: tileDir,
      ),
    );

    // easy 코스: hy-05, hy-06, hy-09, hy-10
    expect(find.textContaining('안내소'), findsOneWidget);
    expect(find.text('씨씨윗북 북스토어'), findsOneWidget);
  });

  testWidgets('알 수 없는 지역은 원인을 드러낸다', (WidgetTester tester) async {
    await _pumpMap(tester, _app(regionId: 'nowhere', tileDir: tileDir));

    expect(find.textContaining('알 수 없는 지역'), findsOneWidget);
  });

  testWidgets('타일 아카이브 준비 실패를 화면에 드러낸다', (WidgetTester tester) async {
    await _pumpMap(
      tester,
      ProviderScope(
        overrides: [
          regionRepositoryProvider.overrideWithValue(
            RegionRepository(bundle: _DiskBundle()),
          ),
          tileArchiveServiceProvider.overrideWithValue(
            TileArchiveService(
              bundle: _DiskBundle(),
              directoryProvider: () async => tileDir,
              assetPath: 'assets/tiles/missing.pmtiles',
            ),
          ),
          selectedLocaleProvider.overrideWith(_PresetLocale.new),
          tileCacheFolderProvider.overrideWithValue(() async => tileDir),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: const Locale('ko'),
          home: const MapScreen(regionId: 'huinnyeoul'),
        ),
      ),
    );

    expect(find.textContaining('타일 아카이브를 준비하지 못했습니다'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
  });
}
