import 'dart:convert';

import 'package:wayu/data/api/api_exception.dart';

/// data.go.kr 응답 봉투를 벗겨 `item` 목록을 꺼낸다.
///
/// **같은 포털인데 봉투가 세 종류다** (2026-08-17 실측):
///
/// 1. 부산 `AttractionService` — 오퍼레이션 이름이 최상위 키:
///    `{"getAttractionKr": {"header": {"code": "00", ...}, "item": [...], "totalCount": 213}}`
/// 2. 부산 `BusanTourStaticService2` + TourAPI 전체:
///    `{"response": {"header": {"resultCode": "00" | "0000"}, "body": {"items": {"item": [...]}, "totalCount": 26}}}`
/// 3. 오류 (인증키·쿼터 등) — JSON 또는 XML:
///    `{"OpenAPI_ServiceResponse": {"cmmMsgHeader": {"errMsg": "...", "returnReasonCode": "30"}}}`
///
/// 정상 코드도 갈린다: 부산 계열 `00`, TourAPI `0000`.
class ApiEnvelope {
  const ApiEnvelope({
    required this.code,
    required this.message,
    required this.items,
    this.totalCount,
    this.numOfRows,
    this.pageNo,
  });

  final String code;
  final String message;
  final List<Map<String, dynamic>> items;
  final int? totalCount;
  final int? numOfRows;
  final int? pageNo;

  bool get isEmpty => items.isEmpty;

  /// 정상 코드는 `00`(부산) 또는 `0000`(TourAPI).
  static const Set<String> okCodes = <String>{'00', '0000'};

  /// 본문을 파싱하고, 오류면 [ApiException]을 던진다.
  ///
  /// [operationKey]는 부산 AttractionService처럼 오퍼레이션 이름이 최상위 키인
  /// 경우에 넘긴다(예: `getAttractionKr`).
  static ApiEnvelope parse(
    String body, {
    String? operationKey,
    String? endpoint,
  }) {
    final String trimmed = body.trimLeft();

    // 1) XML 오류 봉투 (가이드가 설명하는 형태)
    if (trimmed.startsWith('<')) {
      final ({String? code, String message})? err = parsePortalXmlError(body);
      if (err != null) {
        throw ApiException(
          kind: classifyPortalCode(err.code),
          message: err.message,
          code: err.code,
          endpoint: endpoint,
        );
      }
      throw ApiException(
        kind: ApiErrorKind.malformedResponse,
        message: 'JSON을 기대했지만 XML이 왔습니다: ${_head(body)}',
        endpoint: endpoint,
      );
    }

    final Object? decoded;
    try {
      decoded = json.decode(body);
    } on FormatException catch (error) {
      throw ApiException(
        kind: ApiErrorKind.malformedResponse,
        message: 'JSON 파싱 실패: ${error.message} — ${_head(body)}',
        endpoint: endpoint,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        kind: ApiErrorKind.malformedResponse,
        message: '최상위가 객체가 아닙니다: ${_head(body)}',
        endpoint: endpoint,
      );
    }

    // 2) JSON 오류 봉투 (실측: 가이드와 달리 JSON으로 온다)
    final Object? errorRoot = decoded['OpenAPI_ServiceResponse'];
    if (errorRoot is Map<String, dynamic>) {
      final Object? header = errorRoot['cmmMsgHeader'];
      final Map<String, dynamic> h = header is Map<String, dynamic>
          ? header
          : <String, dynamic>{};
      final String? code = h['returnReasonCode']?.toString();
      // 실측: errMsg에 코드명(SERVICE_KEY_IS_NOT_REGISTERED_ERROR),
      // returnAuthMsg에 한국어 설명이 온다 — 가이드 설명과 반대다.
      final String msg = <Object?>[
        h['returnAuthMsg'],
        h['errMsg'],
      ].whereType<String>().where((String s) => s.isNotEmpty).join(' / ');
      throw ApiException(
        kind: classifyPortalCode(code),
        message: msg.isEmpty ? '알 수 없는 포털 오류' : msg,
        code: code,
        endpoint: endpoint,
      );
    }

    // 3-a) 오퍼레이션 이름이 최상위 키인 봉투 (부산 AttractionService)
    final Object? flat = operationKey == null ? null : decoded[operationKey];
    if (flat is Map<String, dynamic>) {
      final Object? header = flat['header'];
      final Map<String, dynamic> h = header is Map<String, dynamic>
          ? header
          : <String, dynamic>{};
      return _finish(
        code: h['code']?.toString() ?? '',
        message: h['message']?.toString() ?? '',
        rawItems: flat['item'],
        totalCount: flat['totalCount'],
        numOfRows: flat['numOfRows'],
        pageNo: flat['pageNo'],
        endpoint: endpoint,
      );
    }

    // 3-b) response/body/items/item 봉투 (TourAPI, BusanTourStaticService2)
    final Object? response = decoded['response'];
    if (response is Map<String, dynamic>) {
      final Object? header = response['header'];
      final Map<String, dynamic> h = header is Map<String, dynamic>
          ? header
          : <String, dynamic>{};
      final Object? bodyNode = response['body'];
      final Map<String, dynamic> b = bodyNode is Map<String, dynamic>
          ? bodyNode
          : <String, dynamic>{};
      // 결과가 없으면 items가 **빈 문자열**로 온다 (실측).
      final Object? itemsNode = b['items'];
      final Object? rawItems = itemsNode is Map<String, dynamic>
          ? itemsNode['item']
          : null;
      return _finish(
        code: h['resultCode']?.toString() ?? '',
        message: h['resultMsg']?.toString() ?? '',
        rawItems: rawItems,
        totalCount: b['totalCount'],
        numOfRows: b['numOfRows'],
        pageNo: b['pageNo'],
        endpoint: endpoint,
      );
    }

    throw ApiException(
      kind: ApiErrorKind.malformedResponse,
      message:
          '알 수 없는 봉투 구조 (최상위 키: ${decoded.keys.take(4).join(", ")})'
          '${operationKey == null ? '' : ' / 기대한 키: $operationKey'}',
      endpoint: endpoint,
    );
  }

  static ApiEnvelope _finish({
    required String code,
    required String message,
    required Object? rawItems,
    required Object? totalCount,
    required Object? numOfRows,
    required Object? pageNo,
    required String? endpoint,
  }) {
    if (!okCodes.contains(code)) {
      throw ApiException(
        kind: classifyPortalCode(code),
        message: message.isEmpty ? '제공기관 오류' : message,
        code: code,
        endpoint: endpoint,
      );
    }
    return ApiEnvelope(
      code: code,
      message: message,
      items: _itemList(rawItems),
      totalCount: _asInt(totalCount),
      numOfRows: _asInt(numOfRows),
      pageNo: _asInt(pageNo),
    );
  }

  /// 결과가 1건이면 배열이 아니라 객체 하나로 오는 경우가 있어 둘 다 받는다.
  static List<Map<String, dynamic>> _itemList(Object? raw) {
    if (raw is List<dynamic>) {
      return raw.whereType<Map<String, dynamic>>().toList(growable: false);
    }
    if (raw is Map<String, dynamic>) {
      return <Map<String, dynamic>>[raw];
    }
    return const <Map<String, dynamic>>[];
  }

  static int? _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is String) {
      return int.tryParse(value);
    }
    if (value is double) {
      return value.round();
    }
    return null;
  }

  static String _head(String body) {
    final String s = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s.length <= 120 ? s : '${s.substring(0, 120)}…';
  }
}
