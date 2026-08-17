import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// 위치 권한·서비스 상태. 화면이 이 값에 따라 다른 안내를 낸다.
enum LocationAvailability {
  /// 아직 확인 전
  unknown,

  /// 권한 있고 서비스 켜짐 — 위치를 받을 수 있다
  granted,

  /// 권한 거부 (다시 물어볼 수 있다)
  denied,

  /// 권한 영구 거부 — 앱 설정에서 켜야 한다
  deniedForever,

  /// 기기의 위치 서비스가 꺼져 있다
  serviceDisabled,
}

/// 위치 한 번 읽은 결과.
class LocationFix {
  const LocationFix({
    required this.position,
    required this.accuracyM,
    required this.at,
  });

  final LatLng position;

  /// 수평 정확도(m). 기기가 주지 않으면 null.
  final double? accuracyM;

  final DateTime at;

  @override
  String toString() =>
      'LocationFix(${position.latitude}, ${position.longitude}, ±$accuracyM m)';
}

/// 위치 공급원. 테스트에서 갈아끼울 수 있도록 인터페이스로 둔다.
abstract class LocationSource {
  /// 권한·서비스 상태를 확인하고, 필요하면 권한을 요청한다.
  Future<LocationAvailability> ensureAvailable();

  /// 위치 스트림. [ensureAvailable]이 granted가 아니면 빈 스트림을 준다.
  Stream<LocationFix> fixes();
}

/// geolocator 구현.
///
/// **규칙 9 시나리오(위치권한 거부)**: 여기서 상태를 분류하고, 화면은 거부
/// 상태에서도 **QR 체크인 경로를 그대로 제공**해야 한다(규칙 5). 위치 없이도
/// 앱이 쓸모 있게 남는 것이 요구사항이다.
class GeolocatorLocationSource implements LocationSource {
  GeolocatorLocationSource({
    this.accuracy = LocationAccuracy.high,
    this.distanceFilterM = 3,
  });

  final LocationAccuracy accuracy;
  final int distanceFilterM;

  @override
  Future<LocationAvailability> ensureAvailable() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAvailability.serviceDisabled;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAvailability.granted,
        LocationPermission.deniedForever =>
          LocationAvailability.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAvailability.denied,
      };
    } catch (_) {
      // 플러그인이 없는 환경(테스트·데스크톱)에서도 앱이 죽지 않아야 한다.
      return LocationAvailability.denied;
    }
  }

  @override
  Stream<LocationFix> fixes() => Geolocator.getPositionStream(
    locationSettings: LocationSettings(
      accuracy: accuracy,
      distanceFilter: distanceFilterM,
    ),
  ).map(_toFix);

  static LocationFix _toFix(Position p) => LocationFix(
    position: LatLng(p.latitude, p.longitude),
    accuracyM: p.accuracy > 0 ? p.accuracy : null,
    at: p.timestamp,
  );
}

/// 테스트·데모용 고정 위치 공급원.
class FakeLocationSource implements LocationSource {
  FakeLocationSource({
    required this.availability,
    List<LocationFix> fixesToEmit = const <LocationFix>[],
  }) : _fixes = fixesToEmit;

  final LocationAvailability availability;
  final List<LocationFix> _fixes;

  int ensureCallCount = 0;

  @override
  Future<LocationAvailability> ensureAvailable() async {
    ensureCallCount++;
    return availability;
  }

  @override
  Stream<LocationFix> fixes() {
    if (availability != LocationAvailability.granted) {
      return const Stream<LocationFix>.empty();
    }
    return Stream<LocationFix>.fromIterable(_fixes);
  }
}
