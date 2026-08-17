import 'dart:convert';
import 'dart:io';

import 'package:wayu/data/llm/llm_client.dart';

/// Google AI Studio(Gemini) 무료 티어 클라이언트.
///
/// - 카드 등록 불요, 키는 `.env`/`--dart-define`으로만 주입 (소스에 넣지 않는다)
/// - **무료 티어 입출력은 모델 개선에 사용될 수 있다**(약관) → 규칙 4에 따라
///   [LlmPromptPayload]에 담긴 익명 값만 보낸다
/// - 실패는 예외가 아니라 [LlmFailure] 값으로 돌려준다(규칙 9 폴백)
///
/// 응답을 JSON으로 강제한다(`responseMimeType: application/json`) — 자유 형식
/// 문장을 그대로 화면에 넣으면 길이·형식·언어가 통제되지 않는다.
class GeminiLlmClient implements LlmClient {
  GeminiLlmClient({
    required this.apiKey,
    this.model = defaultModel,
    HttpClient Function()? httpClientFactory,
    this.timeout = const Duration(seconds: 12),
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new;

  /// **실측으로 고른 모델** (2026-08-17).
  ///
  /// 처음에 문서 기반으로 `gemini-2.5-flash-lite`를 골랐는데 API가
  /// `404 ... no longer available to new users`를 돌려줬다. 키로 실제 호출해
  /// 확인한 결과:
  /// - 동작: `gemini-3.5-flash-lite`, `gemini-3.1-flash-lite`, `gemini-flash-lite-latest`
  /// - **빈 응답**: `gemini-2.5-flash`, `gemini-3.7-flash` — 사고(thinking) 토큰이
  ///   `maxOutputTokens`를 다 소모해 `finishReason=MAX_TOKENS`로 본문이 비어 온다.
  ///   짧은 문장 하나를 받는 용도에는 lite 계열이 맞다.
  ///
  /// `-latest` 알리아스를 쓰지 않는다 — 출품물의 동작이 시간에 따라 흔들리면
  /// 재현이 안 된다. 버전을 고정한다.
  static const String defaultModel = 'gemini-3.5-flash-lite';

  final String apiKey;
  final String model;
  final Duration timeout;
  final HttpClient Function() _httpClientFactory;

  @override
  String get modelId => model;

  Uri get _endpoint => Uri.https(
    'generativelanguage.googleapis.com',
    '/v1beta/models/$model:generateContent',
  );

  @override
  Future<LlmResult> describeCourse(LlmPromptPayload payload) async {
    if (apiKey.isEmpty) {
      return const LlmFailure(LlmFailureKind.noApiKey, '인증키가 없습니다');
    }
    // 프라이버시 자체 점검 — 위반이면 **보내지 않는다**.
    final List<String> violations = payload.privacyViolations();
    if (violations.isNotEmpty) {
      return LlmFailure(
        LlmFailureKind.unknown,
        '프라이버시 점검 실패, 전송하지 않음: ${violations.join("; ")}',
      );
    }

    final HttpClient client = _httpClientFactory();
    try {
      final HttpClientRequest request = await client.postUrl(_endpoint);
      request.headers
        ..set(HttpHeaders.contentTypeHeader, 'application/json')
        // 키를 URL 쿼리에 넣지 않는다 — 로그·리퍼러에 남는다.
        ..set('x-goog-api-key', apiKey);
      request.add(utf8.encode(jsonEncode(_requestBody(payload))));

      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String body = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join();

      return _interpret(response.statusCode, body);
    } on SocketException catch (e) {
      return LlmFailure(LlmFailureKind.offline, '네트워크 없음: ${e.message}');
    } catch (error) {
      return LlmFailure(LlmFailureKind.unknown, '$error');
    } finally {
      client.close(force: true);
    }
  }

  Map<String, dynamic> _requestBody(LlmPromptPayload payload) =>
      <String, dynamic>{
        'contents': <dynamic>[
          <String, dynamic>{
            'role': 'user',
            'parts': <dynamic>[
              <String, dynamic>{'text': buildPrompt(payload)},
            ],
          },
        ],
        'systemInstruction': <String, dynamic>{
          'parts': <dynamic>[
            <String, dynamic>{'text': _systemInstruction},
          ],
        },
        'generationConfig': <String, dynamic>{
          // JSON 강제 — 형식이 흔들리면 화면이 깨진다.
          'responseMimeType': 'application/json',
          'responseSchema': <String, dynamic>{
            'type': 'OBJECT',
            'properties': <String, dynamic>{
              'narrative': <String, dynamic>{'type': 'STRING'},
            },
            'required': <String>['narrative'],
          },
          'temperature': 0.7,
          'maxOutputTokens': 300,
        },
      };

  static const String _systemInstruction =
      'You write one short paragraph (2-3 sentences) introducing a walking '
      'course in a Busan alley village. Write ONLY in the language given by '
      'the "language" field: ko=Korean, zh-Hans=Simplified Chinese, '
      'zh-Hant=Traditional Chinese (Taiwan vocabulary, not converted '
      'Simplified), en=English. Do not invent place names, opening hours, '
      'prices, or facts not present in the input. Do not give directions. '
      'Return JSON with a single key "narrative".';

  /// 프롬프트. 테스트에서 내용을 검사할 수 있도록 공개한다.
  static String buildPrompt(LlmPromptPayload payload) =>
      const JsonEncoder.withIndent('  ').convert(payload.toJson());

  LlmResult _interpret(int statusCode, String body) {
    if (statusCode == 429) {
      // 응답 본문의 QuotaFailure/RetryInfo를 뽑아 실측 가능한 메시지로 만든다.
      // 실측(2026-08-17): quotaId=GenerateRequestsPerMinutePerProjectPerModel-FreeTier,
      // quotaValue=15, retryDelay=17s
      return LlmFailure(
        LlmFailureKind.quotaExceeded,
        '쿼터 소진 (429) ${describeQuotaFailure(body)}',
      );
    }
    if (statusCode == 401 || statusCode == 403) {
      return LlmFailure(
        LlmFailureKind.auth,
        '인증 실패 ($statusCode): ${_head(body)}',
      );
    }
    if (statusCode < 200 || statusCode >= 300) {
      return LlmFailure(
        LlmFailureKind.unknown,
        'HTTP $statusCode: ${_head(body)}',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException catch (e) {
      return LlmFailure(
        LlmFailureKind.malformedResponse,
        'JSON 아님: ${e.message}',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      return const LlmFailure(
        LlmFailureKind.malformedResponse,
        '최상위가 객체가 아닙니다',
      );
    }

    final String? text = _extractText(decoded);
    if (text == null || text.trim().isEmpty) {
      return LlmFailure(
        LlmFailureKind.emptyResponse,
        '응답이 비었습니다 (안전 필터 가능): ${_head(body)}',
      );
    }

    // 모델이 JSON을 문자열로 감싸 주므로 한 겹 더 푼다.
    final Object? inner;
    try {
      inner = jsonDecode(text);
    } on FormatException {
      // 스키마를 강제했지만 평문이 올 수도 있다 — 그대로 쓴다.
      return LlmSuccess(text.trim());
    }
    if (inner is Map<String, dynamic> && inner['narrative'] is String) {
      final String narrative = (inner['narrative'] as String).trim();
      if (narrative.isEmpty) {
        return const LlmFailure(
          LlmFailureKind.emptyResponse,
          'narrative가 비었습니다',
        );
      }
      return LlmSuccess(narrative);
    }
    return LlmFailure(
      LlmFailureKind.malformedResponse,
      'narrative 키를 찾지 못했습니다: ${_head(text)}',
    );
  }

  static String? _extractText(Map<String, dynamic> json) {
    final Object? candidates = json['candidates'];
    if (candidates is! List<dynamic> || candidates.isEmpty) {
      return null;
    }
    final Object? first = candidates.first;
    if (first is! Map<String, dynamic>) {
      return null;
    }
    final Object? content = first['content'];
    if (content is! Map<String, dynamic>) {
      return null;
    }
    final Object? parts = content['parts'];
    if (parts is! List<dynamic>) {
      return null;
    }
    final StringBuffer out = StringBuffer();
    for (final Object? part in parts) {
      if (part is Map<String, dynamic> && part['text'] is String) {
        out.write(part['text'] as String);
      }
    }
    final String text = out.toString();
    return text.isEmpty ? null : text;
  }

  /// 429 본문에서 어떤 한도에 걸렸는지·언제 다시 되는지 뽑아낸다.
  ///
  /// 무료 티어는 RPM과 RPD가 따로 있고 메시지만으로는 구분되지 않는다.
  /// `quotaId`·`quotaValue`·`retryDelay`가 그 답을 준다.
  static String describeQuotaFailure(String body) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return _head(body);
      }
      final Object? error = decoded['error'];
      if (error is! Map<String, dynamic>) {
        return _head(body);
      }
      final Object? details = error['details'];
      String? quotaId;
      String? quotaValue;
      String? retryDelay;
      if (details is List<dynamic>) {
        for (final Object? detail in details) {
          if (detail is! Map<String, dynamic>) {
            continue;
          }
          final String type = detail['@type']?.toString() ?? '';
          if (type.contains('QuotaFailure')) {
            final Object? violations = detail['violations'];
            if (violations is List<dynamic> && violations.isNotEmpty) {
              final Object? first = violations.first;
              if (first is Map<String, dynamic>) {
                quotaId = first['quotaId']?.toString();
                quotaValue = first['quotaValue']?.toString();
              }
            }
          } else if (type.contains('RetryInfo')) {
            retryDelay = detail['retryDelay']?.toString();
          }
        }
      }
      final List<String> parts = <String>[
        if (quotaId != null) 'quotaId=$quotaId',
        if (quotaValue != null) 'limit=$quotaValue',
        if (retryDelay != null) 'retryAfter=$retryDelay',
      ];
      return parts.isEmpty ? _head(body) : parts.join(' ');
    } on FormatException {
      return _head(body);
    }
  }

  static String _head(String s) {
    final String flat = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 160 ? flat : '${flat.substring(0, 160)}…';
  }
}
