import 'package:wayu/core/locale/app_locale.dart';

/// 부산관광공사 시티투어 노선·이용 정보.
///
/// 출처: **부산관광공사** 「시티투어 노선안내」(공공데이터포털 15139527) +
/// 「시티투어 이용안내」(15139526). 이용허락 제1유형(출처표시), 시티투어팀 제공.
///
/// **순수 Dart다**(Flutter 임포트 금지 — `tool/` CLI가 `dart run`으로 돌아야 한다).
///
/// **왜 이 데이터가 코스를 결정하는가**: 노선표에 대상 지역이 실제 정류장으로 들어 있다.
/// 흰여울은 그린라인이 하루 9번, 감천은 오렌지라인이 6번 선다. 그리고 서부산테마
/// 노선은 감천에 **자유시간 60분**을 준다. 즉 "몇 시에 도착해 몇 분을 쓸 수 있는가"가
/// 공공데이터로 정해진다 — 플래너의 시간 예산이 곧 시티투어 시간표다.
class CityTourArrival {
  const CityTourArrival({
    required this.route,
    required this.stop,
    required this.times,
  });

  factory CityTourArrival.fromJson(Map<String, dynamic> json) =>
      CityTourArrival(
        route: json['route'] as String? ?? '',
        stop: json['stop'] as String? ?? '',
        times: ((json['times'] as List<dynamic>?) ?? const <dynamic>[])
            .map((dynamic e) => '$e')
            .toList(growable: false),
      );

  /// 노선명 (그린라인 / 오렌지라인 / 서부산테마 …).
  final String route;

  /// 노선표에 적힌 정류장 이름. 우리 지역명과 표기가 다를 수 있어 원문을 보관한다.
  final String stop;

  /// "HH:MM" 정차 시각. 오름차순.
  final List<String> times;

  /// [afterMinutes](자정 기준 분) 이후 첫 정차 시각. 없으면 null.
  String? nextAfter(int afterMinutes) {
    for (final String t in times) {
      if (_toMinutes(t) >= afterMinutes) {
        return t;
      }
    }
    return null;
  }

  /// 막차 정차 시각.
  String? get last => times.isEmpty ? null : times.last;
}

/// 지정 정류장에서 주어지는 자유시간(서부산테마 노선).
class CityTourFreeTime {
  const CityTourFreeTime({
    required this.route,
    required this.arrive,
    required this.depart,
    required this.minutes,
  });

  factory CityTourFreeTime.fromJson(Map<String, dynamic> json) =>
      CityTourFreeTime(
        route: json['route'] as String? ?? '',
        arrive: json['arrive'] as String? ?? '',
        depart: json['depart'] as String? ?? '',
        minutes: (json['minutes'] as num?)?.toInt() ?? 0,
      );

  final String route;
  final String arrive;
  final String depart;

  /// 버스가 서 있는 시간(분). 이 안에 코스를 끝내야 한다.
  final int minutes;
}

class CityTourRegionInfo {
  const CityTourRegionInfo({required this.arrivals, this.freeTime});

  factory CityTourRegionInfo.fromJson(Map<String, dynamic> json) =>
      CityTourRegionInfo(
        arrivals: ((json['arrivals'] as List<dynamic>?) ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map(CityTourArrival.fromJson)
            .toList(growable: false),
        freeTime: json['freeTime'] is Map<String, dynamic>
            ? CityTourFreeTime.fromJson(json['freeTime'] as Map<String, dynamic>)
            : null,
      );

  final List<CityTourArrival> arrivals;
  final CityTourFreeTime? freeTime;

  bool get isServed => arrivals.isNotEmpty;

  /// 하루 정차 횟수 합계.
  int get dailyStops =>
      arrivals.fold(0, (int a, CityTourArrival b) => a + b.times.length);
}

/// 번들된 시티투어 정보 전체.
class CityTour {
  const CityTour({
    required this.source,
    required this.sourceName,
    required this.provider,
    required this.closedDays,
    required this.usage,
    required this.byRegion,
  });

  factory CityTour.fromJson(Map<String, dynamic> json) => CityTour(
    source: json['source'] as String? ?? '',
    sourceName: json['sourceName'] as String? ?? '',
    provider: json['provider'] as String? ?? '',
    closedDays: ((json['closedDays'] as List<dynamic>?) ?? const <dynamic>[])
        .map((dynamic e) => '$e')
        .toList(growable: false),
    usage: ((json['usage'] as Map<String, dynamic>?) ?? const <String, dynamic>{})
        .map((String k, dynamic v) => MapEntry<String, String>(k, '$v')),
    byRegion:
        ((json['byRegion'] as Map<String, dynamic>?) ?? const <String, dynamic>{})
            .map(
              (String k, dynamic v) => MapEntry<String, CityTourRegionInfo>(
                k,
                CityTourRegionInfo.fromJson(v as Map<String, dynamic>),
              ),
            ),
  );

  static const CityTour empty = CityTour(
    source: '',
    sourceName: '',
    provider: '',
    closedDays: <String>[],
    usage: <String, String>{},
    byRegion: <String, CityTourRegionInfo>{},
  );

  final String source;
  final String sourceName;

  /// 제공기관 — `부산관광공사`.
  final String provider;

  /// 휴무 요일. 원본은 `수~일 주5일 운행(월, 화 휴무)`이고 여기서 뽑아 `['월','화']`.
  final List<String> closedDays;

  /// 이용안내 원문 그대로(운행시간·결제방법 등). 화면에 보여줄 때만 쓴다.
  final Map<String, String> usage;

  final Map<String, CityTourRegionInfo> byRegion;

  CityTourRegionInfo? forRegion(String regionId) => byRegion[regionId];

  /// [weekday]는 `DateTime.weekday`(월=1 … 일=7).
  ///
  /// **월·화에는 시티투어가 서지 않는다.** 이걸 모르고 골목까지 갔다가 돌아오는
  /// 일이 없어야 한다 — 중화권 FIT에게는 더더욱 그렇다.
  bool runsOn(int weekday) => !closedDays.contains(_weekdayKo(weekday));

  /// 휴무 요일을 [locale] 언어로.
  ///
  /// 원본이 한국어로만 주므로 옮긴다. **모르는 값은 원문 그대로 남긴다** —
  /// 데이터가 바뀌어도 정보를 잃지 않고, 없는 뜻을 지어내지 않는다.
  String closedDaysIn(AppLocale locale) {
    if (closedDays.isEmpty) {
      return '';
    }
    final Map<String, String>? table = _dayWords[locale];
    if (table == null) {
      return closedDays.join(', ');
    }
    return closedDays.map((String d) => table[d] ?? d).join(', ');
  }

  static String _weekdayKo(int weekday) =>
      const <String>['월', '화', '수', '목', '금', '토', '일'][(weekday - 1) % 7];

  static const Map<AppLocale, Map<String, String>> _dayWords =
      <AppLocale, Map<String, String>>{
        AppLocale.zhHans: <String, String>{
          '월': '周一', '화': '周二', '수': '周三', '목': '周四',
          '금': '周五', '토': '周六', '일': '周日',
        },
        AppLocale.zhHant: <String, String>{
          '월': '週一', '화': '週二', '수': '週三', '목': '週四',
          '금': '週五', '토': '週六', '일': '週日',
        },
        AppLocale.en: <String, String>{
          '월': 'Mon', '화': 'Tue', '수': 'Wed', '목': 'Thu',
          '금': 'Fri', '토': 'Sat', '일': 'Sun',
        },
      };
}

int _toMinutes(String hhmm) {
  final List<String> parts = hhmm.split(':');
  if (parts.length != 2) {
    return -1;
  }
  return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
}
