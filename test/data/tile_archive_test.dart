import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/data/regions/region_validator.dart';
import 'package:wayu/data/tiles/tile_archive_service.dart';
import 'package:wayu/domain/models/region.dart';

/// 지정한 크기의 가짜 아카이브를 돌려주는 번들.
class _FakeBundle extends AssetBundle {
  _FakeBundle(this.payload);

  Uint8List payload;
  int loadCount = 0;

  @override
  Future<ByteData> load(String key) async {
    loadCount++;
    if (key != kTileArchiveAsset) {
      throw StateError('알 수 없는 에셋: $key');
    }
    return ByteData.view(payload.buffer);
  }
}

Region _loadSeed(String fileName) {
  final File f = File('assets/regions/$fileName');
  return Region.fromJson(
    json.decode(f.readAsStringSync()) as Map<String, dynamic>,
  );
}

void main() {
  group('번들 아카이브 (실제 파일)', () {
    final File archive = File(kTileArchiveAsset);

    test('아카이브가 존재하고 pubspec에 등재되어 있다', () {
      expect(archive.existsSync(), isTrue, reason: '${archive.path} 없음');
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains(kTileArchiveAsset));
    });

    test('PMTiles v3 헤더를 갖고 있다', () {
      final Uint8List head = archive.openSync().readSync(127);
      expect(
        utf8.decode(head.sublist(0, 7)),
        'PMTiles',
        reason: '매직 바이트가 다릅니다',
      );
      expect(head[7], 3, reason: 'spec version 3 이어야 한다');
      expect(head[96], 1, reason: 'clustered 여야 extract/조회가 정상 동작한다');
      expect(head[99], 1, reason: 'tile type 1 = MVT(벡터) — D-01 [A] 스택 전제');
      expect(head[100], 0, reason: 'min zoom');
      expect(head[101], 15, reason: 'max zoom (Protomaps 플래닛 빌드 기준)');
    });

    test('출품 규모에 맞는 크기다 (APK 부담 확인)', () {
      final int bytes = archive.lengthSync();
      expect(bytes, greaterThan(100 * 1024), reason: '너무 작으면 추출이 실패한 것');
      expect(
        bytes,
        lessThan(20 * 1024 * 1024),
        reason: '20MB를 넘으면 bbox를 좁혀야 한다',
      );
    });
  });

  group('아카이브 범위와 지역 bounds', () {
    late List<Region> regions;

    setUpAll(() {
      regions = <Region>[
        _loadSeed('huinnyeoul.json'),
        _loadSeed('gamcheon.json'),
      ];
    });

    test('두 지역 bounds가 타일 커버리지 안에 완전히 들어간다', () {
      for (final Region region in regions) {
        expect(
          region.bounds.minLat >= kTileMinLat &&
              region.bounds.maxLat <= kTileMaxLat &&
              region.bounds.minLng >= kTileMinLng &&
              region.bounds.maxLng <= kTileMaxLng,
          isTrue,
          reason:
              '${region.id} bounds(${region.bounds.minLat}~${region.bounds.maxLat}, '
              '${region.bounds.minLng}~${region.bounds.maxLng})가 '
              '타일 범위($kTileMinLat~$kTileMaxLat, $kTileMinLng~$kTileMaxLng) 밖입니다 '
              '→ docs/pmtiles-pipeline.md 의 bbox로 재추출 필요',
        );
      }
    });

    test('모든 체크포인트가 타일 커버리지 안에 있다', () {
      for (final Region region in regions) {
        for (final Checkpoint c in region.checkpoints) {
          final bool inside =
              c.coord.latitude >= kTileMinLat &&
              c.coord.latitude <= kTileMaxLat &&
              c.coord.longitude >= kTileMinLng &&
              c.coord.longitude <= kTileMaxLng;
          expect(inside, isTrue, reason: '${region.id}/${c.id} 가 타일 범위 밖');
        }
      }
    });

    test('bbox 문자열이 pmtiles extract 순서와 일치한다', () {
      // --bbox=minLon,minLat,maxLon,maxLat
      const RegionBounds bounds = RegionBounds(
        minLat: kTileMinLat,
        minLng: kTileMinLng,
        maxLat: kTileMaxLat,
        maxLng: kTileMaxLng,
      );
      expect(bounds.toPmTilesBbox(), '129.0,35.07,129.055,35.105');
    });

    test('두 마을 사이 이동 구간도 커버된다', () {
      const Distance distance = Distance();
      final LatLng hy = regions.first.bounds.center;
      final LatLng gc = regions.last.bounds.center;
      final double gapM = distance.as(LengthUnit.Meter, hy, gc);
      expect(
        gapM,
        greaterThan(2000),
        reason: '두 마을이 실제로 떨어져 있어야 한다(교통 연결 안내의 전제)',
      );
      // 중간 지점이 타일 범위 안이어야 이동 경로를 지도로 보여줄 수 있다.
      final LatLng mid = LatLng(
        (hy.latitude + gc.latitude) / 2,
        (hy.longitude + gc.longitude) / 2,
      );
      expect(mid.latitude >= kTileMinLat && mid.latitude <= kTileMaxLat, isTrue);
      expect(
        mid.longitude >= kTileMinLng && mid.longitude <= kTileMaxLng,
        isTrue,
      );
    });
  });

  group('TileArchiveService', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('wayu_tiles_test');
    });

    tearDown(() {
      if (temp.existsSync()) {
        temp.deleteSync(recursive: true);
      }
    });

    TileArchiveService serviceWith(_FakeBundle bundle) => TileArchiveService(
      bundle: bundle,
      directoryProvider: () async => temp,
    );

    test('에셋을 파일로 꺼낸다', () async {
      final _FakeBundle bundle = _FakeBundle(
        Uint8List.fromList(List<int>.filled(2048, 7)),
      );
      final File file = await serviceWith(bundle).ensureExtracted();

      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), 2048);
      expect(file.path, endsWith('wayu-busan.pmtiles'));
      expect(bundle.loadCount, 1);
    });

    test('같은 크기 파일이 이미 있으면 다시 쓰지 않는다', () async {
      final _FakeBundle bundle = _FakeBundle(
        Uint8List.fromList(List<int>.filled(1024, 1)),
      );
      final TileArchiveService first = serviceWith(bundle);
      final File file = await first.ensureExtracted();
      final DateTime writtenAt = file.lastModifiedSync();

      // 새 서비스 인스턴스(앱 재시작 상황)로 다시 요청.
      final File again = await serviceWith(bundle).ensureExtracted();
      expect(again.lastModifiedSync(), writtenAt, reason: '재복사가 일어났습니다');
    });

    test('에셋 크기가 바뀌면 갱신한다 (앱 업데이트 시나리오)', () async {
      final _FakeBundle bundle = _FakeBundle(
        Uint8List.fromList(List<int>.filled(1024, 1)),
      );
      await serviceWith(bundle).ensureExtracted();

      bundle.payload = Uint8List.fromList(List<int>.filled(4096, 2));
      final File updated = await serviceWith(bundle).ensureExtracted();
      expect(updated.lengthSync(), 4096);
    });

    test('동시 호출이 한 번만 복사한다', () async {
      final _FakeBundle bundle = _FakeBundle(
        Uint8List.fromList(List<int>.filled(512, 3)),
      );
      final TileArchiveService service = serviceWith(bundle);

      await Future.wait<File>(<Future<File>>[
        service.ensureExtracted(),
        service.ensureExtracted(),
        service.ensureExtracted(),
      ]);

      expect(bundle.loadCount, 1);
    });

    test('임시 파일을 남기지 않는다', () async {
      final _FakeBundle bundle = _FakeBundle(
        Uint8List.fromList(List<int>.filled(256, 9)),
      );
      await serviceWith(bundle).ensureExtracted();

      final List<String> leftovers = temp
          .listSync()
          .map((FileSystemEntity e) => e.path)
          .where((String p) => p.endsWith('.tmp'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('에셋이 없으면 원인을 담아 실패하고, 실패를 캐시하지 않는다', () async {
      final TileArchiveService service = TileArchiveService(
        bundle: _FakeBundle(Uint8List(0)),
        directoryProvider: () async => temp,
        assetPath: 'assets/tiles/does-not-exist.pmtiles',
      );

      await expectLater(
        service.ensureExtracted(),
        throwsA(
          isA<TileArchiveException>().having(
            (TileArchiveException e) => e.message,
            'message',
            contains('준비하지 못했습니다'),
          ),
        ),
      );
      // 두 번째 호출도 같은 예외를 던져야 한다(성공으로 캐시되지 않음).
      await expectLater(
        service.ensureExtracted(),
        throwsA(isA<TileArchiveException>()),
      );
    });
  });

  group('저작자 표시 (ODbL 의무)', () {
    test('OpenStreetMap과 Protomaps를 모두 명시한다', () {
      expect(kMapAttribution, contains('OpenStreetMap'));
      expect(kMapAttribution, contains('Protomaps'));
    });

    test('파이프라인 문서가 존재하고 재현 명령을 담고 있다', () {
      final File doc = File('docs/pmtiles-pipeline.md');
      expect(doc.existsSync(), isTrue);
      final String text = doc.readAsStringSync();
      expect(text, contains('pmtiles extract'));
      expect(text, contains('--bbox=129.000,35.070,129.055,35.105'));
      expect(
        text,
        contains('tile.openstreetmap.org'),
        reason: '규칙 3(OSM 타일서버 미사용)을 명시해야 한다',
      );
    });
  });

  group('시드 검증이 여전히 통과한다 (지도 추가 후 회귀 확인)', () {
    test('validateAll 오류 없음', () {
      const RegionValidator validator = RegionValidator();
      final ValidationResult result = validator.validateAll(<Region>[
        _loadSeed('huinnyeoul.json'),
        _loadSeed('gamcheon.json'),
      ]);
      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    });
  });
}
