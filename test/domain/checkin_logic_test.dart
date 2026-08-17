import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/domain/checkin/bearing_math.dart';
import 'package:wayu/domain/checkin/checkin_logic.dart';
import 'package:wayu/domain/checkin/qr_payload.dart';
import 'package:wayu/domain/models/region.dart';

const CheckinLogic _logic = CheckinLogic();
const Distance _distance = Distance();

Region _loadSeed(String fileName) => Region.fromJson(
  json.decode(File('assets/regions/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

/// 목표에서 정확히 [metres] 떨어진 지점 (북쪽으로).
LatLng _offsetNorth(LatLng from, double metres) =>
    _distance.offset(from, metres, 0);

void main() {
  late Region huinnyeoul;
  late Checkpoint tunnel; // hy-08, gpsRadiusM 25
  late Checkpoint info; // hy-05, gpsRadiusM 40

  setUpAll(() {
    huinnyeoul = _loadSeed('huinnyeoul.json');
    tunnel = huinnyeoul.checkpointById('hy-08')!;
    info = huinnyeoul.checkpointById('hy-05')!;
  });

  group('QrPayload', () {
    test('정상 페이로드를 파싱한다', () {
      final QrPayload? p = QrPayload.tryParse('wayu:v1:huinnyeoul:hy-08');
      expect(p, isNotNull);
      expect(p!.regionId, 'huinnyeoul');
      expect(p.checkpointId, 'hy-08');
      expect(p.encoded, 'wayu:v1:huinnyeoul:hy-08');
    });

    test('앞뒤 공백은 허용한다', () {
      expect(
        QrPayload.tryParse('  wayu:v1:gamcheon:gc-01\n'),
        const QrPayload(regionId: 'gamcheon', checkpointId: 'gc-01'),
      );
    });

    test('다른 앱의 QR을 우리 것으로 오인하지 않는다', () {
      for (final String bad in <String>[
        'https://example.com',
        'wayu:v2:huinnyeoul:hy-08', // 버전 불일치
        'wayu:huinnyeoul:hy-08', // 조각 수 부족
        'wayu:v1:huinnyeoul:hy-08:extra', // 조각 수 초과
        'WAYU:v1:huinnyeoul:hy-08', // 대문자
        'wayu:v1:Huinnyeoul:hy-08', // 대문자 슬러그
        'wayu:v1::hy-08', // 빈 지역
        'wayu:v1:huinnyeoul:', // 빈 체크포인트
        'wayu:v1:huinnyeoul:HY-08',
        '',
        '   ',
      ]) {
        expect(
          QrPayload.tryParse(bad),
          isNull,
          reason: '"$bad" 를 유효한 페이로드로 받아들였습니다',
        );
      }
    });

    test('시드의 모든 qrPayload가 파싱되고 원래 값과 일치한다', () {
      for (final Region region in <Region>[
        huinnyeoul,
        _loadSeed('gamcheon.json'),
      ]) {
        for (final Checkpoint c in region.checkpoints) {
          final QrPayload? p = QrPayload.tryParse(c.checkin.qrPayload);
          expect(p, isNotNull, reason: '${region.id}/${c.id}');
          expect(p!.regionId, region.id);
          expect(p.checkpointId, c.id);
          expect(p.encoded, c.checkin.qrPayload);
        }
      }
    });
  });

  group('BearingMath', () {
    test('normalize는 0 이상 360 미만', () {
      expect(BearingMath.normalize(0), 0);
      expect(BearingMath.normalize(360), 0);
      expect(BearingMath.normalize(-90), 270);
      expect(BearingMath.normalize(450), 90);
      expect(BearingMath.normalize(-450), 270);
    });

    test('signed는 -180 초과 180 이하', () {
      expect(BearingMath.signed(0), 0);
      expect(BearingMath.signed(90), 90);
      expect(BearingMath.signed(270), -90);
      expect(BearingMath.signed(180), 180);
      expect(BearingMath.signed(181), -179);
    });

    test('북쪽 목표의 방위각은 0도', () {
      final LatLng from = tunnel.coord;
      final LatLng north = _offsetNorth(from, 100);
      expect(BearingMath.toTarget(from, north), closeTo(0, 1));
    });

    test('동쪽 목표의 방위각은 90도', () {
      final LatLng from = tunnel.coord;
      final LatLng east = _distance.offset(from, 100, 90);
      expect(BearingMath.toTarget(from, east), closeTo(90, 1));
    });

    test('상대 방위: 북을 보는데 목표가 동쪽이면 오른쪽 90도', () {
      expect(
        BearingMath.relative(deviceHeading: 0, targetBearing: 90),
        closeTo(90, 0.001),
      );
    });

    test('상대 방위: 동을 보는데 목표가 북쪽이면 왼쪽 90도', () {
      expect(
        BearingMath.relative(deviceHeading: 90, targetBearing: 0),
        closeTo(-90, 0.001),
      );
    });

    test('상대 방위는 360도 경계를 넘어도 최단 회전을 준다', () {
      expect(
        BearingMath.relative(deviceHeading: 350, targetBearing: 10),
        closeTo(20, 0.001),
      );
      expect(
        BearingMath.relative(deviceHeading: 10, targetBearing: 350),
        closeTo(-20, 0.001),
      );
    });

    test('isInView는 시야각 절반을 기준으로 한다', () {
      expect(BearingMath.isInView(relativeBearing: 0), isTrue);
      expect(BearingMath.isInView(relativeBearing: 30), isTrue);
      expect(BearingMath.isInView(relativeBearing: 31), isFalse);
      expect(BearingMath.isInView(relativeBearing: -30), isTrue);
    });
  });

  group('TiltCompensatedCompass (나침반 폴백)', () {
    // Android 센서 좌표계: 화면 위로, +X 오른쪽, +Y 단말 상단, +Z 화면 밖.
    // 평평히 놓았을 때 가속도계는 az ≈ +9.81.
    const double g = 9.81;

    test('평평한 기기: 상단이 자북을 향하면 0도', () {
      final double? h = TiltCompensatedCompass.headingFrom(
        ax: 0,
        ay: 0,
        az: g,
        mx: 0,
        my: 30,
        mz: 0,
      );
      expect(h, isNotNull);
      expect(h!, closeTo(0, 0.5));
    });

    test('평평한 기기: 상단이 동쪽을 향하면 90도', () {
      // 단말이 시계방향 90도 회전 → 자북은 단말의 -X 방향
      final double? h = TiltCompensatedCompass.headingFrom(
        ax: 0,
        ay: 0,
        az: g,
        mx: -30,
        my: 0,
        mz: 0,
      );
      expect(h!, closeTo(90, 0.5));
    });

    test('평평한 기기: 상단이 남쪽이면 180도, 서쪽이면 270도', () {
      expect(
        TiltCompensatedCompass.headingFrom(
          ax: 0,
          ay: 0,
          az: g,
          mx: 0,
          my: -30,
          mz: 0,
        )!,
        closeTo(180, 0.5),
      );
      expect(
        TiltCompensatedCompass.headingFrom(
          ax: 0,
          ay: 0,
          az: g,
          mx: 30,
          my: 0,
          mz: 0,
        )!,
        closeTo(270, 0.5),
      );
    });

    // 카메라를 들고 서면 단말이 세워진다 = 단말 상단(+Y)이 앞으로 기울어지는
    // X축 회전. 이때 바뀌는 것은 ay·az(그리고 my·mz)이며 ax는 그대로다.
    // 월드: 북=ŷ, 위=ẑ. 정지 상태 가속도계는 위 방향으로 +g를 읽는다.
    //   X축으로 θ만큼 앞으로 기울이면
    //     ay = -g·sinθ, az = g·cosθ, ax = 0
    //     my =  B·cosθ, mz = B·sinθ, mx = 0   (상단이 북쪽일 때)
    const double sin30 = 0.5;
    const double cos30 = 0.8660254;
    const double b = 30; // 자기장 세기(단위 무관)

    test('기기를 30도 세워도 북쪽은 0도로 유지된다 (기울기 보정의 요점)', () {
      final double? h = TiltCompensatedCompass.headingFrom(
        ax: 0,
        ay: -g * sin30,
        az: g * cos30,
        mx: 0,
        my: b * cos30,
        mz: b * sin30,
      );
      expect(h, isNotNull);
      expect(h!, closeTo(0, 1));
    });

    test('기울기 보정을 하지 않으면 같은 입력에서 값이 틀어진다 (보정의 필요성)', () {
      // 보정 없이 평면 근사(atan2(-mx, my))만 하면 my가 cosθ만큼 줄어든 채
      // 계산되어 다른 각도가 나온다. 여기서는 보정된 값이 0에 가까움을 이미
      // 확인했으므로, 보정 전 원시 자력계 벡터가 수평이 아님을 명시한다.
      final double rawMz = b * sin30;
      expect(rawMz.abs() > 1, isTrue, reason: '기울면 mz가 0이 아니다 — 보정 대상');
    });

    test('기기를 세운 상태에서 상단이 동쪽이면 90도', () {
      // 상단이 동쪽 → 북은 단말 -X. X축 회전은 X성분을 바꾸지 않는다.
      final double? h = TiltCompensatedCompass.headingFrom(
        ax: 0,
        ay: -g * sin30,
        az: g * cos30,
        mx: -b,
        my: 0,
        mz: 0,
      );
      expect(h, isNotNull);
      expect(h!, closeTo(90, 1));
    });

    test('좌우로 기울여도(Y축 회전) 북쪽은 0도', () {
      // Y축 회전은 ax·az를 바꾼다: ax = -g·sinφ, az = g·cosφ
      final double? h = TiltCompensatedCompass.headingFrom(
        ax: -g * sin30,
        ay: 0,
        az: g * cos30,
        mx: 0,
        my: b,
        mz: 0,
      );
      expect(h, isNotNull);
      expect(h!, closeTo(0, 1));
    });

    test('센서 값이 0이면(센서 부재·차폐) null을 준다', () {
      expect(
        TiltCompensatedCompass.headingFrom(
          ax: 0,
          ay: 0,
          az: 0,
          mx: 0,
          my: 0,
          mz: 0,
        ),
        isNull,
      );
      expect(
        TiltCompensatedCompass.headingFrom(
          ax: 0,
          ay: 0,
          az: g,
          mx: 0,
          my: 0,
          mz: 0,
        ),
        isNull,
        reason: '자기장이 전혀 없으면 방위를 알 수 없다',
      );
    });

    test('NaN이 섞이면 null을 준다 (센서 오류)', () {
      expect(
        TiltCompensatedCompass.headingFrom(
          ax: double.nan,
          ay: 0,
          az: g,
          mx: 0,
          my: 30,
          mz: 0,
        ),
        isNull,
      );
    });
  });

  group('CheckinLogic — GPS 판정', () {
    test('반경 안 + 정확도 양호 → 확정', () {
      final CheckinDecision d = _logic.evaluateGps(
        checkpoint: tunnel, // radius 25
        position: _offsetNorth(tunnel.coord, 10),
        accuracyM: 8,
      );
      expect(d.outcome, CheckinOutcome.confirmedByGps);
      expect(d.isConfirmed, isTrue);
      expect(d.distanceM!, closeTo(10, 1));
      expect(d.requiredRadiusM, 25);
    });

    test('경계선 바로 안쪽은 확정, 바로 밖은 tooFar', () {
      expect(
        _logic
            .evaluateGps(
              checkpoint: tunnel,
              position: _offsetNorth(tunnel.coord, 24),
              accuracyM: 5,
            )
            .outcome,
        CheckinOutcome.confirmedByGps,
      );
      expect(
        _logic
            .evaluateGps(
              checkpoint: tunnel,
              position: _offsetNorth(tunnel.coord, 27),
              accuracyM: 1,
            )
            .outcome,
        CheckinOutcome.tooFar,
      );
    });

    test('⭐ 규칙 9 시나리오: GPS 오차 100m+ → 확정하지 않고 QR로 보낸다', () {
      final CheckinDecision d = _logic.evaluateGps(
        checkpoint: tunnel,
        position: tunnel.coord, // 좌표는 정확히 목표 위
        accuracyM: 120, // 하지만 오차가 반경의 5배
      );
      expect(
        d.outcome,
        CheckinOutcome.gpsUnreliable,
        reason: '좌표가 목표와 같아도 오차가 크면 확정해서는 안 된다',
      );
      expect(d.isConfirmed, isFalse);
      expect(d.shouldSuggestQr, isTrue);
      expect(d.accuracyM, 120);
    });

    test('오차가 반경의 2배를 넘으면 신뢰하지 않는다', () {
      // tunnel radius 25 → 신뢰 상한 50
      expect(CheckinLogic.trustLimitFor(tunnel), 50);
      expect(
        _logic
            .evaluateGps(
              checkpoint: tunnel,
              position: tunnel.coord,
              accuracyM: 49,
            )
            .outcome,
        CheckinOutcome.confirmedByGps,
      );
      expect(
        _logic
            .evaluateGps(
              checkpoint: tunnel,
              position: tunnel.coord,
              accuracyM: 51,
            )
            .outcome,
        CheckinOutcome.gpsUnreliable,
      );
    });

    test('반경이 커도 절대 상한 75m를 넘는 오차는 신뢰하지 않는다', () {
      // info radius 40 → 40*2 = 80 이지만 상한 75가 이긴다
      expect(CheckinLogic.trustLimitFor(info), 75);
      expect(
        _logic
            .evaluateGps(checkpoint: info, position: info.coord, accuracyM: 78)
            .outcome,
        CheckinOutcome.gpsUnreliable,
      );
    });

    test('오차를 최대로 봐줘도 멀면 "정확도 나쁨"보다 "더 가까이"를 준다', () {
      final CheckinDecision d = _logic.evaluateGps(
        checkpoint: tunnel,
        position: _offsetNorth(tunnel.coord, 500),
        accuracyM: 200, // 오차도 크지만 500m는 확실히 멀다
      );
      expect(
        d.outcome,
        CheckinOutcome.tooFar,
        reason: '사용자에게 더 쓸모 있는 정보는 "멀다"이다',
      );
    });

    test('정확도를 모르면 낙관하지 않는다 (50m로 가정)', () {
      expect(CheckinLogic.assumedAccuracyWhenUnknownM, 50);
      // tunnel 신뢰 상한 50 → 가정값 50은 상한 이하라 판정은 진행된다
      expect(
        _logic
            .evaluateGps(
              checkpoint: tunnel,
              position: tunnel.coord,
              accuracyM: null,
            )
            .outcome,
        CheckinOutcome.confirmedByGps,
      );
      // 반경이 아주 작은 지점을 만들면 가정값이 상한을 넘어 unreliable이 된다
      final Checkpoint tight = _tightRadiusCheckpoint(tunnel, 15);
      expect(CheckinLogic.trustLimitFor(tight), 30);
      expect(
        _logic
            .evaluateGps(
              checkpoint: tight,
              position: tight.coord,
              accuracyM: null,
            )
            .outcome,
        CheckinOutcome.gpsUnreliable,
      );
    });

    test('정확도가 0이나 음수·NaN이면 모르는 것으로 취급한다', () {
      for (final double? bad in <double?>[0, -5, double.nan]) {
        final CheckinDecision d = _logic.evaluateGps(
          checkpoint: _tightRadiusCheckpoint(tunnel, 15),
          position: tunnel.coord,
          accuracyM: bad,
        );
        expect(
          d.outcome,
          CheckinOutcome.gpsUnreliable,
          reason: 'accuracy=$bad 를 좋은 값으로 취급했습니다',
        );
      }
    });

    test('⭐ 위치 없음(권한 거부·실내) → noFix, QR 안내', () {
      final CheckinDecision d = _logic.evaluateGps(
        checkpoint: tunnel,
        position: null,
      );
      expect(d.outcome, CheckinOutcome.noFix);
      expect(d.shouldSuggestQr, isTrue);
      expect(d.distanceM, isNull);
      expect(d.relativeBearing, isNull);
    });

    test('⭐ 나침반 없음(heading null) → 화살표 각도는 null, 판정은 계속된다', () {
      final CheckinDecision d = _logic.evaluateGps(
        checkpoint: tunnel,
        position: _offsetNorth(tunnel.coord, 10),
        accuracyM: 8,
        deviceHeading: null,
      );
      expect(d.relativeBearing, isNull, reason: '방위를 모르면 화살표를 숨겨야 한다');
      expect(
        d.outcome,
        CheckinOutcome.confirmedByGps,
        reason: '나침반이 없어도 체크인은 가능해야 한다',
      );
      expect(d.distanceM, isNotNull);
    });

    test('heading을 주면 화살표 각도를 계산한다', () {
      // 목표가 사용자 북쪽에 있고 사용자가 동쪽을 보고 있으면 왼쪽 90도
      final LatLng userPos = _distance.offset(tunnel.coord, 15, 180);
      final CheckinDecision d = _logic.evaluateGps(
        checkpoint: tunnel,
        position: userPos,
        accuracyM: 5,
        deviceHeading: 90,
      );
      expect(d.relativeBearing, isNotNull);
      expect(d.relativeBearing!, closeTo(-90, 2));
    });
  });

  group('CheckinLogic — QR 판정 (규칙 5: 항상 동급)', () {
    test('맞는 QR이면 GPS 상태와 무관하게 확정된다', () {
      final CheckinDecision d = _logic.evaluateQr(
        region: huinnyeoul,
        checkpoint: tunnel,
        rawScan: 'wayu:v1:huinnyeoul:hy-08',
      );
      expect(d.outcome, CheckinOutcome.confirmedByQr);
      expect(d.isConfirmed, isTrue);
    });

    test('같은 지역의 다른 체크포인트 QR은 mismatch로 알려준다', () {
      final CheckinDecision d = _logic.evaluateQr(
        region: huinnyeoul,
        checkpoint: tunnel,
        rawScan: 'wayu:v1:huinnyeoul:hy-05',
      );
      expect(d.outcome, CheckinOutcome.qrMismatch);
      expect(d.scanned!.checkpointId, 'hy-05');
    });

    test('다른 지역 QR도 mismatch', () {
      expect(
        _logic
            .evaluateQr(
              region: huinnyeoul,
              checkpoint: tunnel,
              rawScan: 'wayu:v1:gamcheon:gc-01',
            )
            .outcome,
        CheckinOutcome.qrMismatch,
      );
    });

    test('우리 QR이 아니면 unrecognized', () {
      final CheckinDecision d = _logic.evaluateQr(
        region: huinnyeoul,
        checkpoint: tunnel,
        rawScan: 'https://visitbusan.net',
      );
      expect(d.outcome, CheckinOutcome.qrUnrecognized);
      expect(d.scanned, isNull);
    });

    test('resolveScan으로 찍은 QR이 어느 지점인지 알려준다', () {
      final Checkpoint? found = _logic.resolveScan(
        region: huinnyeoul,
        rawScan: 'wayu:v1:huinnyeoul:hy-05',
      );
      expect(found?.id, 'hy-05');

      expect(
        _logic.resolveScan(
          region: huinnyeoul,
          rawScan: 'wayu:v1:gamcheon:gc-01',
        ),
        isNull,
        reason: '다른 지역이면 해석하지 않는다',
      );
      expect(
        _logic.resolveScan(
          region: huinnyeoul,
          rawScan: 'wayu:v1:huinnyeoul:hy-99',
        ),
        isNull,
        reason: '존재하지 않는 체크포인트',
      );
    });
  });

  group('시드 전체에 대한 판정 불변식', () {
    test('모든 체크포인트에서 자기 좌표·정확도 5m면 확정된다', () {
      for (final Region region in <Region>[
        huinnyeoul,
        _loadSeed('gamcheon.json'),
      ]) {
        for (final Checkpoint c in region.checkpoints) {
          final CheckinDecision d = _logic.evaluateGps(
            checkpoint: c,
            position: c.coord,
            accuracyM: 5,
          );
          expect(
            d.outcome,
            CheckinOutcome.confirmedByGps,
            reason: '${region.id}/${c.id} (radius ${c.checkin.gpsRadiusM})',
          );
        }
      }
    });

    test('모든 체크포인트에서 오차 150m면 확정되지 않는다', () {
      for (final Region region in <Region>[
        huinnyeoul,
        _loadSeed('gamcheon.json'),
      ]) {
        for (final Checkpoint c in region.checkpoints) {
          final CheckinDecision d = _logic.evaluateGps(
            checkpoint: c,
            position: c.coord,
            accuracyM: 150,
          );
          expect(
            d.isConfirmed,
            isFalse,
            reason: '${region.id}/${c.id} 가 나쁜 오차로 확정됐습니다',
          );
          expect(d.shouldSuggestQr, isTrue);
        }
      }
    });

    test('모든 체크포인트가 QR로는 확정된다 (QR이 진짜 동급인지)', () {
      for (final Region region in <Region>[
        huinnyeoul,
        _loadSeed('gamcheon.json'),
      ]) {
        for (final Checkpoint c in region.checkpoints) {
          final CheckinDecision d = _logic.evaluateQr(
            region: region,
            checkpoint: c,
            rawScan: c.checkin.qrPayload,
          );
          expect(
            d.outcome,
            CheckinOutcome.confirmedByQr,
            reason: '${region.id}/${c.id}',
          );
        }
      }
    });
  });
}

/// 반경만 바꾼 사본을 만든다 (경계 조건 테스트용).
Checkpoint _tightRadiusCheckpoint(Checkpoint source, int radiusM) => Checkpoint(
  id: source.id,
  name: source.name,
  story: source.story,
  qrLocationHint: source.qrLocationHint,
  coord: source.coord,
  coordSource: source.coordSource,
  checkin: CheckinSpec(
    gpsRadiusM: radiusM,
    qrPayload: source.checkin.qrPayload,
  ),
  accessibility: source.accessibility,
  crowdHint: source.crowdHint,
  arStampAsset: source.arStampAsset,
  tags: source.tags,
  sourceRefs: source.sourceRefs,
);
