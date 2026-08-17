import 'dart:math' as math;

import 'package:latlong2/latlong.dart';
import 'package:wayu/domain/checkin/bearing_math.dart';
import 'package:wayu/domain/checkin/qr_payload.dart';
import 'package:wayu/domain/models/region.dart';

/// 체크인 판정 결과.
enum CheckinOutcome {
  /// GPS로 확인됨
  confirmedByGps,

  /// QR로 확인됨
  confirmedByQr,

  /// 반경 밖 — 더 가까이 가야 한다
  tooFar,

  /// 반경 안일 수도 있지만 **GPS 정확도가 나빠 단정할 수 없다** → QR 필요.
  /// 골목에서 실제로 가장 자주 나오는 결과다.
  gpsUnreliable,

  /// 위치를 아직 얻지 못함 (권한 거부·실내·기동 직후)
  noFix,

  /// QR 형식이 아님 (다른 앱 QR을 찍은 경우)
  qrUnrecognized,

  /// 우리 QR이지만 다른 체크포인트의 것
  qrMismatch,
}

class CheckinDecision {
  const CheckinDecision({
    required this.outcome,
    this.distanceM,
    this.accuracyM,
    this.requiredRadiusM,
    this.relativeBearing,
    this.scanned,
  });

  final CheckinOutcome outcome;

  /// 목표까지 거리(m). 위치가 없으면 null.
  final double? distanceM;

  /// 위치 정확도(m). 기기가 주지 않으면 null.
  final double? accuracyM;

  final int? requiredRadiusM;

  /// 화면 기준 목표 방향(도). 방위를 모르면 null — 화살표를 숨긴다.
  final double? relativeBearing;

  /// QR 판정에서 실제로 읽힌 페이로드 (mismatch 안내에 쓴다).
  final QrPayload? scanned;

  bool get isConfirmed =>
      outcome == CheckinOutcome.confirmedByGps ||
      outcome == CheckinOutcome.confirmedByQr;

  /// QR로 넘어가라고 안내해야 하는 상황인가.
  bool get shouldSuggestQr =>
      outcome == CheckinOutcome.gpsUnreliable ||
      outcome == CheckinOutcome.noFix;

  @override
  String toString() =>
      'CheckinDecision(${outcome.name}, '
      'dist=${distanceM?.toStringAsFixed(1)}, acc=$accuracyM)';
}

/// 체크인 판정.
///
/// **규칙 5**: GPS 단독 판정 금지 — QR 경로를 항상 동급으로 제공한다. 그 규칙의
/// 실질은 여기 있는 **정확도 가드**다. GPS가 "반경 안"이라고 말해도 그 오차가
/// 반경보다 크면 그 말은 정보가 없는 것과 같으므로 확정하지 않고 QR로 보낸다.
/// (흰여울·감천 골목의 실제 오차는 수십~수백 m)
class CheckinLogic {
  const CheckinLogic();

  /// 정확도를 신뢰할 수 있는 상한 배수. 반경의 2배까지는 참고한다.
  static const double accuracyToleranceFactor = 2.0;

  /// 반경이 커도 이 값을 넘는 오차는 절대 신뢰하지 않는다(m).
  static const double maxTrustedAccuracyM = 75;

  /// 기기가 정확도를 주지 않을 때 가정하는 값(m).
  /// 낙관하지 않는다 — 모르면 나쁘다고 본다.
  static const double assumedAccuracyWhenUnknownM = 50;

  /// 해당 체크포인트에서 GPS를 신뢰할 수 있는 오차 상한.
  static double trustLimitFor(Checkpoint checkpoint) => math.min(
    maxTrustedAccuracyM,
    checkpoint.checkin.gpsRadiusM * accuracyToleranceFactor,
  );

  /// GPS 기반 판정.
  ///
  /// [deviceHeading]을 주면 화살표 각도까지 계산한다. null이면 화살표 없이
  /// 거리만 안내한다(나침반 센서 부재 시나리오).
  CheckinDecision evaluateGps({
    required Checkpoint checkpoint,
    required LatLng? position,
    double? accuracyM,
    double? deviceHeading,
  }) {
    final int radius = checkpoint.checkin.gpsRadiusM;

    if (position == null) {
      return CheckinDecision(
        outcome: CheckinOutcome.noFix,
        requiredRadiusM: radius,
      );
    }

    final double distance = BearingMath.distanceM(position, checkpoint.coord);
    final double? relative = deviceHeading == null
        ? null
        : BearingMath.relative(
            deviceHeading: deviceHeading,
            targetBearing: BearingMath.toTarget(position, checkpoint.coord),
          );
    final double effectiveAccuracy = _effectiveAccuracy(accuracyM);

    CheckinDecision decide(CheckinOutcome outcome) => CheckinDecision(
      outcome: outcome,
      distanceM: distance,
      accuracyM: accuracyM,
      requiredRadiusM: radius,
      relativeBearing: relative,
    );

    // 1) 오차를 최대로 봐줘도 반경 밖이면 확실히 멀다. 이때는 "정확도 나쁨"보다
    //    "더 가까이"가 사용자에게 쓸모 있는 정보다.
    if (distance - effectiveAccuracy > radius) {
      return decide(CheckinOutcome.tooFar);
    }

    // 2) 오차가 반경 대비 너무 크면 안에 있는지 밖에 있는지 말할 수 없다 → QR.
    if (effectiveAccuracy > trustLimitFor(checkpoint)) {
      return decide(CheckinOutcome.gpsUnreliable);
    }

    if (distance <= radius) {
      return decide(CheckinOutcome.confirmedByGps);
    }
    return decide(CheckinOutcome.tooFar);
  }

  /// QR 기반 판정. GPS 상태와 무관하게 **항상** 사용할 수 있어야 한다(규칙 5).
  CheckinDecision evaluateQr({
    required Region region,
    required Checkpoint checkpoint,
    required String rawScan,
  }) {
    final QrPayload? parsed = QrPayload.tryParse(rawScan);
    if (parsed == null) {
      return CheckinDecision(
        outcome: CheckinOutcome.qrUnrecognized,
        requiredRadiusM: checkpoint.checkin.gpsRadiusM,
      );
    }
    final bool matches =
        parsed.regionId == region.id && parsed.checkpointId == checkpoint.id;
    return CheckinDecision(
      outcome: matches
          ? CheckinOutcome.confirmedByQr
          : CheckinOutcome.qrMismatch,
      requiredRadiusM: checkpoint.checkin.gpsRadiusM,
      scanned: parsed,
    );
  }

  /// 스캔한 QR이 이 지역의 어느 체크포인트인지 찾는다.
  ///
  /// 사용자가 목록에서 고른 지점과 다른 QR을 찍었을 때 "이건 ○○의 QR입니다"라고
  /// 안내하기 위한 것. 규칙 5의 "QR을 동급으로"를 실제로 쓸 만하게 만든다.
  Checkpoint? resolveScan({required Region region, required String rawScan}) {
    final QrPayload? parsed = QrPayload.tryParse(rawScan);
    if (parsed == null || parsed.regionId != region.id) {
      return null;
    }
    return region.checkpointById(parsed.checkpointId);
  }

  double _effectiveAccuracy(double? accuracyM) {
    if (accuracyM == null || accuracyM.isNaN || accuracyM <= 0) {
      return assumedAccuracyWhenUnknownM;
    }
    return accuracyM;
  }
}
