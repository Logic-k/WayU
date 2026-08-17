/// LLM 호출 결과. 실패도 값으로 표현한다 — 예외로 흐름을 끊지 않는다.
///
/// 규칙 9(LLM 쿼터 소진 폴백): 어떤 실패든 호출자가 규칙 기반 결과로 완결할 수
/// 있어야 하므로, 실패 종류를 구분해 돌려준다.
sealed class LlmResult {
  const LlmResult();
}

class LlmSuccess extends LlmResult {
  const LlmSuccess(this.text);

  final String text;
}

class LlmFailure extends LlmResult {
  const LlmFailure(this.kind, this.message);

  final LlmFailureKind kind;
  final String message;

  @override
  String toString() => 'LlmFailure(${kind.name}): $message';
}

enum LlmFailureKind {
  /// 키가 없다 — 앱은 그냥 규칙 기반으로 간다
  noApiKey,

  /// 네트워크 없음 (오프라인)
  offline,

  /// 일일/분당 쿼터 소진 (HTTP 429)
  quotaExceeded,

  /// 인증 실패 (HTTP 401/403)
  auth,

  /// 응답이 기대 형식(JSON)이 아니다
  malformedResponse,

  /// 안전 필터 등으로 응답이 비었다
  emptyResponse,

  /// 그 외
  unknown,
}

/// 코스 설명문 보강기.
///
/// **규칙 4(LLM 프라이버시)**: 구현체는 [LlmPromptPayload]에 담긴 값만 전송할 수
/// 있다. 좌표·기기 식별자·체크인 이력은 이 타입에 애초에 담기지 않는다.
abstract class LlmClient {
  /// 설명문을 만든다. 실패하면 [LlmFailure]를 값으로 돌려준다(throw 금지).
  Future<LlmResult> describeCourse(LlmPromptPayload payload);

  /// 사람이 읽을 모델 식별자 (검증 기록용).
  String get modelId;
}

/// LLM에 보내는 **전부**. 이 클래스에 없는 것은 나갈 수 없다.
///
/// 규칙 4 이행의 핵심 장치 — 필드를 늘릴 때마다 프라이버시 판단이 강제된다.
class LlmPromptPayload {
  const LlmPromptPayload({
    required this.languageTag,
    required this.regionName,
    required this.durationBucket,
    required this.mobility,
    required this.interests,
    required this.stopNames,
    required this.walkingMinutesBucket,
    this.visitorProfileHint,
  });

  /// `ko` / `zh-Hans` / `zh-Hant` / `en`
  final String languageTag;

  /// 지역 이름 (공개 정보)
  final String regionName;

  /// `short` / `medium` / `long` — **분 단위 원값을 보내지 않는다**
  final String durationBucket;

  /// `anyStairs` / `avoidStairs` / `wheelchair`
  final String mobility;

  final List<String> interests;

  /// 방문 순서의 지점 이름들 (공개 정보). **좌표는 포함하지 않는다.**
  final List<String> stopNames;

  /// `short` / `medium` / `long`
  final String walkingMinutesBucket;

  /// 관광실태조사에서 파생한 한 줄 힌트 (예: `twenties/entertainment`).
  /// 개인 데이터가 아니라 지역 통계다.
  final String? visitorProfileHint;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'language': languageTag,
    'region': regionName,
    'duration': durationBucket,
    'mobility': mobility,
    'interests': interests,
    'stops': stopNames,
    'walking': walkingMinutesBucket,
    if (visitorProfileHint != null) 'visitorProfile': visitorProfileHint,
  };

  /// 프라이버시 자체 점검 — 페이로드에 금지 항목이 섞였는지 본다.
  ///
  /// 값 기반 검사라 완벽하지는 않지만, 좌표를 문자열로 흘려보내는 실수를 잡는다.
  List<String> privacyViolations() {
    final List<String> problems = <String>[];
    final String blob = toJson().toString();

    // 위경도로 보이는 숫자 (부산 범위)
    if (RegExp(r'\b3[45]\.\d{3,}').hasMatch(blob)) {
      problems.add('위도로 보이는 값이 포함되어 있습니다');
    }
    if (RegExp(r'\b12[89]\.\d{3,}').hasMatch(blob)) {
      problems.add('경도로 보이는 값이 포함되어 있습니다');
    }
    // 분 단위 원값을 그대로 보낸 흔적
    if (!const <String>{
      'short',
      'medium',
      'long',
    }.contains(durationBucket)) {
      problems.add('durationBucket이 구간값이 아닙니다: $durationBucket');
    }
    if (!const <String>{
      'short',
      'medium',
      'long',
    }.contains(walkingMinutesBucket)) {
      problems.add('walkingMinutesBucket이 구간값이 아닙니다');
    }
    return problems;
  }
}

/// 키가 없거나 LLM을 끈 상태. 항상 실패를 돌려주며 앱은 규칙 기반으로 완결된다.
class DisabledLlmClient implements LlmClient {
  const DisabledLlmClient();

  @override
  String get modelId => 'disabled';

  @override
  Future<LlmResult> describeCourse(LlmPromptPayload payload) async =>
      const LlmFailure(LlmFailureKind.noApiKey, 'LLM이 설정되지 않았습니다');
}
