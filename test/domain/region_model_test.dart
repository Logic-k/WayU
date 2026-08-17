import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/models/schema_version.dart';

import '../support/region_fixtures.dart';

void main() {
  group('Region.fromJson', () {
    test('유효한 JSON을 파싱한다', () {
      final Region region = Region.fromJson(validRegionJson());

      expect(region.id, 'testville');
      expect(region.schemaVersion, kRegionSchemaVersion);
      expect(region.checkpoints, hasLength(3));
      expect(region.courses, hasLength(1));
      expect(region.name.resolve(AppLocale.zhHant), '테스트마을-Hant');
      expect(region.checkpoints.first.coord.latitude, closeTo(35.0720, 1e-9));
    });

    test('schemaVersion이 다르면 거부한다 (조용한 오독 방지)', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson())
        ..['schemaVersion'] = 1;

      expect(
        () => Region.fromJson(json),
        throwsA(
          isA<RegionParseException>().having(
            (RegionParseException e) => e.message,
            'message',
            contains('지원하지 않습니다'),
          ),
        ),
      );
    });

    test('schemaVersion이 없으면 거부한다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson())
        ..remove('schemaVersion');

      expect(() => Region.fromJson(json), throwsA(isA<RegionParseException>()));
    });

    test('타입이 어긋난 필드는 예외 대신 기본값으로 흡수한다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson())
        ..['dataSources'] = 'not-a-list'
        ..['checkpoints'] = <dynamic>[];

      final Region region = Region.fromJson(json);
      expect(region.dataSources, isEmpty);
      expect(region.checkpoints, isEmpty);
    });
  });

  group('직렬화 라운드트립', () {
    test('toJson → fromJson 이 모든 값을 보존한다', () {
      final Region original = Region.fromJson(validRegionJson());
      final Region restored = Region.fromJson(
        json.decode(json.encode(original.toJson())) as Map<String, dynamic>,
      );

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.bounds, original.bounds);
      expect(restored.dataSources, original.dataSources);
      expect(restored.checkpoints, original.checkpoints);
      expect(restored.courses, original.courses);
    });

    test('CoordSource·Difficulty enum 이 문자열로 왕복한다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
          ['coordSource'] = 'busan-attraction-api';
      (json['courses'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
          ['difficulty'] = 'hard';

      final Region region = Region.fromJson(json);
      expect(region.checkpoints.first.coordSource, CoordSource.busanAttractionApi);
      expect(region.courses.first.difficulty, CourseDifficulty.hard);

      final Map<String, dynamic> encoded = region.toJson();
      final List<Map<String, dynamic>> cps =
          (encoded['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(cps.first['coordSource'], 'busan-attraction-api');
    });

    test('알 수 없는 enum 값은 안전한 기본값으로 떨어진다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
          ['coordSource'] = 'wishful-thinking';

      final Region region = Region.fromJson(json);
      expect(region.checkpoints.first.coordSource, CoordSource.estimate);
      expect(region.checkpoints.first.coordSource.isVerified, isFalse);
    });
  });

  group('조회 헬퍼', () {
    test('checkpointById / checkpointsForCourse', () {
      final Region region = Region.fromJson(validRegionJson());

      expect(region.checkpointById('tv-02')?.id, 'tv-02');
      expect(region.checkpointById('없음'), isNull);

      final List<Checkpoint> stops = region.checkpointsForCourse(
        region.courses.first,
      );
      expect(
        stops.map((Checkpoint c) => c.id),
        <String>['tv-01', 'tv-02', 'tv-03'],
      );
    });
  });

  group('RegionBounds', () {
    test('contains 는 경계값을 포함한다', () {
      const RegionBounds bounds = RegionBounds(
        minLat: 35.0,
        minLng: 129.0,
        maxLat: 35.1,
        maxLng: 129.1,
      );
      expect(bounds.contains(LatLng(35.0, 129.0)), isTrue);
      expect(bounds.contains(LatLng(35.1, 129.1)), isTrue);
      expect(bounds.contains(LatLng(35.2, 129.0)), isFalse);
    });

    test('toPmTilesBbox 는 minLon,minLat,maxLon,maxLat 순서', () {
      const RegionBounds bounds = RegionBounds(
        minLat: 35.0,
        minLng: 129.0,
        maxLat: 35.1,
        maxLng: 129.1,
      );
      expect(bounds.toPmTilesBbox(), '129.0,35.0,129.1,35.1');
    });
  });

  group('CheckinSpec', () {
    test('QR 페이로드 형식은 wayu:v1:<region>:<checkpoint>', () {
      expect(
        CheckinSpec.buildQrPayload(regionId: 'gamcheon', checkpointId: 'gc-01'),
        'wayu:v1:gamcheon:gc-01',
      );
      expect(kQrPayloadPrefix, 'wayu:v1');
    });
  });

  group('Accessibility', () {
    test('isBarrierFree 는 세 조건이 모두 맞을 때만 참', () {
      const Accessibility free = Accessibility(
        stairs: 0,
        steepGrade: false,
        wheelchair: true,
      );
      const Accessibility stairsOnly = Accessibility(
        stairs: 12,
        steepGrade: false,
        wheelchair: true,
      );
      expect(free.isBarrierFree, isTrue);
      expect(stairsOnly.isBarrierFree, isFalse);
    });
  });
}

/// LatLng 생성을 테스트에서 간결하게 쓰기 위한 래퍼.
class LatLngLike {
  const LatLngLike(this.lat, this.lng);

  final double lat;
  final double lng;

  LatLng get value => LatLng(lat, lng);
}
