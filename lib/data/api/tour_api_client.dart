import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/api/api_exception.dart';
import 'package:wayu/data/api/data_source_config.dart';
import 'package:wayu/data/api/json_transport.dart';
import 'package:wayu/data/api/response_envelope.dart';
import 'package:wayu/domain/models/region.dart' show CopyrightType;

/// TourAPI 목록/상세 항목.
class TourItem {
  const TourItem({
    required this.contentId,
    required this.contentTypeId,
    required this.title,
    required this.addr1,
    required this.lat,
    required this.lng,
    required this.copyright,
    required this.firstImage,
    required this.overview,
    required this.homepage,
    required this.tel,
    required this.distanceM,
    required this.modifiedTime,
  });

  final String contentId;
  final String contentTypeId;

  /// 로케일별 제목. 중문은 `甘川文化村(감천문화마을)`처럼 한국어가 병기되기도 한다.
  final String title;

  final String addr1;
  final double? lat;
  final double? lng;

  /// `cpyrhtDivCd`. **Type3은 변경금지** — 요약·재편집 불가.
  final CopyrightType? copyright;

  final String firstImage;

  /// `detailCommon2`에서만 채워진다.
  final String overview;

  final String homepage;
  final String tel;

  /// `locationBasedList2`의 `dist` (m). 다른 오퍼레이션에서는 null.
  final double? distanceM;

  final String modifiedTime;

  /// 이 콘텐츠의 원문을 요약해도 되는가. 저작권 정보가 없으면 보수적으로 false.
  bool get allowsSummary => copyright?.allowsModification ?? false;

  /// 제목에서 병기된 한국어 괄호를 떼어낸 값.
  /// `白淺灘文化村(흰여울문화마을)` → `白淺灘文化村`
  String get titleWithoutKoreanGloss {
    final RegExp gloss = RegExp(r'\s*[（(][^（()）]*[가-힣][^（()）]*[)）]\s*$');
    return title.replaceAll(gloss, '').trim();
  }

  static TourItem fromJson(Map<String, dynamic> json) => TourItem(
    contentId: json['contentid']?.toString() ?? '',
    contentTypeId: json['contenttypeid']?.toString() ?? '',
    title: _str(json['title']),
    addr1: _str(json['addr1']),
    lat: _num(json['mapy']),
    lng: _num(json['mapx']),
    copyright: CopyrightType.fromJson(json['cpyrhtDivCd']),
    firstImage: _str(json['firstimage']),
    overview: _str(json['overview']),
    homepage: _str(json['homepage']),
    tel: _str(json['tel']),
    distanceM: _num(json['dist']),
    modifiedTime: _str(json['modifiedtime']),
  );

  @override
  String toString() => 'TourItem($contentId, $title)';
}

/// 한국관광공사 TourAPI 클라이언트 (`B551011`).
///
/// 부산 계열과 분리한 이유는 docs/data-sources.md §0 참조.
/// v4.3/v4.4에서 `areaCode`·`sigunguCode`·`contentTypeId`가 삭제됐으므로
/// 지역 필터는 `lDongRegnCd`(부산=26)를 쓴다.
class TourApiClient {
  TourApiClient({
    required this.serviceKey,
    JsonTransport? transport,
    this.mobileApp = kTourApiMobileApp,
    this.mobileOs = 'AND',
  }) : _transport = transport ?? HttpJsonTransport();

  final String serviceKey;
  final JsonTransport _transport;

  /// 활용 통계 산출용. 가이드가 "반드시 기재"를 요구한다.
  final String mobileApp;
  final String mobileOs;

  /// 로케일 → 서비스 엔드포인트.
  static String endpointFor(AppLocale locale) => switch (locale) {
    AppLocale.ko => Endpoints.tourKor,
    AppLocale.zhHans => Endpoints.tourChs,
    AppLocale.zhHant => Endpoints.tourCht,
    AppLocale.en => Endpoints.tourEng,
  };

  Future<ApiEnvelope> _call(
    String base,
    String operation,
    Map<String, String> params,
  ) async {
    final Uri uri = Uri.parse('$base/$operation').replace(
      queryParameters: <String, String>{
        'serviceKey': serviceKey,
        'MobileOS': mobileOs,
        'MobileApp': mobileApp,
        '_type': 'json',
        ...params,
      },
    );
    // Uri.replace가 UTF-8로 퍼센트 인코딩한다 — 한글 키워드가 CP949로 나가는
    // 문제(개발 셸에서 겪음)는 여기서 발생하지 않는다.
    final String body = await _transport.get(uri);
    return ApiEnvelope.parse(body, endpoint: '$base/$operation');
  }

  /// 키워드 검색. **한국어 키워드로 중문 서비스를 검색할 수 있다**(가이드·실측).
  Future<List<TourItem>> searchKeyword({
    required AppLocale locale,
    required String keyword,
    bool busanOnly = false,
    int numOfRows = 20,
    int pageNo = 1,
    String arrange = 'A',
  }) async {
    final ApiEnvelope envelope = await _call(
      endpointFor(locale),
      'searchKeyword2',
      <String, String>{
        'keyword': keyword,
        'numOfRows': '$numOfRows',
        'pageNo': '$pageNo',
        'arrange': arrange,
        if (busanOnly) 'lDongRegnCd': kLDongRegnCdBusan,
      },
    );
    return envelope.items.map(TourItem.fromJson).toList(growable: false);
  }

  /// 공통 상세정보 — `overview`와 `cpyrhtDivCd`를 여기서 얻는다.
  Future<TourItem> detailCommon({
    required AppLocale locale,
    required String contentId,
  }) async {
    final ApiEnvelope envelope = await _call(
      endpointFor(locale),
      'detailCommon2',
      <String, String>{'contentId': contentId},
    );
    if (envelope.items.isEmpty) {
      throw ApiException(
        kind: ApiErrorKind.noData,
        message: 'contentId $contentId (${locale.jsonKey}) 결과 없음',
        endpoint: 'detailCommon2',
      );
    }
    return TourItem.fromJson(envelope.items.first);
  }

  /// 반경 내 콘텐츠. 체크포인트 후보 발굴에 쓴다.
  Future<List<TourItem>> nearby({
    required AppLocale locale,
    required double lat,
    required double lng,
    int radiusM = 500,
    int numOfRows = 30,
  }) async {
    final ApiEnvelope envelope = await _call(
      endpointFor(locale),
      'locationBasedList2',
      <String, String>{
        'mapX': '$lng',
        'mapY': '$lat',
        'radius': '$radiusM',
        'numOfRows': '$numOfRows',
        'pageNo': '1',
        'arrange': 'E',
      },
    );
    return envelope.items.map(TourItem.fromJson).toList(growable: false);
  }

  /// 무장애 여행 정보 검색 (국문 전용 서비스).
  Future<List<TourItem>> searchBarrierFree({
    required String keyword,
    int numOfRows = 20,
  }) async {
    final ApiEnvelope envelope = await _call(
      Endpoints.tourWith,
      'searchKeyword2',
      <String, String>{
        'keyword': keyword,
        'numOfRows': '$numOfRows',
        'pageNo': '1',
        'arrange': 'A',
      },
    );
    return envelope.items.map(TourItem.fromJson).toList(growable: false);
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
