/// data.go.kr 오류를 한 종류로 모아 보고한다.
///
/// 포털은 **에러를 `_type=json`을 줘도 XML로** 반환한다(가이드 명시):
/// ```xml
/// <OpenAPI_ServiceResponse><cmmMsgHeader>
///   <returnAuthMsg>SERVICE_KEY_IS_NOT_REGISTERED_ERROR</returnAuthMsg>
///   <returnReasonCode>30</returnReasonCode>
/// </cmmMsgHeader></OpenAPI_ServiceResponse>
/// ```
class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.code,
    this.endpoint,
  });

  final ApiErrorKind kind;
  final String message;

  /// 포털/제공기관 코드 (예: `30`, `22`, `0000`, `03`)
  final String? code;
  final String? endpoint;

  /// 재시도가 의미 있는 오류인가 (쿼터·키 문제는 재시도해도 같다).
  bool get isTransient =>
      kind == ApiErrorKind.network || kind == ApiErrorKind.serverTimeout;

  @override
  String toString() =>
      'ApiException(${kind.name}${code == null ? '' : ' $code'}): $message'
      '${endpoint == null ? '' : ' [$endpoint]'}';
}

enum ApiErrorKind {
  /// 네트워크 실패 (오프라인 포함)
  network,

  /// 인증키 미등록/만료/IP 미등록 (30, 31, 32)
  auth,

  /// 일 트래픽 초과 (22)
  quotaExceeded,

  /// 서비스 없음/폐기 (12), 접근거부 (20)
  serviceUnavailable,

  /// 제공기관 타임아웃 (05)
  serverTimeout,

  /// 잘못된 파라미터 (10, 11)
  badRequest,

  /// 데이터 없음 (03) — 오류가 아닐 수도 있으니 호출자가 판단
  noData,

  /// 응답 형태가 기대와 다름 (JSON 아님, 필드 누락 등)
  malformedResponse,

  /// 그 외 (01, 02, 04, 99)
  unknown,
}

/// 포털 레벨 코드 → 분류. 가이드의 에러코드 표 기준.
ApiErrorKind classifyPortalCode(String? code) => switch (code) {
  '30' || '31' || '32' => ApiErrorKind.auth,
  '22' => ApiErrorKind.quotaExceeded,
  '12' || '20' => ApiErrorKind.serviceUnavailable,
  '05' => ApiErrorKind.serverTimeout,
  '03' => ApiErrorKind.noData,
  '10' || '11' => ApiErrorKind.badRequest,
  _ => ApiErrorKind.unknown,
};

/// XML 오류 봉투에서 코드·메시지를 뽑는다.
///
/// 정규식으로 처리한다 — 오류 응답 하나를 위해 XML 파서 의존성을 늘리지 않는다.
/// 오류 봉투가 아니면 null.
({String? code, String message})? parsePortalXmlError(String body) {
  if (!body.contains('cmmMsgHeader') && !body.contains('OpenAPI_Service')) {
    return null;
  }
  final RegExpMatch? reason = RegExp(
    r'<returnReasonCode>\s*(\d+)\s*</returnReasonCode>',
  ).firstMatch(body);
  final RegExpMatch? auth = RegExp(
    r'<returnAuthMsg>\s*([^<]+?)\s*</returnAuthMsg>',
  ).firstMatch(body);
  final RegExpMatch? err = RegExp(
    r'<errMsg>\s*([^<]+?)\s*</errMsg>',
  ).firstMatch(body);
  return (
    code: reason?.group(1),
    message: auth?.group(1) ?? err?.group(1) ?? '알 수 없는 포털 오류',
  );
}
