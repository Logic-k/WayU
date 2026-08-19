import 'package:wayu/domain/planner/planner_request.dart';

/// 부산관광공사 관광객 페르소나 한 유형.
///
/// 출처: **부산관광공사** 「부산방문 내국인 관광객 페르소나 분석」
/// (공공데이터포털 15152102, 이용허락범위 제한 없음, 마케팅전략팀).
/// 원본은 120쪽 PDF 보고서라 수치를 옮겨 적고 근거 쪽을 에셋에 남겼다.
///
/// **순수 Dart다**(Flutter 임포트 금지).
///
/// **왜 이 데이터가 타깃을 정하는가**: 보고서는 관광객을 9개 유형으로 나누고
/// 유형별 대중교통 이용률을 준다. `MZ뚜벅이족`이 26.7%로 1위이고 방문 관광지 수도
/// 가장 많다. 반대로 `트레킹족`은 5.4%로 최저다(자동차 위주). 골목을 걸어서 도는
/// 우리 앱이 누구를 위한 것인지가 추측이 아니라 공공데이터로 정해진다.
class Persona {
  const Persona({
    required this.id,
    required this.name,
    required this.distance,
    required this.count,
    required this.transitShare,
    required this.femaleShare,
    required this.walkFriendly,
    required this.traits,
    required this.interestWeights,
  });

  factory Persona.fromJson(Map<String, dynamic> json) => Persona(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    distance: json['distance'] as String? ?? '',
    count: (json['count'] as num?)?.toInt() ?? 0,
    transitShare: (json['transitShare'] as num?)?.toDouble() ?? 0,
    femaleShare: (json['femaleShare'] as num?)?.toDouble() ?? 0,
    walkFriendly: json['walkFriendly'] == true,
    traits: ((json['traits'] as List<dynamic>?) ?? const <dynamic>[])
        .map((dynamic e) => '$e')
        .toList(growable: false),
    interestWeights:
        ((json['interestWeights'] as Map<String, dynamic>?) ??
                const <String, dynamic>{})
            .map(
              (String k, dynamic v) =>
                  MapEntry<String, double>(k, (v as num?)?.toDouble() ?? 0),
            ),
  );

  final String id;
  final String name;

  /// `근거리` / `원거리`.
  final String distance;

  /// 해당 유형 관광객 수(명).
  final int count;

  /// 대중교통을 통한 부산 유입 비중(%). 보고서 67쪽.
  final double transitShare;

  /// 여성 비중(%). 보고서 17쪽.
  final double femaleShare;

  /// 도보·대중교통 기반 여행에 맞는 유형인가.
  ///
  /// 전체 평균 대중교통 이용률(14.1%)을 넘는 유형을 그렇게 본다.
  /// 자동차로 움직이는 유형에게 골목 도보 코스를 권하는 것은 맞지 않는다.
  final bool walkFriendly;

  final List<String> traits;

  /// 관심사 id → 가중치(0~1).
  final Map<String, double> interestWeights;

  double weightFor(Interest interest) => interestWeights[interest.name] ?? 0.5;
}

/// 번들된 페르소나 전체.
class Personas {
  const Personas({
    required this.source,
    required this.sourceName,
    required this.provider,
    required this.baseTotal,
    required this.classifiedTotal,
    required this.transitShareAll,
    required this.items,
  });

  factory Personas.fromJson(Map<String, dynamic> json) => Personas(
    source: json['source'] as String? ?? '',
    sourceName: json['sourceName'] as String? ?? '',
    provider: json['provider'] as String? ?? '',
    baseTotal: (json['baseTotal'] as num?)?.toInt() ?? 0,
    classifiedTotal: (json['classifiedTotal'] as num?)?.toInt() ?? 0,
    transitShareAll: (json['transitShareAll'] as num?)?.toDouble() ?? 0,
    items: ((json['personas'] as List<dynamic>?) ?? const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .map(Persona.fromJson)
        .toList(growable: false),
  );

  static const Personas empty = Personas(
    source: '',
    sourceName: '',
    provider: '',
    baseTotal: 0,
    classifiedTotal: 0,
    transitShareAll: 0,
    items: <Persona>[],
  );

  final String source;
  final String sourceName;

  /// 제공기관 — `부산관광공사`.
  final String provider;

  /// 분석 모집단(명).
  final int baseTotal;

  /// 9개 유형에 실제로 분류된 인원(명).
  ///
  /// **[baseTotal]보다 작다.** 보고서가 전원을 유형에 넣지 않았다(약 6.4% 미분류).
  /// 둘을 같다고 적으면 데이터를 왜곡하는 것이 된다.
  final int classifiedTotal;

  /// 전체 평균 대중교통 이용률(%).
  final double transitShareAll;

  final List<Persona> items;

  Persona? byId(String id) {
    for (final Persona p in items) {
      if (p.id == id) {
        return p;
      }
    }
    return null;
  }

  /// 도보·대중교통 기반 여행에 맞는 유형. 대중교통 이용률 높은 순.
  List<Persona> get walkFriendly {
    final List<Persona> out =
        items.where((Persona p) => p.walkFriendly).toList();
    out.sort(
      (Persona a, Persona b) => b.transitShare.compareTo(a.transitShare),
    );
    return List<Persona>.unmodifiable(out);
  }

  /// 대중교통 이용률이 가장 높은 유형 — 우리 1차 타깃.
  Persona? get primaryTarget =>
      walkFriendly.isEmpty ? null : walkFriendly.first;

  /// 사용자가 고른 관심사에 가장 잘 맞는 유형.
  ///
  /// 유형을 고르게 하지 않고 **조건 입력에서 추정한다** — 사용자에게 "당신은 어떤
  /// 관광객입니까"를 묻는 것은 실례이기도 하고, 답이 정확하지도 않다.
  /// 후보는 도보 친화 유형으로 한정한다.
  Persona? match(Set<Interest> interests) {
    final List<Persona> pool = walkFriendly.isEmpty ? items : walkFriendly;
    if (pool.isEmpty) {
      return null;
    }
    if (interests.isEmpty) {
      return pool.first;
    }
    Persona best = pool.first;
    double bestScore = -1;
    for (final Persona p in pool) {
      double s = 0;
      for (final Interest i in interests) {
        s += p.weightFor(i);
      }
      // 같은 점수면 규모가 큰 유형을 고른다.
      if (s > bestScore || (s == bestScore && p.count > best.count)) {
        best = p;
        bestScore = s;
      }
    }
    return best;
  }
}
