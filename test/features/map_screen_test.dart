import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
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

/// [withBasemap]이 false면 타일 아카이브를 일부러 못 찾게 해 벡터 레이어 없이
/// 렌더한다 — 마커·코스·저작자표시 검증에는 타일 디코딩이 필요 없고, 렌더러의
/// 비동기 큐가 붙지 않아 취소 예외 경합도 사라진다.
/// 실제 아카이브로 렌더되는지는 전용 테스트 한 개가 확인한다.
Widget _app({
  required String regionId,
  String? courseId,
  Directory? tileDir,
  bool withBasemap = false,
}) {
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
          assetPath: withBasemap
              ? kTileArchiveAsset
              : 'assets/tiles/__absent__.pmtiles',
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

/// 지도를 안전하게 내린다.
///
/// `vector_map_tiles`는 dispose 시 **큐에 남은 타일 작업을 취소**하면서
/// `CancellationException`을 존(zone)으로 던진다. 정상 종료 경로지만
/// flutter_test는 이를 실패로 보고하고, 더 나쁜 건 예외가 **다음 테스트가 도는
/// 중에** 도착할 수 있어("after the test had completed") 엉뚱한 테스트가 깨진다.
/// 그래서 예외를 걷어내는 것만으로는 부족했다 — 프레임마다 드레인해도 5회 중
/// 1회가 남았다.
///
/// 해법은 취소할 일을 남기지 않는 것: **마운트된 상태로 큐가 스스로 비워질
/// 시간을 준 뒤** 내린다. 아카이브가 64타일뿐이라 곧 끝난다.
Future<void> _disposeMap(WidgetTester tester) async {
  await tester.runAsync(() async {
    // 1) 마운트 유지 — 진행 중인 타일 작업이 취소가 아니라 완료로 끝나게 한다.
    for (int i = 0; i < 30; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
    // 2) 그 다음 내린다.
    await tester.pumpWidget(const SizedBox.shrink());
    for (int i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
      _drainCancellations(tester);
    }
  });
  _drainCancellations(tester);
}

/// 쌓인 취소 예외를 모두 비운다. 취소가 아닌 예외는 삼키지 않고 다시 던진다.
///
/// 한 프레임에 여러 개가 몰릴 수 있어 하나씩 걷어내면 남는다 — 실측으로 4회 중
/// 1회가 이 때문에 실패했다.
void _drainCancellations(WidgetTester tester) {
  while (true) {
    final Object? pending = tester.takeException();
    if (pending == null) {
      return;
    }
    if (!_isTileCancellation(pending)) {
      throw pending;
    }
  }
}

/// 지역 시드의 체크포인트 id 목록.
List<String> _checkpointIds(String regionId) {
  final Map<String, dynamic> json =
      jsonDecode(File('assets/regions/$regionId.json').readAsStringSync())
          as Map<String, dynamic>;
  return (json['checkpoints'] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> c) => c['id'] as String)
      .toList(growable: false);
}

/// 화면에 그려질 지점들의 좌표를 시드에서 직접 읽는다(기대값 하드코딩 방지).
/// [courseId]가 null이면 지역 전체.
List<LatLng> _stopCoords(String regionId, String? courseId) {
  final Map<String, dynamic> json =
      jsonDecode(File('assets/regions/$regionId.json').readAsStringSync())
          as Map<String, dynamic>;
  final List<Map<String, dynamic>> checkpoints = (json['checkpoints']
          as List<dynamic>)
      .cast<Map<String, dynamic>>();

  Iterable<Map<String, dynamic>> selected = checkpoints;
  if (courseId != null) {
    final Map<String, dynamic> course = (json['courses'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .firstWhere((Map<String, dynamic> c) => c['id'] == courseId);
    final List<String> ids = (course['checkpointIds'] as List<dynamic>)
        .cast<String>();
    selected = ids.map(
      (String id) => checkpoints.firstWhere(
        (Map<String, dynamic> c) => c['id'] == id,
      ),
    );
  }

  return selected.map((Map<String, dynamic> c) {
    final Map<String, dynamic> coord = c['coord'] as Map<String, dynamic>;
    return LatLng(
      (coord['lat'] as num).toDouble(),
      (coord['lng'] as num).toDouble(),
    );
  }).toList(growable: false);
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

/// `vector_map_tiles`의 취소 예외인가.
bool _isTileCancellation(Object error) {
  final String name = error.runtimeType.toString();
  return name == 'CancellationException' ||
      (name.contains('Cancel') && error.toString().contains('Cancelled'));
}

void main() {
  late Directory tileDir;
  void Function(FlutterErrorDetails)? originalOnError;

  setUp(() {
    tileDir = Directory.systemTemp.createTempSync('wayu_map_tiles');

    // 취소 예외 필터를 **setUp에서** 설치한다. `TestWidgetsFlutterBinding`이
    // 테스트마다 `FlutterError.onError`를 자기 핸들러로 덮으므로 setUpAll에
    // 걸어두면 무효가 된다(실제로 그렇게 만들었다가 간헐 실패가 남았다).
    // 이 한 종류만 걸러내고 다른 오류는 그대로 실패시킨다.
    originalOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      if (_isTileCancellation(details.exception)) {
        return;
      }
      originalOnError?.call(details);
    };
  });

  tearDown(() {
    FlutterError.onError = originalOnError;
    if (tileDir.existsSync()) {
      tileDir.deleteSync(recursive: true);
    }
  });

  // retry: 이 테스트만 실제 2MB 파일 복사 + PMTiles 디코딩을 돈다. 실측으로
  // 3회 중 1회, 웜업이 느린 실행에서 6초 예산 안에 못 끝나 실패했다.
  // 판정 자체는 확정적이므로(파일이 나오거나 안 나온다) 재시도로 흡수한다.
  // 다른 테스트에는 붙이지 않는다 — 진짜 실패를 가릴 수 있다.
  testWidgets('실제 PMTiles 아카이브로 지도가 뜬다 (네트워크 없음)', retry: 2, (
    WidgetTester tester,
  ) async {
    await _pumpMap(
      tester,
      _app(regionId: 'huinnyeoul', tileDir: tileDir, withBasemap: true),
    );

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(VectorTileLayer), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('basemap-missing')),
      findsNothing,
    );

    // 에셋이 실제 파일로 꺼내졌는지
    final List<String> files = tileDir
        .listSync()
        .map((FileSystemEntity e) => e.path.split(Platform.pathSeparator).last)
        .toList();
    expect(files, contains('wayu-busan.pmtiles'));

    await _disposeMap(tester);
  });

  testWidgets('지역 전체 지도는 모든 체크포인트를 마커로 그린다', (WidgetTester tester) async {
    await _pumpMap(tester, _app(regionId: 'gamcheon', tileDir: tileDir));

    // 레이어 개수를 세지 않는다 — 해설사의 집 레이어(부산관광공사 데이터)가
    // 함께 있을 수 있다. 체크포인트 마커가 **id별로** 다 있는지를 본다.
    final List<String> ids = _checkpointIds('gamcheon');
    for (final String id in ids) {
      expect(
        find.byKey(ValueKey<String>('marker-$id')),
        findsOneWidget,
        reason: '$id 마커가 없습니다',
      );
    }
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

    // 라벨은 눌러야 나온다(R-01) — easy 코스의 hy-06 = 씨씨윗북 북스토어
    await tester.tap(find.byKey(const ValueKey<String>('marker-hy-06')));
    await tester.pump();

    // 마커 라벨과 카드에 각각 한 번씩
    expect(find.text('씨씨윗북 북스토어'), findsNWidgets(2));
  });

  testWidgets('⭐ R-01: 라벨은 기본으로 숨고, 마커를 누르면 그 하나만 뜬다', (
    WidgetTester tester,
  ) async {
    // 흰여울 10곳이 600m 안에 몰려 있어 라벨을 전부 그리면 겹쳐서 못 읽는다.
    await _pumpMap(tester, _app(regionId: 'huinnyeoul', tileDir: tileDir));

    // 기본 상태: 이름 없음, 안내만 있다
    expect(find.text('씨씨윗북 북스토어'), findsNothing);
    expect(find.byKey(const ValueKey<String>('map-tap-hint')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('map-selected-checkpoint')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey<String>('marker-hy-06')));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('map-selected-checkpoint')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('map-tap-hint')), findsNothing);
    // 고른 하나만 — 다른 지점 이름은 여전히 숨어 있다
    expect(find.text('씨씨윗북 북스토어'), findsNWidgets(2));
    expect(find.text('피아노계단'), findsNothing);

    // 닫으면 원래대로
    await tester.tap(find.byKey(const ValueKey<String>('map-deselect')));
    await tester.pump();
    expect(find.text('씨씨윗북 북스토어'), findsNothing);
    expect(find.byKey(const ValueKey<String>('map-tap-hint')), findsOneWidget);
  });

  // R-02는 "fit 종류가 무엇인가"가 아니라 **"모든 지점이 실제로 화면에 있고
  // 화면이 낭비되지 않는가"**로 단정한다. 실기에서는 bounds fit 때문에 하단
  // 45%가 빈 바다였고, 처음 고친 코드는 비대칭 padding + maxZoom 때문에 최상단
  // 지점을 화면 밖으로 밀어냈다 — fit 타입만 봤다면 둘 다 통과했을 것이다.
  for (final (String label, String region, String? course) cases in <
      (String, String, String?)
  >[
    ('지역 전체', 'huinnyeoul', null),
    ('코스(4곳)', 'huinnyeoul', 'hy-course-easy'),
    ('감천 전체', 'gamcheon', null),
  ]) {
    testWidgets('⭐ R-02: ${cases.$1} — 모든 지점이 화면 안에 들어오고 여백이 과하지 않다', (
      WidgetTester tester,
    ) async {
      await _pumpMap(
        tester,
        _app(regionId: cases.$2, courseId: cases.$3, tileDir: tileDir),
      );

      // 해설사의 집 레이어가 함께 있을 수 있어 first를 쓴다 —
      // 어느 레이어든 같은 MapCamera를 본다.
      final MapCamera camera = MapCamera.of(
        tester.element(find.byType(MarkerLayer).first),
      );
      final LatLngBounds visible = camera.visibleBounds;
      final List<LatLng> points = _stopCoords(cases.$2, cases.$3);

      for (final LatLng p in points) {
        expect(
          visible.contains(p),
          isTrue,
          reason:
              '지점 $p 가 화면 밖이다. visible=$visible zoom=${camera.zoom}',
        );
      }

      // 낭비 검사: 지점들이 차지하는 범위가 화면의 절반은 넘어야 한다.
      // region.bounds fit이 그랬듯 지점이 상단에만 뭉치면 이 값이 급락한다.
      final LatLngBounds spread = LatLngBounds.fromPoints(points);
      final double usedLat =
          (spread.north - spread.south) / (visible.north - visible.south);
      final double usedLng =
          (spread.east - spread.west) / (visible.east - visible.west);
      expect(
        <double>[usedLat, usedLng].reduce((double a, double b) => a > b ? a : b),
        greaterThan(0.5),
        reason: '지점 분포가 화면의 절반도 못 쓰고 있다 (lat=$usedLat lng=$usedLng)',
      );
    });
  }

  testWidgets('알 수 없는 지역은 원인을 드러낸다', (WidgetTester tester) async {
    await _pumpMap(tester, _app(regionId: 'nowhere', tileDir: tileDir));

    expect(find.textContaining('알 수 없는 지역'), findsOneWidget);
  });

  testWidgets('⭐ 베이스맵을 못 읽어도 지도·마커·저작자표시는 살아 있다', (
    WidgetTester tester,
  ) async {
    // 오프라인 우선 앱이 타일 하나 때문에 통째로 죽지 않아야 한다.
    await _pumpMap(tester, _app(regionId: 'huinnyeoul', tileDir: tileDir));

    expect(find.byType(FlutterMap), findsOneWidget, reason: '지도는 계속 뜬다');
    expect(find.byType(VectorTileLayer), findsNothing, reason: '베이스맵만 빠진다');
    expect(find.byType(MarkerLayer), findsOneWidget, reason: '지점 위치는 유지된다');
    expect(
      find.byKey(const ValueKey<String>('basemap-missing')),
      findsOneWidget,
      reason: '사용자에게 사실을 알려야 한다',
    );
    expect(find.textContaining('지도 배경을 불러올 수 없어'), findsOneWidget);
    expect(
      find.textContaining('OpenStreetMap'),
      findsOneWidget,
      reason: '저작자표시는 어떤 경우에도 남는다',
    );
  });
}
