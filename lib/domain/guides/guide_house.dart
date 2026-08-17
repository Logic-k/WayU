import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';

/// 문화관광해설사의 집 한 곳.
///
/// 출처: **부산관광공사** 「문화관광해설사의 집」(공공데이터포털 15112288,
/// 이용허락범위 제한 없음). 23곳 전부 `운영기관명 = 부산관광공사`다.
///
/// **순수 Dart다**(Flutter 임포트 금지 — `tool/` CLI가 `dart run`으로 돌아야 한다).
///
/// **왜 이 데이터를 쓰는가**: 공공데이터가 우리 문제 정의를 증명한다.
/// 감천문화마을에는 해설사의 집이 있지만 **중국어 안내가 없고**(en·ja만),
/// 흰여울(영도구)에는 걸어갈 거리에 **아예 없다**. 중화권 방문객이 많은 골목에
/// 사람 해설이 닿지 않는다는 사실이 데이터로 나온다 — 앱이 4로케일 해설을
/// 제공하는 근거가 추측이 아니게 된다.
class GuideHouse {
  const GuideHouse({
    required this.name,
    required this.district,
    required this.coord,
    required this.closedDays,
    required this.summerHours,
    required this.winterHours,
    required this.staff,
    required this.operatorName,
    required this.isOpen,
    required this.englishOk,
    required this.japaneseOk,
    required this.chineseOk,
  });

  factory GuideHouse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> lang =
        (json['lang'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return GuideHouse(
      name: json['name'] as String,
      district: json['district'] as String? ?? '',
      coord: LatLng(
        (json['lat'] as num).toDouble(),
        (json['lng'] as num).toDouble(),
      ),
      closedDays: json['closedDays'] as String? ?? '',
      summerHours: _hours(json['summer']),
      winterHours: _hours(json['winter']),
      staff: (json['staff'] as num?)?.toInt() ?? 0,
      operatorName: json['operator'] as String? ?? '',
      // 원본은 "운영중"/"운영중지" 같은 문자열이다. 값이 없으면 운영으로 본다.
      isOpen: (json['open'] as String? ?? '운영중') != '운영중지',
      englishOk: lang['en'] == true,
      japaneseOk: lang['ja'] == true,
      chineseOk: lang['zh'] == true,
    );
  }

  static List<String> _hours(Object? raw) {
    if (raw is List && raw.length >= 2) {
      return <String>['${raw[0]}', '${raw[1]}'];
    }
    return const <String>[];
  }

  final String name;
  final String district;
  final LatLng coord;
  final String closedDays;

  /// `[시작, 종료]`. 비어 있으면 시간 정보가 없다.
  final List<String> summerHours;
  final List<String> winterHours;

  final int staff;
  final String operatorName;
  final bool isOpen;

  final bool englishOk;
  final bool japaneseOk;
  final bool chineseOk;

  /// 이 해설사의 집이 [locale] 언어로 해설을 제공하는가.
  ///
  /// **한국어는 항상 true**다 — 문화관광해설사의 집은 국문 해설이 기본이고,
  /// 원본 데이터는 외국어 가능 여부만 담는다(영어·일본어·중국어 3개 칼럼).
  /// 간체·번체는 원본이 구분하지 않으므로 **둘 다 `중국어안내가능여부`를 따른다** —
  /// 데이터에 없는 구분을 있는 것처럼 꾸미지 않는다.
  bool supportsLocale(AppLocale locale) => switch (locale) {
    AppLocale.ko => true,
    AppLocale.en => englishOk,
    AppLocale.zhHans || AppLocale.zhHant => chineseOk,
  };

  /// [from]까지의 거리(m).
  double distanceTo(LatLng from) => const Distance().distance(from, coord);

  /// 휴무일을 [locale] 언어로 옮긴다.
  ///
  /// **왜 필요한가**: 원본 데이터는 한국어만 준다(`월,설,추석`). 중화권 FIT가
  /// 타깃인데 휴무일을 못 읽으면 **현장에서 헛걸음한다** — 실기 확인에서 간체
  /// 화면에 한국어가 그대로 남는 것을 보고 고쳤다.
  ///
  /// **모르는 토큰은 원문 그대로 남긴다.** 데이터가 바뀌어 새 값이 들어와도
  /// 정보를 잃지 않고, 없는 뜻을 지어내지도 않는다(규칙 7).
  ///
  /// 지점 **이름은 번역하지 않는다** — 현장 표지판이 한국어이므로 한국어 이름이
  /// 오히려 찾는 데 도움이 된다.
  String closedDaysIn(AppLocale locale) {
    if (closedDays.isEmpty) {
      return '';
    }
    final Map<String, String>? table = _closedDayWords[locale];
    if (table == null) {
      return closedDays;
    }
    return closedDays
        .split(',')
        .map((String token) {
          final String t = token.trim();
          return table[t] ?? t;
        })
        .join(', ');
  }

  /// 원본에 실제로 등장하는 값은 `월,설,추석`과 `월,화,설,추석`뿐이다(23곳 실측).
  /// 나머지 요일도 넣어 데이터가 늘어나도 대응한다.
  static const Map<AppLocale, Map<String, String>> _closedDayWords =
      <AppLocale, Map<String, String>>{
        AppLocale.zhHans: <String, String>{
          '월': '周一', '화': '周二', '수': '周三', '목': '周四',
          '금': '周五', '토': '周六', '일': '周日',
          '설': '春节', '추석': '中秋节',
        },
        AppLocale.zhHant: <String, String>{
          '월': '週一', '화': '週二', '수': '週三', '목': '週四',
          '금': '週五', '토': '週六', '일': '週日',
          '설': '春節', '추석': '中秋節',
        },
        AppLocale.en: <String, String>{
          '월': 'Mon', '화': 'Tue', '수': 'Wed', '목': 'Thu',
          '금': 'Fri', '토': 'Sat', '일': 'Sun',
          '설': 'Lunar New Year', '추석': 'Chuseok',
        },
      };
}

/// 번들된 해설사의 집 전체와 출처 정보.
class GuideHouses {
  const GuideHouses({
    required this.houses,
    required this.source,
    required this.sourceName,
    required this.provider,
  });

  factory GuideHouses.fromJson(Map<String, dynamic> json) => GuideHouses(
    houses: ((json['houses'] as List<dynamic>?) ?? const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .map(GuideHouse.fromJson)
        .toList(growable: false),
    source: json['source'] as String? ?? '',
    sourceName: json['sourceName'] as String? ?? '',
    provider: json['provider'] as String? ?? '',
  );

  static const GuideHouses empty = GuideHouses(
    houses: <GuideHouse>[],
    source: '',
    sourceName: '',
    provider: '',
  );

  final List<GuideHouse> houses;

  /// 데이터 출처 식별자 (예: `bto-guide-house:15112288`).
  final String source;
  final String sourceName;

  /// 제공기관 — `부산관광공사`.
  final String provider;

  /// 걸어갈 만한 거리에 있는 해설사의 집. 가까운 순.
  ///
  /// [withinMetres] 기본 1 km는 "같은 마을 또는 바로 옆"을 뜻한다. 실측 결과
  /// 감천은 189 m에 한 곳이 있고 그다음이 1,135 m(서구 임시수도기념관)로
  /// 뚝 떨어진다 — 1 km면 같은 동네만 걸린다.
  List<GuideHouse> near(LatLng from, {double withinMetres = 1000}) {
    final List<GuideHouse> found = houses
        .where(
          (GuideHouse h) => h.isOpen && h.distanceTo(from) <= withinMetres,
        )
        .toList();
    found.sort(
      (GuideHouse a, GuideHouse b) =>
          a.distanceTo(from).compareTo(b.distanceTo(from)),
    );
    return List<GuideHouse>.unmodifiable(found);
  }
}
