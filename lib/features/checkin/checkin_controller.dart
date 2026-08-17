import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/data/sensors/heading_source.dart';
import 'package:wayu/data/sensors/location_source.dart';
import 'package:wayu/domain/checkin/checkin_logic.dart';
import 'package:wayu/domain/models/region.dart';

final Provider<CheckinLogic> checkinLogicProvider = Provider<CheckinLogic>(
  (Ref ref) => const CheckinLogic(),
);

final Provider<LocationSource> locationSourceProvider =
    Provider<LocationSource>((Ref ref) => GeolocatorLocationSource());

final Provider<HeadingSource> headingSourceProvider = Provider<HeadingSource>(
  (Ref ref) => SensorHeadingSource(),
);

/// 라이트 AR 화면의 상태.
///
/// 규칙 2에 따라 ARCore/ARKit을 쓰지 않는다 — 카메라 프리뷰 위에 이 상태로
/// 거리·화살표만 그린다.
class CheckinState {
  const CheckinState({
    required this.availability,
    required this.decision,
    required this.headingMode,
    this.heading,
    this.lastFix,
  });

  final LocationAvailability availability;
  final CheckinDecision decision;
  final HeadingMode headingMode;

  /// 기기 방위(0~360). null이면 화살표를 숨긴다.
  final double? heading;

  final LocationFix? lastFix;

  /// 위치 권한이 없어 GPS 경로를 쓸 수 없는 상태인가.
  bool get locationBlocked =>
      availability == LocationAvailability.denied ||
      availability == LocationAvailability.deniedForever ||
      availability == LocationAvailability.serviceDisabled;

  /// 방위를 아예 얻을 수 없어 화살표를 포기해야 하는가.
  bool get headingUnavailable =>
      heading == null && headingMode == HeadingMode.unavailable;

  CheckinState copyWith({
    LocationAvailability? availability,
    CheckinDecision? decision,
    HeadingMode? headingMode,
    double? heading,
    bool clearHeading = false,
    LocationFix? lastFix,
  }) => CheckinState(
    availability: availability ?? this.availability,
    decision: decision ?? this.decision,
    headingMode: headingMode ?? this.headingMode,
    heading: clearHeading ? null : (heading ?? this.heading),
    lastFix: lastFix ?? this.lastFix,
  );
}

/// 체크인 화면 컨트롤러.
///
/// 위치와 방위 스트림을 합쳐 [CheckinDecision]을 계속 갱신한다. 권한이 없거나
/// 센서가 없어도 **상태를 만들어 화면에 사실을 알리고**, QR 경로를 막지 않는다.
class CheckinController extends Notifier<CheckinState> {
  Region? _region;
  Checkpoint? _checkpoint;

  StreamSubscription<LocationFix>? _locationSub;
  StreamSubscription<double?>? _headingSub;

  Region get region => _region!;
  Checkpoint get checkpoint => _checkpoint!;

  @override
  CheckinState build() {
    ref.onDispose(_stop);
    // 최초 상태: 위치 미확인 → noFix. 화면은 이 상태에서도 QR을 권한다.
    return const CheckinState(
      availability: LocationAvailability.unknown,
      headingMode: HeadingMode.unknown,
      decision: CheckinDecision(outcome: CheckinOutcome.noFix),
    );
  }

  /// 화면 진입 시 한 번 호출. 대상을 주입하고 권한을 확인한 뒤 스트림을 붙인다.
  ///
  /// 대상을 family 키가 아니라 여기서 받는 이유: [Region]은 `==`를 구현하지
  /// 않으므로 객체를 family 인자로 쓰면 인스턴스가 바뀔 때마다 프로바이더가
  /// 새로 생겨 캐싱이 무의미해진다. family는 id 레코드로만 키를 잡는다.
  Future<void> start({
    required Region region,
    required Checkpoint checkpoint,
  }) async {
    _region = region;
    _checkpoint = checkpoint;
    _recompute();

    final LocationSource location = ref.read(locationSourceProvider);
    final LocationAvailability availability = await location.ensureAvailable();
    state = state.copyWith(availability: availability);

    // 방위는 위치 권한과 무관하게 시도한다 — 권한이 없어도 나침반은 쓸 수 있고,
    // 화면에 "어느 쪽" 정도는 보여줄 수 있다.
    _startHeading();

    if (availability != LocationAvailability.granted) {
      return;
    }
    _locationSub = location.fixes().listen(
      (LocationFix fix) {
        state = state.copyWith(lastFix: fix);
        _recompute();
      },
      onError: (Object _) {
        // 스트림이 죽어도 마지막 판정을 유지한다 — 화면이 비지 않게.
      },
    );
  }

  void _startHeading() {
    final HeadingSource source = ref.read(headingSourceProvider);
    _headingSub = source.headings().listen(
      (double? heading) {
        state = heading == null
            ? state.copyWith(headingMode: source.mode, clearHeading: true)
            : state.copyWith(heading: heading, headingMode: source.mode);
        _recompute();
      },
      onError: (Object _) {
        state = state.copyWith(
          headingMode: HeadingMode.unavailable,
          clearHeading: true,
        );
      },
    );
  }

  void _recompute() {
    final Checkpoint? target = _checkpoint;
    if (target == null) {
      return; // start() 전에는 판정할 대상이 없다.
    }
    final LocationFix? fix = state.lastFix;
    state = state.copyWith(
      decision: ref.read(checkinLogicProvider).evaluateGps(
        checkpoint: target,
        position: fix?.position,
        accuracyM: fix?.accuracyM,
        deviceHeading: state.heading,
      ),
    );
  }

  /// QR 스캔 결과 처리. **GPS 상태와 무관하게 항상 동작한다**(규칙 5).
  CheckinDecision submitScan(String rawScan) {
    final CheckinDecision decision = ref
        .read(checkinLogicProvider)
        .evaluateQr(
          region: region,
          checkpoint: checkpoint,
          rawScan: rawScan,
        );
    state = state.copyWith(decision: decision);
    return decision;
  }

  /// 스캔한 QR이 이 지역의 다른 지점이면 무엇인지 알려준다.
  Checkpoint? resolveScan(String rawScan) => ref
      .read(checkinLogicProvider)
      .resolveScan(region: region, rawScan: rawScan);

  void _stop() {
    _locationSub?.cancel();
    _locationSub = null;
    _headingSub?.cancel();
    _headingSub = null;
  }
}

/// 체크인 대상 식별자. 레코드라서 값 동등성이 보장된다 —
/// 같은 지점으로 다시 들어오면 같은 프로바이더를 재사용한다.
typedef CheckinTarget = ({String regionId, String checkpointId});

/// 체크포인트별 컨트롤러.
///
/// 타입 표기를 생략한다 — `NotifierProviderFamily`는 flutter_riverpod 3.3.2의
/// 공개 export에 없다(`Override`와 같은 상황).
final checkinControllerProvider =
    NotifierProvider.family<CheckinController, CheckinState, CheckinTarget>(
      (CheckinTarget arg) => CheckinController(),
    );
