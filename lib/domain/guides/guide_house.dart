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
