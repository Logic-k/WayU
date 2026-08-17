import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/passport/passport_providers.dart';
import 'package:wayu/data/passport/passport_store.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/domain/passport/stamp_record.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/sensors/heading_source.dart';
import 'package:wayu/data/sensors/location_source.dart';

import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/checkin/checkin_controller.dart';
import 'package:wayu/features/checkin/camera_preview_view.dart';
import 'package:wayu/features/checkin/checkin_screen.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

Region _loadSeed(String fileName) => Region.fromJson(
  json.decode(File('assets/regions/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

/// 고정 방위를 주는 공급원.
class _FixedHeading implements HeadingSource {
  _FixedHeading(this._value, this._mode);

  final double? _value;
  final HeadingMode _mode;

  @override
  HeadingMode get mode => _mode;

  @override
  Stream<double?> headings() => Stream<double?>.value(_value);
}

class _PresetLocale extends SelectedLocaleNotifier {
  @override
  AppLocale? build() => AppLocale.ko;
}

Widget _app({
  required Region region,
  required Checkpoint checkpoint,
  required LocationSource location,
  HeadingSource? heading,
  Future<List<CameraDescription>> Function()? cameras,
  PassportStore? passport,
}) => ProviderScope(
  overrides: [
    locationSourceProvider.overrideWithValue(location),
    headingSourceProvider.overrideWithValue(
      heading ?? _FixedHeading(null, HeadingMode.unavailable),
    ),
    selectedLocaleProvider.overrideWith(_PresetLocale.new),
    if (passport != null) passportStoreProvider.overrideWithValue(passport),
  ],
  child: MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: const Locale('ko'),
    home: CheckinScreen(
      region: region,
      checkpoint: checkpoint,
      // 기본은 "카메라 없음" — 테스트 환경에는 카메라 플러그인이 없다.
      // 실제 `availableCameras()`를 부르면 플랫폼 채널에 의존해 불안정해진다.
      camerasResolver: cameras ?? () async => <CameraDescription>[],
    ),
  ),
);

/// 체크포인트에서 정확히 [metres]만큼 북쪽으로 떨어진 좌표.
///
/// 위도를 `metres / 111320`으로 더하는 근사를 쓰면 화면에 뜨는 거리가 300m가
/// 아니라 299m로 나온다(측지 거리와 다르다) — 그래서 실제 판정과 같은
/// `Distance`로 계산한다.
LatLng _northOf(LatLng p, double metres) =>
    const Distance().offset(p, metres, 0);


/// 저장이 항상 터지는 저장소 — 규칙 7(사실을 말한다) 검증용.
class _FailingPassportStore implements PassportStore {
  @override
  Future<Passport> load() async => Passport.empty;

  @override
  Future<bool> add(StampRecord stamp) async =>
      throw StateError('디스크 쓰기 실패');

  @override
  Future<void> clear() async {}
}

LocationFix _fixAt(LatLng p, double accuracy) =>
    LocationFix(position: p, accuracyM: accuracy, at: DateTime(2026, 8, 17));

void main() {
  late Region region;
  late Checkpoint tunnel; // hy-08, radius 25

  setUpAll(() {
    region = _loadSeed('huinnyeoul.json');
    tunnel = region.checkpointById('hy-08')!;
  });

  testWidgets('반경 안이고 정확도가 좋으면 체크인 완료를 보여준다', (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(
        region: region,
        checkpoint: tunnel,
        location: FakeLocationSource(
          availability: LocationAvailability.granted,
          fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 6)],
        ),
        heading: _FixedHeading(0, HeadingMode.compass),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('체크인 완료'), findsOneWidget);
    expect(find.textContaining('위치 정확도 ±6m'), findsOneWidget);
  });

  testWidgets('⭐ GPS 오차 100m+ → 확정하지 않고 QR을 권한다', (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(
        region: region,
        checkpoint: tunnel,
        location: FakeLocationSource(
          availability: LocationAvailability.granted,
          fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 120)],
        ),
        heading: _FixedHeading(0, HeadingMode.compass),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('GPS 오차가 ±120m'), findsOneWidget);
    expect(find.textContaining('QR로 체크인'), findsOneWidget);
    expect(find.text('체크인 완료'), findsNothing);
    // QR 버튼은 여전히 그대로 있다
    expect(
      find.byKey(const ValueKey<String>('open-qr-scanner')),
      findsOneWidget,
    );
  });

  testWidgets('멀면 반경 안까지 오라고 안내한다', (WidgetTester tester) async {
    const Distance distance = Distance();
    await tester.pumpWidget(
      _app(
        region: region,
        checkpoint: tunnel,
        location: FakeLocationSource(
          availability: LocationAvailability.granted,
          fixesToEmit: <LocationFix>[
            _fixAt(distance.offset(tunnel.coord, 200, 0), 8),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('25m 안까지'), findsOneWidget);
    expect(find.textContaining('200m'), findsOneWidget);
  });

  group('⭐ 규칙 9: 위치권한 거부', () {
    testWidgets('거부 상태에서도 QR 경로가 그대로 제공된다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.denied,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('location-blocked')),
        findsOneWidget,
      );
      expect(find.textContaining('위치 권한이 없어도 QR로'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('open-qr-scanner')),
        findsOneWidget,
        reason: '권한 거부가 QR 경로를 막아서는 안 된다 (규칙 5)',
      );
      // QR 위치 안내(4로케일 필수 필드)도 보인다
      expect(find.textContaining('터널 입구 왼쪽 벽'), findsOneWidget);
    });

    testWidgets('영구 거부는 설정 안내로 문구가 달라진다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.deniedForever,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('설정에서 허용'), findsOneWidget);
    });

    testWidgets('기기 위치 서비스 꺼짐도 구분해 안내한다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.serviceDisabled,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('위치 서비스가 꺼져'), findsOneWidget);
    });
  });

  group('⭐ 규칙 9: 나침반 센서 없음', () {
    testWidgets('방위를 못 얻으면 화살표를 숨기고 사실을 알린다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 8)],
          ),
          heading: _FixedHeading(null, HeadingMode.unavailable),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.navigation), findsNothing, reason: '화살표를 숨겨야 한다');
      expect(
        find.text('체크인 완료'),
        findsOneWidget,
        reason: '나침반이 없어도 체크인은 되어야 한다',
      );

      // 나침반 안내는 화면 맨 아래에 있다. 800×600 테스트 화면에서는 접혀
      // 있어서 ListView가 아직 만들지 않았으므로 스크롤해서 확인한다.
      // (실기 세로 화면에서는 한 화면에 들어온다)
      await tester.scrollUntilVisible(
        find.textContaining('방향을 읽을 수 없어'),
        200,
      );
      expect(find.textContaining('방향을 읽을 수 없어'), findsOneWidget);
    });

    testWidgets('방위가 있고 아직 멀면 화살표를 그린다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            // 200m 떨어진 지점 — 방위가 의미 있는 거리
            fixesToEmit: <LocationFix>[_fixAt(_northOf(tunnel.coord, 200), 8)],
          ),
          heading: _FixedHeading(90, HeadingMode.compass),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.navigation), findsOneWidget);
      expect(find.textContaining('방향을 읽을 수 없어'), findsNothing);
    });
  });

  group('⭐ R-09: 목표에 도착하면 방위 화살표를 지운다', () {
    testWidgets('0m에서는 화살표 대신 도착 표시를 낸다', (WidgetTester tester) async {
      // 0m에서 북쪽을 가리키는 화살표는 사용자를 헷갈리게 한다(실기 확인).
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 5)],
          ),
          heading: _FixedHeading(0, HeadingMode.compass),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.navigation), findsNothing, reason: '화살표를 지운다');
      expect(find.text('도착했습니다'), findsOneWidget, reason: '자리를 비워두지 않는다');
      expect(find.text('체크인 완료'), findsOneWidget);
    });

    testWidgets('GPS 오차보다 가까우면 화살표를 믿지 않는다', (WidgetTester tester) async {
      // 20m 떨어졌지만 오차가 ±40m면 방향을 말할 근거가 없다.
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(_northOf(tunnel.coord, 20), 40)],
          ),
          heading: _FixedHeading(0, HeadingMode.compass),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.navigation), findsNothing);
    });
  });

  group('⭐ M6: 체크인이 여권에 실제로 남는다', () {
    testWidgets('GPS 확정 → 스탬프가 저장된다', (WidgetTester tester) async {
      // 이 테스트가 "체크인 완료"를 사실로 만든다. M5까지는 판정만 하고
      // 아무것도 저장하지 않았다.
      final InMemoryPassportStore store = InMemoryPassportStore();
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 6)],
          ),
          heading: _FixedHeading(0, HeadingMode.compass),
          passport: store,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('체크인 완료'), findsOneWidget);
      expect(find.text('스탬프를 획득했습니다'), findsOneWidget);

      final Passport saved = await store.load();
      expect(saved.has(region.id, tunnel.id), isTrue, reason: '저장소에 남아야 한다');
      expect(saved.stampFor(region.id, tunnel.id)!.method, StampMethod.gps);
    });

    testWidgets('이미 가진 스탬프면 그렇게 말한다 (재방문)', (WidgetTester tester) async {
      final InMemoryPassportStore store = InMemoryPassportStore(<StampRecord>[
        StampRecord(
          regionId: region.id,
          checkpointId: tunnel.id,
          at: DateTime.utc(2026, 8, 1),
          method: StampMethod.qr,
        ),
      ]);
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 6)],
          ),
          passport: store,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('이미 획득한 스탬프입니다'), findsOneWidget);
      expect(find.text('스탬프를 획득했습니다'), findsNothing);

      final Passport saved = await store.load();
      expect(
        saved.stampFor(region.id, tunnel.id)!.method,
        StampMethod.qr,
        reason: '첫 방문 기록을 덮지 않는다',
      );
    });

    testWidgets('⭐ 이미 가진 스탬프는 반경 밖에서도 "획득했습니다"로 보이지 않는다', (
      WidgetTester tester,
    ) async {
      // 실기 버그: 체크인 화면을 다시 열면 프로바이더에 캐시된 예전
      // "스탬프를 획득했습니다"가 그대로 남아, "40m 안까지 다가가 주세요"와
      // 동시에 떴다. 화면 진입 시 여권을 읽어 alreadyHad로 맞춘다.
      final InMemoryPassportStore store = InMemoryPassportStore(<StampRecord>[
        StampRecord(
          regionId: region.id,
          checkpointId: tunnel.id,
          at: DateTime.utc(2026, 8, 1),
          method: StampMethod.gps,
        ),
      ]);
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            // 반경 밖 — 지금 획득할 수 없는 위치다
            fixesToEmit: <LocationFix>[_fixAt(_northOf(tunnel.coord, 300), 8)],
          ),
          passport: store,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('25m 안까지'), findsOneWidget);
      expect(
        find.text('스탬프를 획득했습니다'),
        findsNothing,
        reason: '지금 획득한 것이 아니다 — 모순된 문구가 되면 안 된다',
      );
      expect(find.text('이미 획득한 스탬프입니다'), findsOneWidget);
    });

    testWidgets('⭐ 저장이 실패하면 사실을 말한다 (규칙 7)', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 6)],
          ),
          passport: _FailingPassportStore(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('스탬프를 저장하지 못했습니다'), findsOneWidget);
      expect(
        find.text('체크인 완료'),
        findsOneWidget,
        reason: '판정 자체는 유효하다 — 화면이 죽지 않는다',
      );
    });

    testWidgets('반경 밖에서는 스탬프를 주지 않는다', (WidgetTester tester) async {
      final InMemoryPassportStore store = InMemoryPassportStore();
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(_northOf(tunnel.coord, 300), 8)],
          ),
          passport: store,
        ),
      );
      await tester.pumpAndSettle();

      expect((await store.load()).isEmpty, isTrue);
      expect(find.text('스탬프를 획득했습니다'), findsNothing);
    });

    testWidgets('⭐ GPS 오차가 크면 스탬프를 주지 않는다 (규칙 5)', (
      WidgetTester tester,
    ) async {
      // 반경 안이지만 정확도가 나쁘면 확정하지 않는다 — 스탬프도 없다.
      final InMemoryPassportStore store = InMemoryPassportStore();
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 120)],
          ),
          passport: store,
        ),
      );
      await tester.pumpAndSettle();

      expect((await store.load()).isEmpty, isTrue);
    });
  });

  group('⭐ R-05: 라이트 AR 카메라', () {
    testWidgets('카메라가 없으면 사실을 말하고 거리·QR은 그대로 동작한다', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(_northOf(tunnel.coord, 300), 8)],
          ),
          heading: _FixedHeading(0, HeadingMode.compass),
          cameras: () async => <CameraDescription>[],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('camera-unavailable')),
        findsOneWidget,
      );
      expect(find.textContaining('카메라를 쓸 수 없어'), findsOneWidget);
      // 프리뷰가 없어도 나머지는 살아 있다
      expect(find.byIcon(Icons.navigation), findsOneWidget, reason: '방위 유지');
      expect(find.textContaining('300m'), findsOneWidget, reason: '거리 유지');
      expect(
        find.byKey(const ValueKey<String>('open-qr-scanner')),
        findsOneWidget,
        reason: '규칙 5 — QR 경로는 항상 동급',
      );
    });

    testWidgets('⭐ QR 스캐너를 열면 AR 프리뷰가 카메라를 놓는다', (
      WidgetTester tester,
    ) async {
      // 카메라를 두 번 열면 실기에서 UI가 통째로 멈췄다(실측). 스캐너가
      // 뜨는 동안 AR 프리뷰는 카메라를 잡고 있어서는 안 된다.
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(_northOf(tunnel.coord, 300), 8)],
          ),
          heading: _FixedHeading(0, HeadingMode.compass),
        ),
      );
      await tester.pumpAndSettle();

      bool previewEnabled() => tester
          .widget<LiveCameraPreview>(find.byType(LiveCameraPreview))
          .enabled;

      expect(previewEnabled(), isTrue, reason: '평소에는 AR 프리뷰가 카메라를 쓴다');

      await tester.tap(find.byKey(const ValueKey<String>('open-qr-scanner')));
      // 스캐너를 띄우기 전에 프리뷰를 먼저 내린다 — 그 사이 프레임에서 확인.
      await tester.pump();

      expect(
        previewEnabled(),
        isFalse,
        reason: '스캐너가 열릴 때 AR 프리뷰는 카메라를 놓아야 한다 (동시 점유 = 실기 멈춤)',
      );

      // 양보 대기 타이머(250ms)를 흘려보내고 시트를 닫아 트리를 정리한다.
      // 남겨두면 "A Timer is still pending"으로 테스트가 깨진다.
      //
      // 여기서 `pumpAndSettle`을 쓰면 안 된다 — 스캐너의 준비 중 스피너가
      // 계속 프레임을 요청해 영구 대기한다(CLAUDE.md의 지도 위젯 함정과 같다).
      await tester.pump(const Duration(milliseconds: 400));
      // 시트 진입 애니메이션을 끝까지 돌린다. 한 번만 pump하면 시트가 아직
      // 화면 아래에 있어 닫기 버튼이 히트 테스트에 걸리지 않는다(실측).
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.byKey(const ValueKey<String>('close-qr-scanner')));
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        previewEnabled(),
        isTrue,
        reason: '스캐너를 닫으면 카메라를 다시 잡는다',
      );
    });

    testWidgets('카메라 조회가 던져도 화면이 죽지 않는다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 6)],
          ),
          // 일부러 **Error**를 던진다 — `on Exception catch`로는 안 잡힌다.
          // 이 프로젝트에서 이미 한 번 당한 함정이라 회귀로 고정한다.
          cameras: () async => throw StateError('카메라 플러그인 없음'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('camera-unavailable')),
        findsOneWidget,
      );
      expect(find.text('체크인 완료'), findsOneWidget, reason: '체크인은 계속된다');
    });
  });

  group('QR 판정이 화면에 반영된다', () {
    testWidgets('맞는 QR → 완료', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.denied,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(CheckinScreen)),
      );
      final CheckinController controller = container.read(
        checkinControllerProvider((
          regionId: region.id,
          checkpointId: tunnel.id,
        )).notifier,
      );
      controller.submitScan(tunnel.checkin.qrPayload);
      await tester.pumpAndSettle();

      expect(find.text('QR로 체크인 완료'), findsOneWidget);
    });

    testWidgets('다른 지점 QR → mismatch 안내', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.denied,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(CheckinScreen)),
      );
      final CheckinController controller = container.read(
        checkinControllerProvider((
          regionId: region.id,
          checkpointId: tunnel.id,
        )).notifier,
      );
      controller.submitScan('wayu:v1:huinnyeoul:hy-05');
      await tester.pumpAndSettle();

      expect(find.textContaining('다른 체크포인트의 QR'), findsOneWidget);
    });

    testWidgets('우리 QR이 아니면 그렇게 말한다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.denied,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(CheckinScreen)),
      );
      container
          .read(
            checkinControllerProvider((
              regionId: region.id,
              checkpointId: tunnel.id,
            )).notifier,
          )
          .submitScan('https://visitbusan.net');
      await tester.pumpAndSettle();

      expect(find.textContaining('WayU 체크인 QR이 아닙니다'), findsOneWidget);
    });
  });

  testWidgets('위치 권한을 한 번만 확인한다 (권한 팝업 반복 방지)', (WidgetTester tester) async {
    final FakeLocationSource location = FakeLocationSource(
      availability: LocationAvailability.granted,
      fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 8)],
    );
    await tester.pumpWidget(
      _app(region: region, checkpoint: tunnel, location: location),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(location.ensureCallCount, 1);
  });
}
