import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/domain/citytour/city_tour.dart';
import 'package:wayu/domain/planner/persona.dart';
import 'package:wayu/domain/planner/planner_request.dart';

/// 부산관광공사 공공데이터 2종(시티투어·페르소나)의 에셋과 도메인 검증.
///
/// **번들된 실제 에셋으로 돈다.** 목업으로 통과시키면 데이터가 바뀌었을 때
/// 아무도 모른다.
Map<String, dynamic> _load(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  group('시티투어 (부산관광공사 15139527 + 15139526)', () {
    late CityTour tour;

    setUpAll(() {
      tour = CityTour.fromJson(_load('assets/citytour/city_tour.json'));
    });

    test('제공기관이 부산관광공사다 — 공모 자격 요건의 근거', () {
      expect(tour.provider, '부산관광공사');
      expect(tour.source, contains('15139527'));
      expect(tour.source, contains('15139526'));
    });

    test('두 대상 지역이 실제 정류장으로 들어 있다', () {
      for (final String id in <String>['huinnyeoul', 'gamcheon']) {
        final CityTourRegionInfo? info = tour.forRegion(id);
        expect(info, isNotNull, reason: '$id 정류장 정보가 있어야 한다');
        expect(info!.isServed, isTrue);
        expect(info.dailyStops, greaterThan(0));
      }
    });

    test('흰여울은 그린라인, 감천은 오렌지라인이 선다', () {
      expect(
        tour.forRegion('huinnyeoul')!.arrivals.map((CityTourArrival a) => a.route),
        contains('그린라인'),
      );
      expect(
        tour.forRegion('gamcheon')!.arrivals.map((CityTourArrival a) => a.route),
        contains('오렌지라인'),
      );
    });

    test('감천은 서부산테마 노선에서 자유시간 60분을 받는다', () {
      final CityTourFreeTime? ft = tour.forRegion('gamcheon')!.freeTime;
      expect(ft, isNotNull);
      expect(ft!.minutes, 60);
      expect(ft.arrive, '10:30');
      expect(ft.depart, '11:30');
    });

    test('정차 시각은 HH:MM이고 오름차순이다', () {
      for (final CityTourRegionInfo info in tour.byRegion.values) {
        for (final CityTourArrival a in info.arrivals) {
          expect(a.times, isNotEmpty);
          for (final String t in a.times) {
            expect(RegExp(r'^\d{2}:\d{2}$').hasMatch(t), isTrue, reason: t);
          }
          final List<String> sorted = List<String>.from(a.times)..sort();
          expect(a.times, sorted, reason: '${a.route} 시각이 정렬돼 있어야 한다');
        }
      }
    });

    test('월·화는 운행하지 않는다 — 헛걸음을 막는 판단 근거', () {
      expect(tour.closedDays, <String>['월', '화']);
      expect(tour.runsOn(DateTime.monday), isFalse);
      expect(tour.runsOn(DateTime.tuesday), isFalse);
      expect(tour.runsOn(DateTime.wednesday), isTrue);
      expect(tour.runsOn(DateTime.sunday), isTrue);
    });

    test('휴무일을 로케일 언어로 옮긴다 — 중화권 FIT가 읽을 수 있어야 한다', () {
      expect(tour.closedDaysIn(AppLocale.ko), '월, 화');
      expect(tour.closedDaysIn(AppLocale.zhHans), '周一, 周二');
      expect(tour.closedDaysIn(AppLocale.zhHant), '週一, 週二');
      expect(tour.closedDaysIn(AppLocale.en), 'Mon, Tue');
    });

    test('nextAfter가 다음 차를 찾는다', () {
      final CityTourArrival green = tour
          .forRegion('huinnyeoul')!
          .arrivals
          .firstWhere((CityTourArrival a) => a.route == '그린라인');
      expect(green.nextAfter(0), '09:48');
      expect(green.nextAfter(10 * 60), '10:38');
      expect(green.nextAfter(23 * 60), isNull); // 막차 이후
      expect(green.last, '16:38');
    });

    test('데이터가 없어도 죽지 않는다 (규칙 6)', () {
      expect(CityTour.empty.forRegion('gamcheon'), isNull);
      expect(CityTour.empty.runsOn(DateTime.monday), isTrue);
      expect(CityTour.empty.closedDaysIn(AppLocale.zhHans), '');
    });
  });

  group('페르소나 (부산관광공사 15152102)', () {
    late Personas personas;

    setUpAll(() {
      personas = Personas.fromJson(_load('assets/planner/personas.json'));
    });

    test('제공기관이 부산관광공사이고 9개 유형이다', () {
      expect(personas.provider, '부산관광공사');
      expect(personas.source, contains('15152102'));
      expect(personas.items.length, 9);
    });

    test('유형 합은 모집단보다 작다 — 전원이 분류되지는 않았다', () {
      final int sum = personas.items.fold(0, (int a, Persona p) => a + p.count);
      expect(sum, personas.classifiedTotal);
      expect(sum, lessThan(personas.baseTotal));
      // 미분류 6.4%를 "전원"이라고 적지 않기 위해 수치로 고정해 둔다.
      expect(personas.baseTotal - sum, 31253);
    });

    test('MZ뚜벅이족이 대중교통 이용률 1위다 — 우리 1차 타깃', () {
      final Persona? top = personas.primaryTarget;
      expect(top, isNotNull);
      expect(top!.name, 'MZ뚜벅이족');
      expect(top.transitShare, 26.7);
      for (final Persona p in personas.items) {
        expect(p.transitShare, lessThanOrEqualTo(top.transitShare));
      }
    });

    test('도보 친화 판정이 전체 평균(14.1%)을 기준으로 일관된다', () {
      for (final Persona p in personas.items) {
        expect(
          p.walkFriendly,
          p.transitShare > personas.transitShareAll,
          reason: '${p.name} ${p.transitShare}% vs 평균 ${personas.transitShareAll}%',
        );
      }
    });

    test('트레킹족은 자동차 위주라 도보 코스 대상이 아니다', () {
      final Persona? trekker = personas.byId('trekker');
      expect(trekker, isNotNull);
      expect(trekker!.transitShare, 5.4);
      expect(trekker.walkFriendly, isFalse);
      expect(personas.walkFriendly, isNot(contains(trekker)));
    });

    test('관심사로 유형을 추정한다 — 사용자에게 유형을 묻지 않는다', () {
      final Persona? food = personas.match(<Interest>{Interest.food});
      expect(food, isNotNull);
      expect(food!.walkFriendly, isTrue, reason: '도보 친화 유형에서만 고른다');

      final Persona? sea = personas.match(<Interest>{Interest.sea});
      expect(sea, isNotNull);
      expect(sea!.weightFor(Interest.sea), greaterThanOrEqualTo(0.8));
    });

    test('관심사가 비어도 추정이 실패하지 않는다', () {
      expect(personas.match(<Interest>{}), isNotNull);
    });

    test('데이터가 없어도 죽지 않는다 (규칙 6)', () {
      expect(Personas.empty.match(<Interest>{Interest.food}), isNull);
      expect(Personas.empty.primaryTarget, isNull);
    });
  });
}
