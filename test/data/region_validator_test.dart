import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/data/regions/region_validator.dart';
import 'package:wayu/domain/models/region.dart';

import '../support/region_fixtures.dart';

const RegionValidator _validator = RegionValidator();

ValidationResult _validate(Map<String, dynamic> json) =>
    _validator.validate(Region.fromJson(json));

/// 지정한 경로에 오류가 하나 이상 있는지.
Matcher _hasErrorAt(String pathFragment) => predicate<ValidationResult>(
  (ValidationResult r) =>
      r.errors.any((ValidationIssue i) => i.path.contains(pathFragment)),
  '오류 경로에 "$pathFragment" 포함',
);

void main() {
  test('픽스처는 오류 없이 통과한다 (기준선)', () {
    final ValidationResult result = _validate(validRegionJson());
    expect(result.isValid, isTrue, reason: result.toString());
    expect(result.errors, isEmpty);
  });

  group('로케일 완전성', () {
    test('번체 누락을 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[1]['name']
          as Map<String, dynamic>)['zh-Hant'] = '';

      final ValidationResult result = _validate(json);
      expect(result, _hasErrorAt('checkpoints/tv-02/name'));
      expect(
        result.errors.first.message,
        contains('zh-Hant'),
      );
    });

    test('story·qrLocationHint 도 4로케일을 요구한다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      final Map<String, dynamic> cp =
          (json['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()[0];
      (cp['story'] as Map<String, dynamic>)['zh-Hans'] = '  ';
      (cp['qrLocationHint'] as Map<String, dynamic>).remove('en');

      final ValidationResult result = _validate(json);
      expect(result, _hasErrorAt('tv-01/story'));
      expect(result, _hasErrorAt('tv-01/qrLocationHint'));
    });
  });

  group('id 규칙', () {
    test('중복 id를 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()[1]['id'] =
          'tv-01';

      expect(_validate(json), _hasErrorAt('checkpoints/tv-01/id'));
    });

    test('대문자·공백이 든 id를 거부한다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson())
        ..['id'] = 'TestVille';

      expect(_validate(json), _hasErrorAt('/id'));
    });
  });

  group('좌표', () {
    test('bounds 밖 좌표를 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[2]['coord']
          as Map<String, dynamic>)['lat'] = 35.5;

      expect(_validate(json), _hasErrorAt('tv-03/coord'));
    });

    test('위경도가 뒤바뀐 bounds를 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      json['bounds'] = <String, dynamic>{
        'minLat': 129.040,
        'minLng': 35.070,
        'maxLat': 129.050,
        'maxLng': 35.080,
      };

      expect(_validate(json), _hasErrorAt('bounds'));
    });

    test('추정 좌표는 경고로 남는다(오류 아님)', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      for (final Map<String, dynamic> cp
          in (json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()) {
        cp['coordSource'] = 'estimate';
      }

      final ValidationResult result = _validate(json);
      expect(result.isValid, isTrue);
      expect(result.warnings, hasLength(3));
      expect(result.warnings.first.message, contains('추정 좌표'));
    });
  });

  group('체크인 (규칙 5)', () {
    test('QR 페이로드가 없으면 오류 — GPS 단독 체크인 금지', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['checkin']
          as Map<String, dynamic>)['qrPayload'] = '';

      final ValidationResult result = _validate(json);
      expect(result, _hasErrorAt('tv-01/checkin.qrPayload'));
      expect(result.errors.first.message, contains('GPS 단독'));
    });

    test('QR 페이로드 형식이 다르면 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['checkin']
          as Map<String, dynamic>)['qrPayload'] = 'wayu:v1:wrong:tv-01';

      expect(_validate(json), _hasErrorAt('tv-01/checkin.qrPayload'));
    });

    test('GPS 반경 허용 범위를 벗어나면 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['checkin']
          as Map<String, dynamic>)['gpsRadiusM'] = 500;

      expect(_validate(json), _hasErrorAt('tv-01/checkin.gpsRadiusM'));
    });
  });

  group('접근성', () {
    test('휠체어 가능인데 계단이 있으면 모순으로 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['accessibility']
          as Map<String, dynamic>)['stairs'] = 30;

      expect(_validate(json), _hasErrorAt('tv-01/accessibility'));
    });
  });

  group('혼잡 힌트', () {
    test('peak 형식이 어긋나면 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['crowdHint']
          as Map<String, dynamic>)['peak'] = '오후';

      expect(_validate(json), _hasErrorAt('tv-01/crowdHint.peak'));
    });

    test('공공데이터가 아닌 출처는 경고', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['crowdHint']
          as Map<String, dynamic>)['source'] = 'estimate';

      final ValidationResult result = _validate(json);
      expect(result.isValid, isTrue);
      expect(
        result.warnings.any((ValidationIssue i) => i.message.contains('공공데이터')),
        isTrue,
      );
    });
  });

  group('코스', () {
    test('존재하지 않는 체크포인트 참조를 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['courses'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
              ['checkpointIds'] =
          <String>['tv-01', 'tv-99'];

      expect(_validate(json), _hasErrorAt('checkpointIds'));
    });

    test('같은 체크포인트 반복을 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['courses'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
              ['checkpointIds'] =
          <String>['tv-01', 'tv-01', 'tv-02'];

      expect(_validate(json), _hasErrorAt('checkpointIds'));
    });

    test('소요 시간이 물리적으로 불가능하면 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['courses'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
          ['durationMin'] = 1;

      expect(_validate(json), _hasErrorAt('durationMin'));
    });

    test('소요 시간이 지나치게 길어도 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      (json['courses'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
          ['durationMin'] = 600;

      expect(_validate(json), _hasErrorAt('durationMin'));
    });

    test('좌표가 사실상 같은 인접 구간을 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      ((json['checkpoints'] as List<dynamic>)
          .cast<Map<String, dynamic>>()[1]['coord'] as Map<String, dynamic>)
        ..['lat'] = 35.0720
        ..['lng'] = 129.0420;

      expect(_validate(json), _hasErrorAt('leg/'));
    });

    test('너무 먼 인접 구간을 잡는다', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      // bounds 를 넓히고 마지막 지점을 멀리 보낸다.
      json['bounds'] = <String, dynamic>{
        'minLat': 35.070,
        'minLng': 129.040,
        'maxLat': 35.090,
        'maxLng': 129.060,
      };
      ((json['checkpoints'] as List<dynamic>)
          .cast<Map<String, dynamic>>()[2]['coord'] as Map<String, dynamic>)
        ..['lat'] = 35.0850
        ..['lng'] = 129.0500;

      expect(_validate(json), _hasErrorAt('leg/'));
    });

    test('easy 코스에 급경사가 섞이면 경고', () {
      final Map<String, dynamic> json = deepCopy(validRegionJson());
      final Map<String, dynamic> access =
          (json['checkpoints'] as List<dynamic>)
                  .cast<Map<String, dynamic>>()[1]['accessibility']
              as Map<String, dynamic>;
      access['steepGrade'] = true;
      access['wheelchair'] = false;
      (json['courses'] as List<dynamic>).cast<Map<String, dynamic>>()[0]
          ['difficulty'] = 'easy';

      final ValidationResult result = _validate(json);
      expect(result.isValid, isTrue);
      expect(
        result.warnings.any((ValidationIssue i) => i.path.contains('difficulty')),
        isTrue,
      );
    });
  });

  group('validateAll (지역 간 충돌)', () {
    test('지역이 달라도 QR 페이로드가 겹치면 잡는다', () {
      final Map<String, dynamic> a = deepCopy(validRegionJson());
      final Map<String, dynamic> b = deepCopy(validRegionJson())
        ..['id'] = 'othertown';
      // b의 QR 페이로드를 a와 동일하게(= 실수로 복붙한 상황) 만든다.
      for (final Map<String, dynamic> cp
          in (b['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        (cp['checkin'] as Map<String, dynamic>)['qrPayload'] =
            'wayu:v1:testville:${cp['id']}';
      }

      final ValidationResult result = _validator.validateAll(<Region>[
        Region.fromJson(a),
        Region.fromJson(b),
      ]);

      expect(
        result.errors.any((ValidationIssue i) => i.message.contains('중복')),
        isTrue,
      );
    });

    test('지역 id 중복을 잡는다', () {
      final Region region = Region.fromJson(validRegionJson());
      final ValidationResult result = _validator.validateAll(<Region>[
        region,
        region,
      ]);

      expect(
        result.errors.any((ValidationIssue i) => i.message.contains('지역 id')),
        isTrue,
      );
    });
  });
}
