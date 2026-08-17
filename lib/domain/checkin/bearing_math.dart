import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// 방위각 계산 — 순수 Dart, Flutter·센서 플러그인 의존 없음.
///
/// 규칙 2(ARCore/ARKit 금지)에 따라 라이트 AR은 이 계산 + 카메라 프리뷰로만
/// 만든다. 화면에 그릴 화살표 각도가 전부 여기서 나온다.
class BearingMath {
  const BearingMath._();

  static const Distance _distance = Distance();

  /// 0 이상 360 미만으로 정규화.
  static double normalize(double degrees) {
    final double d = degrees % 360;
    return d < 0 ? d + 360 : d;
  }

  /// -180 초과 180 이하로 정규화 (화살표 회전량).
  static double signed(double degrees) {
    final double d = normalize(degrees);
    return d > 180 ? d - 360 : d;
  }

  /// [from]에서 [to]로 향하는 진북 기준 방위각 (0~360, 북=0, 동=90).
  ///
  /// latlong2의 `bearing`은 -180~180을 주므로 정규화해서 쓴다.
  static double toTarget(LatLng from, LatLng to) =>
      normalize(_distance.bearing(from, to));

  /// 기기가 [deviceHeading]을 보고 있을 때 목표가 화면 기준 몇 도에 있는가.
  ///
  /// 0이면 정면, 양수면 오른쪽, 음수면 왼쪽. 화살표를 이 각도만큼 돌리면 된다.
  static double relative({
    required double deviceHeading,
    required double targetBearing,
  }) => signed(targetBearing - deviceHeading);

  /// 목표가 화면 시야([fovDegrees]) 안에 있는가.
  static bool isInView({
    required double relativeBearing,
    double fovDegrees = 60,
  }) => relativeBearing.abs() <= fovDegrees / 2;

  static double distanceM(LatLng from, LatLng to) =>
      _distance.as(LengthUnit.Meter, from, to);
}

/// 자력계 + 가속도계로 방위를 계산한다 (나침반 플러그인 폴백).
///
/// `flutter_compass`는 Android에서 센서가 없으면 `heading = null`을 준다.
/// 그때 `sensors_plus`의 자력계로 직접 계산하는데, **자력계만으로는 기기를
/// 기울이면 값이 크게 틀어진다.** 그래서 가속도계로 중력 방향을 얻어
/// 기울기를 보정한다(tilt compensation).
///
/// 축 규약은 Android 센서 좌표계: 화면을 위로 두고 +X 오른쪽, +Y 위(단말 상단),
/// +Z 화면 밖.
class TiltCompensatedCompass {
  const TiltCompensatedCompass._();

  /// 기기 상단(+Y)이 향하는 방위각 (0~360). 계산 불가면 null.
  ///
  /// [ax]/[ay]/[az]는 가속도계, [mx]/[my]/[mz]는 자력계 값. 단위는 무관하다
  /// (정규화하므로) 하지만 두 벡터가 같은 좌표계여야 한다.
  static double? headingFrom({
    required double ax,
    required double ay,
    required double az,
    required double mx,
    required double my,
    required double mz,
  }) {
    final double aNorm = math.sqrt(ax * ax + ay * ay + az * az);
    final double mNorm = math.sqrt(mx * mx + my * my + mz * mz);
    // 자유낙하 중이거나 자기장이 없으면(센서 부재/차폐) 방위를 알 수 없다.
    if (aNorm < 1e-6 || mNorm < 1e-6) {
      return null;
    }
    if (aNorm.isNaN || mNorm.isNaN) {
      return null;
    }

    final double nax = ax / aNorm;
    final double nay = ay / aNorm;

    // pitch: 단말이 앞뒤로 기울어진 정도, roll: 좌우로 기울어진 정도.
    final double pitch = math.asin(-nax.clamp(-1.0, 1.0));
    final double cosPitch = math.cos(pitch);
    // 완전히 수직(화면이 하늘/땅을 정면으로 봄)이면 좌우 기울기를 정의할 수 없다.
    if (cosPitch.abs() < 1e-6) {
      return null;
    }
    final double roll = math.asin((nay / cosPitch).clamp(-1.0, 1.0));

    final double sinPitch = math.sin(pitch);
    final double sinRoll = math.sin(roll);
    final double cosRoll = math.cos(roll);

    // 자력계 벡터를 수평면으로 되돌린다.
    final double hx = mx * cosPitch + mz * sinPitch;
    final double hy =
        mx * sinRoll * sinPitch + my * cosRoll - mz * sinRoll * cosPitch;

    if (hx.abs() < 1e-9 && hy.abs() < 1e-9) {
      return null;
    }

    // 단말 +Y가 자북을 향하면 0도.
    return BearingMath.normalize(math.atan2(-hx, hy) * 180 / math.pi);
  }
}
