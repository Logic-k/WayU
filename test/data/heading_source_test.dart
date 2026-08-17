import 'dart:async';

import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:wayu/data/sensors/heading_source.dart';

/// `CompassEvent.fromList(null)`이 곧 "센서 없음"이다 — 패키지 구현상
/// `heading`은 raw 데이터가 null일 때만 null이 된다
/// (`heading = data?[0]`, flutter_compass 0.8.1).
CompassEvent _compass(double? heading) => heading == null
    ? CompassEvent.fromList(null)
    : CompassEvent.fromList(<double>[heading, heading, 1]);

MagnetometerEvent _mag(double x, double y, double z) =>
    MagnetometerEvent(x, y, z, DateTime(2026));

AccelerometerEvent _accel(double x, double y, double z) =>
    AccelerometerEvent(x, y, z, DateTime(2026));

const double _g = 9.81;

void main() {
  group('나침반이 정상일 때', () {
    test('flutter_compass 값을 그대로 흘리고 mode=compass', () async {
      final StreamController<CompassEvent> compass =
          StreamController<CompassEvent>();
      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => compass.stream,
        magnetometerEvents: const Stream<MagnetometerEvent>.empty(),
        accelerometerEvents: const Stream<AccelerometerEvent>.empty(),
      );

      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);

      compass.add(_compass(42));
      compass.add(_compass(180));
      await Future<void>.delayed(Duration.zero);

      expect(seen, <double?>[42, 180]);
      expect(source.mode, HeadingMode.compass);

      await sub.cancel();
      await compass.close();
    });

    test('360도를 넘는 값은 정규화한다', () async {
      final StreamController<CompassEvent> compass =
          StreamController<CompassEvent>();
      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => compass.stream,
        magnetometerEvents: const Stream<MagnetometerEvent>.empty(),
        accelerometerEvents: const Stream<AccelerometerEvent>.empty(),
      );
      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);

      compass.add(_compass(-90));
      compass.add(_compass(450));
      await Future<void>.delayed(Duration.zero);

      expect(seen, <double?>[270, 90]);
      await sub.cancel();
      await compass.close();
    });
  });

  group('⭐ 규칙 9: 나침반 센서 없음 (Android heading == null)', () {
    test('heading이 null로 오면 즉시 자력계 폴백으로 전환한다', () async {
      final StreamController<CompassEvent> compass =
          StreamController<CompassEvent>();
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();

      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => compass.stream,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
      );

      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);

      // Android에서 센서가 없을 때의 실제 동작
      compass.add(_compass(null));
      await Future<void>.delayed(Duration.zero);
      expect(source.mode, HeadingMode.magnetometerFallback);

      // 폴백이 계산해낸다: 평평한 기기, 상단이 자북
      accel.add(_accel(0, 0, _g));
      await Future<void>.delayed(Duration.zero);
      mag.add(_mag(0, 30, 0));
      await Future<void>.delayed(Duration.zero);

      expect(seen.whereType<double>().last, closeTo(0, 1));

      await sub.cancel();
      await compass.close();
      await mag.close();
      await accel.close();
    });

    test('나침반이 아무 값도 주지 않으면 grace period 후 폴백', () async {
      final StreamController<CompassEvent> compass =
          StreamController<CompassEvent>();
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();

      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => compass.stream,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
        compassGracePeriod: const Duration(milliseconds: 30),
      );

      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);

      expect(source.mode, HeadingMode.unknown);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(
        source.mode,
        HeadingMode.magnetometerFallback,
        reason: '침묵하는 나침반을 기다리기만 하면 화살표가 영영 안 뜬다',
      );

      accel.add(_accel(0, 0, _g));
      await Future<void>.delayed(Duration.zero);
      mag.add(_mag(-30, 0, 0)); // 상단이 동쪽
      await Future<void>.delayed(Duration.zero);
      expect(seen.whereType<double>().last, closeTo(90, 1));

      await sub.cancel();
      await compass.close();
      await mag.close();
      await accel.close();
    });

    test('나침반 스트림 자체가 null이면(플랫폼 미지원) 바로 폴백', () async {
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();

      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => null,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
      );

      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      expect(source.mode, HeadingMode.magnetometerFallback);

      accel.add(_accel(0, 0, _g));
      await Future<void>.delayed(Duration.zero);
      mag.add(_mag(0, -30, 0)); // 상단이 남쪽
      await Future<void>.delayed(Duration.zero);
      expect(seen.whereType<double>().last, closeTo(180, 1));

      await sub.cancel();
      await mag.close();
      await accel.close();
    });

    test('나침반 오류도 폴백을 유발한다', () async {
      final StreamController<CompassEvent> compass =
          StreamController<CompassEvent>();
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();

      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => compass.stream,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
      );
      final StreamSubscription<double?> sub = source.headings().listen((_) {});

      compass.addError(StateError('센서 오류'));
      await Future<void>.delayed(Duration.zero);
      expect(source.mode, HeadingMode.magnetometerFallback);

      await sub.cancel();
      await compass.close();
      await mag.close();
      await accel.close();
    });
  });

  group('⭐ 두 경로 모두 실패 — 화살표를 포기하되 앱은 살아 있어야 한다', () {
    test('자력계 값이 0이면 null을 흘리고 mode=unavailable', () async {
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();

      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => null,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
      );
      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      accel.add(_accel(0, 0, _g));
      await Future<void>.delayed(Duration.zero);
      mag.add(_mag(0, 0, 0)); // 자기장 없음 (차폐·센서 부재)
      await Future<void>.delayed(Duration.zero);

      expect(seen.last, isNull);
      expect(source.mode, HeadingMode.unavailable);

      await sub.cancel();
      await mag.close();
      await accel.close();
    });

    test('가속도계 값이 아직 없으면 방위를 단정하지 않는다', () async {
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => null,
        magnetometerEvents: mag.stream,
        accelerometerEvents: const Stream<AccelerometerEvent>.empty(),
      );
      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      mag.add(_mag(0, 30, 0));
      await Future<void>.delayed(Duration.zero);

      expect(
        seen.last,
        isNull,
        reason: '기울기 보정 없이 추측하면 세워 든 기기에서 크게 틀린다',
      );

      await sub.cancel();
      await mag.close();
    });

    test('자력계 오류도 null로 보고한다', () async {
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();
      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => null,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
      );
      final List<double?> seen = <double?>[];
      final StreamSubscription<double?> sub = source.headings().listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      mag.addError(StateError('자력계 없음'));
      await Future<void>.delayed(Duration.zero);

      expect(seen.last, isNull);
      expect(source.mode, HeadingMode.unavailable);

      await sub.cancel();
      await mag.close();
      await accel.close();
    });
  });

  group('구독 정리', () {
    test('취소하면 센서 구독을 모두 해제한다 (배터리)', () async {
      final StreamController<CompassEvent> compass =
          StreamController<CompassEvent>();
      final StreamController<MagnetometerEvent> mag =
          StreamController<MagnetometerEvent>();
      final StreamController<AccelerometerEvent> accel =
          StreamController<AccelerometerEvent>();

      final SensorHeadingSource source = SensorHeadingSource(
        compassEvents: () => compass.stream,
        magnetometerEvents: mag.stream,
        accelerometerEvents: accel.stream,
      );
      final StreamSubscription<double?> sub = source.headings().listen((_) {});
      compass.add(_compass(null)); // 폴백으로 전환 → 자력계·가속도계 구독
      await Future<void>.delayed(Duration.zero);

      expect(mag.hasListener, isTrue);
      expect(accel.hasListener, isTrue);

      await sub.cancel();
      await Future<void>.delayed(Duration.zero);

      expect(mag.hasListener, isFalse);
      expect(accel.hasListener, isFalse);
      expect(compass.hasListener, isFalse);

      await compass.close();
      await mag.close();
      await accel.close();
    });
  });
}
