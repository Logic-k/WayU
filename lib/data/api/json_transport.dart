import 'dart:convert';
import 'dart:io';

import 'package:wayu/data/api/api_exception.dart';

/// GET 한 번 = 문자열 하나. 이 추상화 하나면 mock/live를 갈아끼울 수 있다.
///
/// `http` 패키지를 쓰지 않고 dart:io로 처리한다 — GET 몇 개를 위해 의존성을
/// 늘리지 않는다는 판단(규칙 1). 웹은 타깃이 아니다.
abstract class JsonTransport {
  Future<String> get(Uri uri);
}

class HttpJsonTransport implements JsonTransport {
  HttpJsonTransport({Duration timeout = const Duration(seconds: 20)})
    : _timeout = timeout;

  final Duration _timeout;

  @override
  Future<String> get(Uri uri) async {
    final HttpClient client = HttpClient()..connectionTimeout = _timeout;
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final HttpClientResponse response = await request.close().timeout(
        _timeout,
      );
      final String body = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join();
      // 포털은 오류도 200으로 주는 경우가 있어 상태코드만으로 판단하지 않는다.
      if (response.statusCode >= 500) {
        throw ApiException(
          kind: ApiErrorKind.serverTimeout,
          message: 'HTTP ${response.statusCode}',
          endpoint: uri.path,
        );
      }
      return body;
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(
        kind: ApiErrorKind.network,
        message: '$error',
        endpoint: uri.path,
      );
    } finally {
      client.close(force: true);
    }
  }
}

/// 미리 준비한 응답을 돌려준다. 테스트와 `DataSourceMode.mock`에서 사용.
///
/// 키는 "오퍼레이션 이름 + 식별자" 같은 부분 문자열이면 되고, 요청 URL에
/// 그 문자열이 들어 있으면 매칭한다 — 쿼리 순서에 의존하지 않는다.
class FixtureTransport implements JsonTransport {
  FixtureTransport(this._responses);

  final Map<String, String> _responses;
  final List<Uri> requested = <Uri>[];

  @override
  Future<String> get(Uri uri) async {
    requested.add(uri);
    final String full = uri.toString();
    for (final MapEntry<String, String> entry in _responses.entries) {
      if (full.contains(entry.key)) {
        return entry.value;
      }
    }
    throw ApiException(
      kind: ApiErrorKind.network,
      message: '픽스처에 없는 요청: ${uri.path}?${uri.query.split('&').where((String p) => !p.startsWith('serviceKey')).join('&')}',
      endpoint: uri.path,
    );
  }
}
