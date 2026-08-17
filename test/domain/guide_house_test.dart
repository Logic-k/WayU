import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/domain/guides/guide_house.dart';
import 'package:wayu/domain/models/region.dart';

GuideHouses _loadBundled() => GuideHouses.fromJson(
  json.decode(File('assets/guides/guide_houses.json').readAsStringSync())
      as Map<String, dynamic>,
);

Region _loadRegion(String file) => Region.fromJson(
  json.decode(File('assets/regions/$file').readAsStringSync())
      as Map<String, dynamic>,
);

void main() {
  late GuideHouses data;
  late Region huinnyeoul;
  late Region gamcheon;

  setUpAll(() {
    data = _loadBundled();
    huinnyeoul = _loadRegion('huinnyeoul.json');
    gamcheon = _loadRegion('gamcheon.json');
  });

  group('번들 데이터 정합성 (부산관광공사 15112288)', () {
    test('출처와 제공기관이 부산관광공사로 기록돼 있다', () {
      expect(data.provider, '부산관광공사');
      expect(data.source, 'bto-guide-house:15112288');
      expect(data.sourceName, contains('문화관광해설사의 집'));
    });

    test('⭐ 23곳 전부 운영기관이 부산관광공사다 (자격 요건 근거)', () {
      // 공모전 요건: "부산관광공사 공공데이터 1종 이상 활용 필수".
      // 데이터 자체가 운영기관을 명시하므로 근거가 데이터 안에 있다.
      expect(data.houses, hasLength(23));
      for (final GuideHouse h in data.houses) {
        expect(h.operatorName, '부산관광공사', reason: h.name);
      }
    });

    test('좌표와 운영시간이 파싱된다', () {
      for (final GuideHouse h in data.houses) {
        expect(h.coord.latitude, inInclusiveRange(34.8, 35.5), reason: h.name);
        expect(
          h.coord.longitude,
          inInclusiveRange(128.7, 129.4),
          reason: h.name,
        );
        expect(h.summerHours, hasLength(2), reason: h.name);
      }
    });
  });

  group('⭐ 공공데이터가 문제 정의를 증명한다', () {
    test('감천문화마을에는 해설사의 집이 걸어갈 거리에 있다', () {
      final List<GuideHouse> near = data.near(gamcheon.bounds.center);

      expect(near, isNotEmpty);
      expect(near.first.name, '감천문화마을');
      expect(
        near.first.distanceTo(gamcheon.bounds.center),
        lessThan(400),
        reason: '마을 안이라고 부를 수 있는 거리',
      );
    });

    test('⭐ 그런데 감천은 중국어 해설을 제공하지 않는다', () {
      // 이것이 앱이 4로케일 해설을 제공하는 근거다 — 추측이 아니라 데이터다.
      final GuideHouse gamcheonHouse = data.near(gamcheon.bounds.center).first;

      expect(gamcheonHouse.englishOk, isTrue);
      expect(gamcheonHouse.japaneseOk, isTrue);
      expect(gamcheonHouse.chineseOk, isFalse, reason: '중국어 안내 없음');

      expect(gamcheonHouse.supportsLocale(AppLocale.ko), isTrue);
      expect(gamcheonHouse.supportsLocale(AppLocale.en), isTrue);
      expect(gamcheonHouse.supportsLocale(AppLocale.zhHans), isFalse);
      expect(gamcheonHouse.supportsLocale(AppLocale.zhHant), isFalse);
    });

    test('⭐ 흰여울(영도구)에는 걸어갈 거리에 해설사의 집이 없다', () {
      expect(
        data.near(huinnyeoul.bounds.center),
        isEmpty,
        reason: '영도구에는 태종대·동삼동패총관뿐이고 3.5km 이상 떨어져 있다',
      );
    });

    test('부산 전체로는 중국어 해설이 다수 있다 — 정작 두 골목에만 없다', () {
      final int zhCapable = data.houses
          .where((GuideHouse h) => h.chineseOk)
          .length;
      expect(
        zhCapable,
        greaterThan(10),
        reason: '중국어 해설 역량 자체는 있는데 대상 골목에 배치되지 않았다',
      );
    });
  });

  group('near() 규칙', () {
    test('반경을 넓히면 옆 동네가 걸린다', () {
      // 기본 1km는 "같은 동네"만 잡는다. 3km면 서구·중구까지 들어온다.
      final int within1km = data.near(gamcheon.bounds.center).length;
      final int within3km = data
          .near(gamcheon.bounds.center, withinMetres: 3000)
          .length;

      expect(within1km, 1);
      expect(within3km, greaterThan(within1km));
    });

    test('가까운 순으로 정렬된다', () {
      final List<GuideHouse> near = data.near(
        gamcheon.bounds.center,
        withinMetres: 5000,
      );
      final LatLng from = gamcheon.bounds.center;
      for (int i = 1; i < near.length; i++) {
        expect(
          near[i].distanceTo(from),
          greaterThanOrEqualTo(near[i - 1].distanceTo(from)),
        );
      }
    });

    test('운영 중지된 곳은 제외한다', () {
      final GuideHouses withClosed = GuideHouses.fromJson(<String, dynamic>{
        'provider': '부산관광공사',
        'houses': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': '문닫은곳',
            'lat': gamcheon.bounds.center.latitude,
            'lng': gamcheon.bounds.center.longitude,
            'open': '운영중지',
            'lang': <String, dynamic>{'zh': true},
          },
        ],
      });
      expect(withClosed.houses.single.isOpen, isFalse);
      expect(withClosed.near(gamcheon.bounds.center), isEmpty);
    });
  });

  group('⭐ 휴무일을 로케일 언어로 옮긴다', () {
    // 실기 확인에서 간체 화면에 "월,설,추석"이 한국어로 그대로 남는 것을 발견했다.
    // 중화권 FIT가 타깃인데 휴무일을 못 읽으면 현장에서 헛걸음한다.
    test('간체·번체·영문으로 각각 옮긴다', () {
      final GuideHouse h = data.near(gamcheon.bounds.center).first;
      expect(h.closedDays, '월,설,추석', reason: '원본은 한국어다');

      expect(h.closedDaysIn(AppLocale.ko), '월,설,추석');
      expect(h.closedDaysIn(AppLocale.zhHans), '周一, 春节, 中秋节');
      expect(h.closedDaysIn(AppLocale.zhHant), '週一, 春節, 中秋節');
      expect(h.closedDaysIn(AppLocale.en), 'Mon, Lunar New Year, Chuseok');
    });

    test('간체와 번체가 서로 다른 자형을 쓴다', () {
      final GuideHouse h = data.near(gamcheon.bounds.center).first;
      expect(
        h.closedDaysIn(AppLocale.zhHans),
        isNot(h.closedDaysIn(AppLocale.zhHant)),
      );
    });

    test('⭐ 모르는 토큰은 원문 그대로 남긴다 (없는 뜻을 지어내지 않는다)', () {
      final GuideHouse h = GuideHouse.fromJson(<String, dynamic>{
        'name': 'x',
        'lat': 35.1,
        'lng': 129.0,
        'closedDays': '월,단오,셋째주 화요일',
      });
      final String zh = h.closedDaysIn(AppLocale.zhHans);
      expect(zh, contains('周一'), reason: '아는 것은 옮긴다');
      expect(zh, contains('단오'), reason: '모르는 것은 그대로 남긴다');
      expect(zh, contains('셋째주 화요일'));
    });

    test('휴무일이 비면 빈 문자열이다', () {
      final GuideHouse h = GuideHouse.fromJson(<String, dynamic>{
        'name': 'x',
        'lat': 35.1,
        'lng': 129.0,
      });
      expect(h.closedDaysIn(AppLocale.zhHans), isEmpty);
    });
  });

  test('한국어는 데이터에 칼럼이 없어도 항상 제공으로 본다', () {
    // 원본은 외국어 3종(영·일·중)만 담는다. 문화관광해설사의 집은 국문이 기본이다.
    final GuideHouse noForeign = GuideHouse.fromJson(<String, dynamic>{
      'name': '국문만',
      'lat': 35.1,
      'lng': 129.0,
      'lang': <String, dynamic>{'en': false, 'ja': false, 'zh': false},
    });
    expect(noForeign.supportsLocale(AppLocale.ko), isTrue);
    expect(noForeign.supportsLocale(AppLocale.en), isFalse);
  });
}
