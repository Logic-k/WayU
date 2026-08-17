import 'dart:async';

import 'package:flutter_compass/flutter_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:wayu/domain/checkin/bearing_math.dart';

/// 방위 공급원. `null` 값은 "지금 방위를 알 수 없다"는 뜻이며 화살표를 숨긴다.
abstract class HeadingSource {
  /// 방위 스트림 (0~360). 알 수 없으면 null을 흘린다.
  Stream<double?> headings();

  /// 어떤 경로로 값을 얻고 있는지 (진단·검증 기록용).
  HeadingMode get mode;
}

enum HeadingMode {
  /// 아직 판단 전
  unknown,

  /// flutter_compass가 값을 주고 있다
  compass,

  /// 자력계+가속도계로 직접 계산 중 (나침반 부재 폴백)
  magnetometerFallback,

  /// 두 경로 모두 값을 못 준다 — 화살표 없이 거리만 안내
  unavailable,
}

/// flutter_compass를 먼저 쓰고, 값이 없으면 자력계 폴백으로 넘어간다.
///
/// **왜 폴백이 필요한가**: `flutter_compass`(0.8.1, 21개월 미갱신)는 Android에서
/// 회전 벡터 센서가 없으면 `heading = null`을 준다. 저가 단말이나 중국 내수
/// 단말에서 실제로 발생한다. 그때 `sensors_plus`의 자력계+가속도계로 직접
/// 계산한다(기울기 보정: [TiltCompensatedCompass]).
///
/// 두 경로 모두 실패하면 **화살표를 포기하고 거리만 안내**한다 — 체크인 자체는
/// GPS나 QR로 계속 가능해야 한다(규칙 5·9).
class SensorHeadingSource implements HeadingSource {
  /// [compassEvents]는 **스트림이 아니라 스트림을 돌려주는 함수**다.
  ///
  /// `Stream? compassEvents` + `?? FlutterCompass.events` 형태로 두면 "나침반이
  /// 아예 없는 플랫폼"을 주입할 수 없다 — null을 넘겨도 `??`가 플랫폼 기본값으로
  /// 되돌려 버린다. 그래서 함수를 받아 `() => null`로 부재를 표현한다.
  SensorHeadingSource({
    Stream<CompassEvent>? Function()? compassEvents,
    Stream<MagnetometerEvent>? magnetometerEvents,
    Stream<AccelerometerEvent>? accelerometerEvents,
    this.compassGracePeriod = const Duration(seconds: 2),
  }) : _resolveCompass = compassEvents ?? (() => FlutterCompass.events),
       _magnetometerEvents =
           magnetometerEvents ??
           SensorsPlatform.instance.magnetometerEventStream(),
       _accelerometerEvents =
           accelerometerEvents ??
           SensorsPlatform.instance.accelerometerEventStream();

  final Stream<CompassEvent>? Function() _resolveCompass;
  final Stream<MagnetometerEvent> _magnetometerEvents;
  final Stream<AccelerometerEvent> _accelerometerEvents;

  /// 이 시간 안에 나침반이 쓸 수 있는 값을 주지 않으면 폴백으로 넘어간다.
  final Duration compassGracePeriod;

  HeadingMode _mode = HeadingMode.unknown;

  @override
  HeadingMode get mode => _mode;

  @override
  Stream<double?> headings() {
    final StreamController<double?> out = StreamController<double?>();

    StreamSubscription<CompassEvent>? compassSub;
    StreamSubscription<MagnetometerEvent>? magSub;
    StreamSubscription<AccelerometerEvent>? accelSub;
    Timer? graceTimer;
    bool fellBack = false;

    // 자력계 폴백은 두 센서 값을 합쳐야 하므로 최신값을 들고 있는다.
    double? ax, ay, az;

    void emit(double? value) {
      if (!out.isClosed) {
        out.add(value);
      }
    }

    void startFallback() {
      if (fellBack) {
        return;
      }
      fellBack = true;
      compassSub?.cancel();
      compassSub = null;
      _mode = HeadingMode.magnetometerFallback;

      accelSub = _accelerometerEvents.listen(
        (AccelerometerEvent e) {
          ax = e.x;
          ay = e.y;
          az = e.z;
        },
        onError: (Object _) {},
      );

      magSub = _magnetometerEvents.listen(
        (MagnetometerEvent e) {
          final double? lax = ax;
          final double? lay = ay;
          final double? laz = az;
          if (lax == null || lay == null || laz == null) {
            // 가속도계 값이 아직 없으면 기울기를 보정할 수 없다 → 방위 미정.
            emit(null);
            return;
          }
          final double? heading = TiltCompensatedCompass.headingFrom(
            ax: lax,
            ay: lay,
            az: laz,
            mx: e.x,
            my: e.y,
            mz: e.z,
          );
          if (heading == null) {
            _mode = HeadingMode.unavailable;
          }
          emit(heading);
        },
        onError: (Object _) {
          _mode = HeadingMode.unavailable;
          emit(null);
        },
        onDone: () {
          _mode = HeadingMode.unavailable;
          emit(null);
        },
      );
    }

    out.onListen = () {
      final Stream<CompassEvent>? compass = _resolveCompass();
      if (compass == null) {
        // 플랫폼이 나침반을 아예 제공하지 않는다 (FlutterCompass.events가 null).
        startFallback();
        return;
      }

      graceTimer = Timer(compassGracePeriod, startFallback);

      compassSub = compass.listen(
        (CompassEvent event) {
          final double? heading = event.heading;
          if (heading == null) {
            // Android에서 센서가 없으면 null이 온다 → 즉시 폴백.
            graceTimer?.cancel();
            startFallback();
            return;
          }
          graceTimer?.cancel();
          _mode = HeadingMode.compass;
          emit(BearingMath.normalize(heading));
        },
        onError: (Object _) {
          graceTimer?.cancel();
          startFallback();
        },
        onDone: () {
          graceTimer?.cancel();
          startFallback();
        },
      );
    };

    out.onCancel = () async {
      graceTimer?.cancel();
      await compassSub?.cancel();
      await magSub?.cancel();
      await accelSub?.cancel();
    };

    return out.stream;
  }
}
