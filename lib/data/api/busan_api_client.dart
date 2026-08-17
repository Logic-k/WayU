import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/api/api_exception.dart';
import 'package:wayu/data/api/data_source_config.dart';
import 'package:wayu/data/api/json_transport.dart';
import 'package:wayu/data/api/response_envelope.dart';

/// 부산명소정보 한 건.
///
/// **중문 응답에서도 `MAIN_TITLE`은 한국어로 온다** (실측). 로케일별 명칭은
/// `PLACE`/`TITLE`에 들어 있으므로 [localizedName]을 쓴다.
class AttractionItem {
  const AttractionItem({
    required this.ucSeq,
    required this.mainTitle,
    required this.place,
    required this.title,
    required this.subtitle,
    required this.gugunName,
    required this.address,
    required this.lat,
    required this.lng,
    required this.body,
    required this.trafficInfo,
    required this.facilityInfo,
    required this.usageAmount,
    required this.homepageUrl,
    required this.imageUrl,
    required this.thumbUrl,
  });

  final String ucSeq;
  final String mainTitle;
  final String place;
  final String title;
  final String subtitle;
  final String gugunName;
  final String address;
  final double? lat;
  final double? lng;

  /// `ITEMCNTNTS` — 상세 설명
  final String body;

  /// `TRFC_INFO` — 버스 노선·주차 안내 (F7 교통 연결의 원천)
  final String trafficInfo;

  /// `MIDDLE_SIZE_RM1` — 편의시설 (휠체어·장애인주차장 등)
  final String facilityInfo;

  final String usageAmount;
  final String homepageUrl;
  final String imageUrl;
  final String thumbUrl;

  /// 해당 로케일에서 쓸 명칭. `PLACE` → `TITLE` → `MAIN_TITLE` 순으로 내려간다.
  String get localizedName => <String>[
    place,
    title,
    mainTitle,
  ].firstWhere((String s) => s.isNotEmpty, orElse: () => '');

  static AttractionItem fromJson(Map<String, dynamic> json) => AttractionItem(
    ucSeq: json['UC_SEQ']?.toString() ?? '',
    mainTitle: _str(json['MAIN_TITLE']),
    place: _str(json['PLACE']),
    title: _str(json['TITLE']),
    subtitle: _str(json['SUBTITLE']),
    gugunName: _str(json['GUGUN_NM']),
    address: _str(json['ADDR1']),
    lat: _num(json['LAT']),
    lng: _num(json['LNG']),
    body: _str(json['ITEMCNTNTS']),
    trafficInfo: _str(json['TRFC_INFO']),
    facilityInfo: _str(json['MIDDLE_SIZE_RM1']),
    usageAmount: _str(json['USAGE_AMOUNT']),
    homepageUrl: _str(json['HOMEPAGE_URL']),
    imageUrl: _str(json['MAIN_IMG_NORMAL']),
    thumbUrl: _str(json['MAIN_IMG_THUMB']),
  );

  @override
  String toString() => 'AttractionItem($ucSeq, $localizedName)';
}

/// 관광실태조사 한 행 = 관광지 하나.
class VisitorStat {
  const VisitorStat({
    required this.spot,
    required this.byAge,
    required this.byProvince,
    required this.bySpendCategory,
  });

  final String spot;

  /// `teens`, `agetwenties`, … → 방문객 수
  final Map<String, int> byAge;

  /// `provinceseoul`, `provincegyeonggi`, … → 방문객 수
  final Map<String, int> byProvince;

  /// `entertainment`, `distribution`, … → 소비 금액(원)
  final Map<String, int> bySpendCategory;

  int get totalVisitors => byAge.values.fold(0, (int a, int b) => a + b);

  /// 방문객이 가장 많은 연령대 키. 데이터가 없으면 null.
  String? get topAgeGroup => _topKey(byAge);

  /// 소비가 가장 큰 카테고리 키.
  String? get topSpendCategory => _topKey(bySpendCategory);

  /// 방문객 상위 [n]개 출발지.
  List<String> topProvinces(int n) {
    final List<MapEntry<String, int>> sorted = byProvince.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) =>
          b.value.compareTo(a.value));
    return sorted.take(n).map((MapEntry<String, int> e) => e.key).toList();
  }

  static const List<String> ageKeys = <String>[
    'teens',
    'agetwenties',
    'agethirties',
    'ageforties',
    'agefifties',
    'agesixties',
  ];

  static const List<String> spendKeys = <String>[
    'distribution',
    'medical',
    'entertainment',
    'edu',
    'clothing',
    'beauty',
    'sports',
    'grocery',
    'travel',
    'electronic',
    'service',
    'oiling',
    'car',
    'online',
  ];

  static VisitorStat fromJson(Map<String, dynamic> json) {
    final Map<String, int> ages = <String, int>{};
    for (final String k in ageKeys) {
      final int? v = _int(json[k]);
      if (v != null) {
        ages[k] = v;
      }
    }
    final Map<String, int> provinces = <String, int>{};
    final Map<String, int> spend = <String, int>{};
    json.forEach((String key, dynamic value) {
      if (key.startsWith('province')) {
        final int? v = _int(value);
        if (v != null) {
          provinces[key] = v;
        }
      } else if (spendKeys.contains(key)) {
        final int? v = _int(value);
        if (v != null) {
          spend[key] = v;
        }
      }
    });
    return VisitorStat(
      spot: _str(json['spot']),
      byAge: ages,
      byProvince: provinces,
      bySpendCategory: spend,
    );
  }

  static String? _topKey(Map<String, int> m) {
    if (m.isEmpty) {
      return null;
    }
    String best = m.keys.first;
    for (final MapEntry<String, int> e in m.entries) {
      if (e.value > m[best]!) {
        best = e.key;
      }
    }
    return best;
  }

  @override
  String toString() => 'VisitorStat($spot, $totalVisitors명)';
}

/// 부산광역시 계열 클라이언트 (`6260000`).
///
/// TourAPI와 분리한 이유: JSON 파라미터 이름(`resultType` vs `_type`),
/// 정상 코드 자릿수(`00` vs `0000`), 응답 봉투가 모두 다르다.
/// 하나로 합치면 조용히 깨진다. (docs/data-sources.md §0)
class BusanApiClient {
  BusanApiClient({required this.serviceKey, JsonTransport? transport})
    : _transport = transport ?? HttpJsonTransport();

  final String serviceKey;
  final JsonTransport _transport;

  static String operationFor(AppLocale locale) => switch (locale) {
    AppLocale.ko => 'getAttractionKr',
    AppLocale.zhHans => 'getAttractionZhs',
    AppLocale.zhHant => 'getAttractionZht',
    AppLocale.en => 'getAttractionEn',
  };

  /// `getAttractionZhs`는 `UC_SEQ`를 무시한다 (실측 2026-08-17).
  /// 단건 조회를 요청해도 전체 목록의 1페이지가 온다.
  static bool ignoresUcSeq(AppLocale locale) => locale == AppLocale.zhHans;

  Future<ApiEnvelope> _call(
    String path,
    String operation,
    Map<String, String> params,
  ) async {
    final Uri uri = Uri.parse('$path/$operation').replace(
      queryParameters: <String, String>{
        'serviceKey': serviceKey,
        'resultType': 'json',
        ...params,
      },
    );
    final String body = await _transport.get(uri);
    return ApiEnvelope.parse(
      body,
      operationKey: operation,
      endpoint: '$path/$operation',
    );
  }

  /// 명소 목록. [ucSeq]를 주면 단건을 노린다.
  ///
  /// 간체는 서버가 `UC_SEQ`를 무시하므로 **목록을 받아 클라이언트에서 걸러낸다.**
  /// 호출자는 이 차이를 몰라도 되게 감싼다.
  Future<List<AttractionItem>> attractions({
    required AppLocale locale,
    String? ucSeq,
    int numOfRows = 100,
    int pageNo = 1,
  }) async {
    final String operation = operationFor(locale);
    final bool needsClientFilter = ucSeq != null && ignoresUcSeq(locale);

    final ApiEnvelope envelope = await _call(
      Endpoints.busanAttraction,
      operation,
      <String, String>{
        // 서버가 무시하는 경우엔 충분히 큰 페이지를 받아야 원하는 항목이 들어온다.
        'numOfRows': needsClientFilter ? '300' : '$numOfRows',
        'pageNo': '$pageNo',
        if (ucSeq != null && !needsClientFilter) 'UC_SEQ': ucSeq,
      },
    );

    final List<AttractionItem> items = envelope.items
        .map(AttractionItem.fromJson)
        .toList();
    if (ucSeq == null) {
      return items;
    }
    return items
        .where((AttractionItem it) => it.ucSeq == ucSeq)
        .toList(growable: false);
  }

  /// 단건 조회. 없으면 [ApiErrorKind.noData]로 던진다.
  Future<AttractionItem> attraction({
    required AppLocale locale,
    required String ucSeq,
  }) async {
    final List<AttractionItem> items = await attractions(
      locale: locale,
      ucSeq: ucSeq,
    );
    if (items.isEmpty) {
      throw ApiException(
        kind: ApiErrorKind.noData,
        message: 'UC_SEQ $ucSeq (${locale.jsonKey}) 결과 없음',
        endpoint: operationFor(locale),
      );
    }
    return items.first;
  }

  /// 관광실태조사 — 26개 관광지 전체.
  Future<List<VisitorStat>> visitorStats({int numOfRows = 30}) async {
    final ApiEnvelope envelope = await _call(
      Endpoints.busanTourStat,
      'getVisitorStatInfo2',
      <String, String>{'numOfRows': '$numOfRows', 'pageNo': '1'},
    );
    return envelope.items.map(VisitorStat.fromJson).toList(growable: false);
  }

  /// 관광지명으로 통계 한 건 찾기. 부분 일치(공백 제거)로 비교한다.
  Future<VisitorStat?> visitorStatFor(String spotName) async {
    final String needle = spotName.replaceAll(RegExp(r'\s+'), '');
    final List<VisitorStat> all = await visitorStats();
    for (final VisitorStat s in all) {
      if (s.spot.replaceAll(RegExp(r'\s+'), '').contains(needle)) {
        return s;
      }
    }
    return null;
  }
}

String _str(Object? v) => v is String ? v : (v?.toString() ?? '');

double? _num(Object? v) {
  if (v is num) {
    return v.toDouble();
  }
  if (v is String) {
    return double.tryParse(v);
  }
  return null;
}

int? _int(Object? v) {
  if (v is int) {
    return v;
  }
  if (v is String) {
    return int.tryParse(v);
  }
  if (v is double) {
    return v.round();
  }
  return null;
}
