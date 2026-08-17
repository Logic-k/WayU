import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/sensors/heading_source.dart';
import 'package:wayu/data/sensors/location_source.dart';

import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/checkin/checkin_controller.dart';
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
}) => ProviderScope(
  overrides: [
    locationSourceProvider.overrideWithValue(location),
    headingSourceProvider.overrideWithValue(
      heading ?? _FixedHeading(null, HeadingMode.unavailable),
    ),
    selectedLocaleProvider.overrideWith(_PresetLocale.new),
  ],
  child: MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: const Locale('ko'),
    home: CheckinScreen(region: region, checkpoint: checkpoint),
  ),
);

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
      expect(find.textContaining('방향을 읽을 수 없어'), findsOneWidget);
      expect(
        find.text('체크인 완료'),
        findsOneWidget,
        reason: '나침반이 없어도 체크인은 되어야 한다',
      );
    });

    testWidgets('방위가 있으면 화살표를 그린다', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          region: region,
          checkpoint: tunnel,
          location: FakeLocationSource(
            availability: LocationAvailability.granted,
            fixesToEmit: <LocationFix>[_fixAt(tunnel.coord, 8)],
          ),
          heading: _FixedHeading(90, HeadingMode.compass),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.navigation), findsOneWidget);
      expect(find.textContaining('방향을 읽을 수 없어'), findsNothing);
    });
  });

  testWidgets('카메라 프리뷰 자리에는 안내 문구가 남는다 (권한 없어도 화면이 비지 않게)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        region: region,
        checkpoint: tunnel,
        location: FakeLocationSource(availability: LocationAvailability.denied),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('카메라를 체크포인트 방향으로'), findsOneWidget);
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
