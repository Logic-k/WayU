/// 관광실태조사에서 파생한 지역 방문 성향.
///
/// 출처: 부산광역시_관광실태조사 통계정보(15056572) `getVisitorStatInfo2` 실호출.
/// 갱신주기가 연 1회라 `assets/planner/visitor_stats.json`으로 번들해 오프라인에서 쓴다.
///
/// **이 데이터가 플래너 가중치의 근거다** — "공공데이터가 기능의 엔진"이라는
/// 주장을 숫자로 받치는 부분. 두 마을의 성향이 실제로 다르다:
/// 흰여울은 20대·요식유흥 중심, 감천은 40대·유통(기념품) 중심.
class VisitorProfile {
  const VisitorProfile({
    required this.regionId,
    required this.spot,
    required this.byAge,
    required this.bySpend,
  });

  final String regionId;

  /// 통계상의 관광지명 (우리 regionId와 다를 수 있어 그대로 보관).
  final String spot;

  /// 연령대 → 방문객 수
  final Map<String, int> byAge;

  /// 소비 카테고리 → 금액(원)
  final Map<String, int> bySpend;

  int get totalVisitors => byAge.values.fold(0, (int a, int b) => a + b);

  int get totalSpend => bySpend.values.fold(0, (int a, int b) => a + b);

  /// 방문객이 가장 많은 연령대.
  String? get topAgeGroup => _argMax(byAge);

  /// 소비가 가장 큰 카테고리.
  String? get topSpendCategory => _argMax(bySpend);

  /// 젊은층(10~30대) 비중 0~1.
  double get youthShare {
    final int total = totalVisitors;
    if (total == 0) {
      return 0;
    }
    final int youth =
        (byAge['teens'] ?? 0) +
        (byAge['twenties'] ?? 0) +
        (byAge['thirties'] ?? 0);
    return youth / total;
  }

  /// 해당 소비 카테고리가 전체 소비에서 차지하는 비중 0~1.
  double spendShare(String category) {
    final int total = totalSpend;
    if (total == 0) {
      return 0;
    }
    return (bySpend[category] ?? 0) / total;
  }

  static VisitorProfile fromJson(String regionId, Map<String, dynamic> json) =>
      VisitorProfile(
        regionId: regionId,
        spot: json['spot'] is String ? json['spot'] as String : regionId,
        byAge: _intMap(json['byAge']),
        bySpend: _intMap(json['bySpend']),
      );

  static Map<String, int> _intMap(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return const <String, int>{};
    }
    final Map<String, int> out = <String, int>{};
    raw.forEach((String key, dynamic value) {
      if (value is int) {
        out[key] = value;
      } else if (value is String) {
        final int? parsed = int.tryParse(value);
        if (parsed != null) {
          out[key] = parsed;
        }
      }
    });
    return out;
  }

  static String? _argMax(Map<String, int> m) {
    if (m.isEmpty) {
      return null;
    }
    String best = m.keys.first;
    for (final MapEntry<String, int> e in m.entries) {
      if (e.value > (m[best] ?? 0)) {
        best = e.key;
      }
    }
    return best;
  }

  @override
  String toString() =>
      'VisitorProfile($regionId, $totalVisitors명, top=$topAgeGroup/$topSpendCategory)';
}

/// 지역별 프로필 묶음.
class VisitorStats {
  const VisitorStats({required this.source, required this.byRegion});

  /// 출처 식별자 (앱 내 표기·pitch에 사용).
  final String source;

  final Map<String, VisitorProfile> byRegion;

  VisitorProfile? forRegion(String regionId) => byRegion[regionId];

  static VisitorStats fromJson(Map<String, dynamic> json) {
    final Object? regions = json['regions'];
    final Map<String, VisitorProfile> out = <String, VisitorProfile>{};
    if (regions is Map<String, dynamic>) {
      regions.forEach((String regionId, dynamic value) {
        if (value is Map<String, dynamic>) {
          out[regionId] = VisitorProfile.fromJson(regionId, value);
        }
      });
    }
    return VisitorStats(
      source: json['source'] is String
          ? json['source'] as String
          : 'busan-tourstat:15056572',
      byRegion: out,
    );
  }

  static const VisitorStats empty = VisitorStats(
    source: 'busan-tourstat:15056572',
    byRegion: <String, VisitorProfile>{},
  );
}
