import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/locale/localized_text.dart';
import 'package:wayu/domain/models/schema_version.dart';

/// JSON 파싱 실패를 한 지점에서 보고하기 위한 예외.
class RegionParseException implements Exception {
  const RegionParseException(this.message);

  final String message;

  @override
  String toString() => 'RegionParseException: $message';
}

/// 좌표 출처. 시드는 estimate로 시작해 검증 후 승격한다.
/// (docs/known-unknowns.md ⑤ 시드 좌표 검증 방법)
enum CoordSource {
  estimate,
  busanAttractionApi,
  tourApi,
  survey;

  String get jsonKey => switch (this) {
    CoordSource.estimate => 'estimate',
    CoordSource.busanAttractionApi => 'busan-attraction-api',
    CoordSource.tourApi => 'tourapi',
    CoordSource.survey => 'survey',
  };

  /// 현장 답사나 공식 API로 확인된 좌표인지.
  bool get isVerified => this != CoordSource.estimate;

  static CoordSource fromJson(Object? value) {
    for (final CoordSource source in CoordSource.values) {
      if (source.jsonKey == value) {
        return source;
      }
    }
    return CoordSource.estimate;
  }
}

enum CourseDifficulty {
  easy,
  normal,
  hard;

  String get jsonKey => name;

  static CourseDifficulty fromJson(Object? value) {
    for (final CourseDifficulty difficulty in CourseDifficulty.values) {
      if (difficulty.jsonKey == value) {
        return difficulty;
      }
    }
    return CourseDifficulty.normal;
  }
}

/// 지역 경계. 시드 좌표가 이 안에 있는지 테스트로 검증한다.
class RegionBounds {
  const RegionBounds({
    required this.minLat,
    required this.minLng,
    required this.maxLat,
    required this.maxLng,
  });

  final double minLat;
  final double minLng;
  final double maxLat;
  final double maxLng;

  bool contains(LatLng point) =>
      point.latitude >= minLat &&
      point.latitude <= maxLat &&
      point.longitude >= minLng &&
      point.longitude <= maxLng;

  LatLng get center =>
      LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2);

  /// M3에서 PMTiles 추출 bbox로 그대로 사용한다(minLon,minLat,maxLon,maxLat).
  String toPmTilesBbox() => '$minLng,$minLat,$maxLng,$maxLat';

  static RegionBounds fromJson(Map<String, dynamic> json) => RegionBounds(
    minLat: _readDouble(json, 'minLat'),
    minLng: _readDouble(json, 'minLng'),
    maxLat: _readDouble(json, 'maxLat'),
    maxLng: _readDouble(json, 'maxLng'),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'minLat': minLat,
    'minLng': minLng,
    'maxLat': maxLat,
    'maxLng': maxLng,
  };

  @override
  bool operator ==(Object other) =>
      other is RegionBounds &&
      other.minLat == minLat &&
      other.minLng == minLng &&
      other.maxLat == maxLat &&
      other.maxLng == maxLng;

  @override
  int get hashCode => Object.hash(minLat, minLng, maxLat, maxLng);
}

/// 체크인 규칙. 규칙 5: GPS 단독 판정 금지 → qrPayload는 항상 존재해야 한다.
class CheckinSpec {
  const CheckinSpec({required this.gpsRadiusM, required this.qrPayload});

  /// 체크포인트별 가변 반경(골목 폭·GPS 수신 상태에 따라 다름).
  final int gpsRadiusM;

  /// `wayu:v1:<regionId>:<checkpointId>`
  final String qrPayload;

  static CheckinSpec fromJson(Map<String, dynamic> json) => CheckinSpec(
    gpsRadiusM: _readInt(json, 'gpsRadiusM'),
    qrPayload: _readString(json, 'qrPayload'),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'gpsRadiusM': gpsRadiusM,
    'qrPayload': qrPayload,
  };

  static String buildQrPayload({
    required String regionId,
    required String checkpointId,
  }) => '$kQrPayloadPrefix:$regionId:$checkpointId';

  @override
  bool operator ==(Object other) =>
      other is CheckinSpec &&
      other.gpsRadiusM == gpsRadiusM &&
      other.qrPayload == qrPayload;

  @override
  int get hashCode => Object.hash(gpsRadiusM, qrPayload);
}

/// 접근성 정보. 감천·흰여울은 계단과 급경사가 많아 코스 선택의 핵심 축이다.
class Accessibility {
  const Accessibility({
    required this.stairs,
    required this.steepGrade,
    required this.wheelchair,
  });

  /// 접근 경로의 계단 수(대략). 0이면 계단 없음.
  final int stairs;

  /// 급경사 구간 포함 여부.
  final bool steepGrade;

  /// 휠체어로 접근 가능한지.
  final bool wheelchair;

  bool get isBarrierFree => stairs == 0 && !steepGrade && wheelchair;

  static Accessibility fromJson(Map<String, dynamic> json) => Accessibility(
    stairs: _readInt(json, 'stairs'),
    steepGrade: _readBool(json, 'steepGrade'),
    wheelchair: _readBool(json, 'wheelchair'),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'stairs': stairs,
    'steepGrade': steepGrade,
    'wheelchair': wheelchair,
  };

  @override
  bool operator ==(Object other) =>
      other is Accessibility &&
      other.stairs == stairs &&
      other.steepGrade == steepGrade &&
      other.wheelchair == wheelchair;

  @override
  int get hashCode => Object.hash(stairs, steepGrade, wheelchair);
}

/// 혼잡 힌트. source는 데이터 출처를 반드시 남긴다(심사 항목: 공공데이터 활용).
class CrowdHint {
  const CrowdHint({required this.peak, required this.source});

  /// 예: "13:00-16:00"
  final String peak;

  /// 예: "busan-bigdata-portal:floating-population" / "estimate"
  final String source;

  bool get isFromPublicData =>
      source.isNotEmpty && source != 'estimate' && source != 'unknown';

  static CrowdHint fromJson(Map<String, dynamic> json) => CrowdHint(
    peak: _readString(json, 'peak'),
    source: _readString(json, 'source'),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'peak': peak,
    'source': source,
  };

  @override
  bool operator ==(Object other) =>
      other is CrowdHint && other.peak == peak && other.source == source;

  @override
  int get hashCode => Object.hash(peak, source);
}

/// TourAPI 콘텐츠의 저작권 유형.
///
/// 실측(2026-08-17): 흰여울=Type1, 감천=Type3.
/// **Type3은 "제1유형 + 변경금지"** — overview를 요약·재편집할 수 없다.
/// 시드 보강 도구는 이 값을 보고 자동 요약을 건너뛴다.
enum CopyrightType {
  /// 출처표시 (변경 허용)
  type1,

  /// 제1유형 + 변경금지
  type3;

  String get jsonKey => switch (this) {
    CopyrightType.type1 => 'Type1',
    CopyrightType.type3 => 'Type3',
  };

  /// 요약·재편집이 허용되는가.
  bool get allowsModification => this == CopyrightType.type1;

  static CopyrightType? fromJson(Object? value) {
    for (final CopyrightType type in CopyrightType.values) {
      if (type.jsonKey == value) {
        return type;
      }
    }
    return null;
  }
}

/// 외부 공공데이터 원본 참조. 시드 보강 도구(M2)가 사용한다.
///
/// TourAPI의 contentId는 **로케일마다 다르다** — 실측: 흰여울문화마을이
/// KorService2 2684712 / ChsService2 2949382 / ChtService2 2762965.
/// 그래서 단일 문자열이 아니라 로케일별 맵으로 저장한다. (docs/decisions.md D-10)
class SourceRefs {
  const SourceRefs({
    this.busanAttractionUcSeq,
    this.tourApiContentIds = const <AppLocale, String>{},
    this.copyrightByLocale = const <AppLocale, CopyrightType>{},
  });

  /// 부산명소정보(15063481)의 UC_SEQ. 로케일 무관하게 하나다.
  final String? busanAttractionUcSeq;

  /// 로케일 → TourAPI contentId
  final Map<AppLocale, String> tourApiContentIds;

  /// 로케일 → 저작권 유형. 값이 없으면 API가 저작권을 주지 않은 콘텐츠.
  final Map<AppLocale, CopyrightType> copyrightByLocale;

  bool get isEmpty =>
      (busanAttractionUcSeq == null || busanAttractionUcSeq!.isEmpty) &&
      tourApiContentIds.isEmpty;

  String? tourApiContentIdFor(AppLocale locale) => tourApiContentIds[locale];

  /// 해당 로케일의 원문을 요약해도 되는가.
  ///
  /// 저작권 정보가 없으면 **보수적으로 false** — 모르면 손대지 않는다.
  bool allowsSummaryFor(AppLocale locale) =>
      copyrightByLocale[locale]?.allowsModification ?? false;

  /// 어느 로케일이든 변경금지가 걸려 있으면 true.
  bool get hasRestrictedContent => copyrightByLocale.values.any(
    (CopyrightType t) => !t.allowsModification,
  );

  static SourceRefs fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const SourceRefs();
    }
    final Object? ucSeq = json['busanAttractionUcSeq'];
    return SourceRefs(
      busanAttractionUcSeq: ucSeq is String && ucSeq.isNotEmpty ? ucSeq : null,
      tourApiContentIds: _readContentIds(json['tourApiContentId']),
      copyrightByLocale: _readCopyright(json['cpyrhtDivCd']),
    );
  }

  /// 구 형식(단일 문자열)도 받아들인다 — schemaVersion 2를 유지하기 위한 하위 호환.
  /// 문자열 하나만 온 경우 국문 id로 간주한다.
  static Map<AppLocale, String> _readContentIds(Object? value) {
    if (value is String && value.isNotEmpty) {
      return <AppLocale, String>{AppLocale.ko: value};
    }
    if (value is! Map<String, dynamic>) {
      return const <AppLocale, String>{};
    }
    final Map<AppLocale, String> out = <AppLocale, String>{};
    value.forEach((String key, dynamic raw) {
      final AppLocale? locale = AppLocale.fromJsonKey(key);
      if (locale != null && raw is String && raw.isNotEmpty) {
        out[locale] = raw;
      }
    });
    return out;
  }

  static Map<AppLocale, CopyrightType> _readCopyright(Object? value) {
    if (value is! Map<String, dynamic>) {
      return const <AppLocale, CopyrightType>{};
    }
    final Map<AppLocale, CopyrightType> out = <AppLocale, CopyrightType>{};
    value.forEach((String key, dynamic raw) {
      final AppLocale? locale = AppLocale.fromJsonKey(key);
      final CopyrightType? type = CopyrightType.fromJson(raw);
      if (locale != null && type != null) {
        out[locale] = type;
      }
    });
    return out;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (busanAttractionUcSeq != null)
      'busanAttractionUcSeq': busanAttractionUcSeq,
    if (tourApiContentIds.isNotEmpty)
      'tourApiContentId': <String, dynamic>{
        for (final AppLocale locale in AppLocale.ordered)
          if (tourApiContentIds.containsKey(locale))
            locale.jsonKey: tourApiContentIds[locale],
      },
    if (copyrightByLocale.isNotEmpty)
      'cpyrhtDivCd': <String, dynamic>{
        for (final AppLocale locale in AppLocale.ordered)
          if (copyrightByLocale.containsKey(locale))
            locale.jsonKey: copyrightByLocale[locale]!.jsonKey,
      },
  };

  @override
  bool operator ==(Object other) =>
      other is SourceRefs &&
      other.busanAttractionUcSeq == busanAttractionUcSeq &&
      _mapEquals<String>(other.tourApiContentIds, tourApiContentIds) &&
      _mapEquals<CopyrightType>(other.copyrightByLocale, copyrightByLocale);

  @override
  int get hashCode => Object.hash(
    busanAttractionUcSeq,
    Object.hashAll(
      AppLocale.ordered.map((AppLocale l) => tourApiContentIds[l]),
    ),
    Object.hashAll(
      AppLocale.ordered.map((AppLocale l) => copyrightByLocale[l]),
    ),
  );
}

bool _mapEquals<V>(Map<AppLocale, V> a, Map<AppLocale, V> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final MapEntry<AppLocale, V> entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

class Checkpoint {
  const Checkpoint({
    required this.id,
    required this.name,
    required this.story,
    required this.qrLocationHint,
    required this.coord,
    required this.coordSource,
    required this.checkin,
    required this.accessibility,
    required this.crowdHint,
    required this.arStampAsset,
    required this.tags,
    required this.sourceRefs,
  });

  final String id;
  final LocalizedText name;
  final LocalizedText story;

  /// "QR은 안내소 입구 오른쪽 기둥에 있습니다" 같은 안내(4로케일 필수).
  final LocalizedText qrLocationHint;

  final LatLng coord;
  final CoordSource coordSource;
  final CheckinSpec checkin;
  final Accessibility accessibility;
  final CrowdHint crowdHint;

  /// 라이트 AR 스탬프 이미지 에셋 경로(M4/M6에서 사용).
  final String arStampAsset;

  final List<String> tags;
  final SourceRefs sourceRefs;

  static Checkpoint fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> coordJson = _readMap(json, 'coord');
    return Checkpoint(
      id: _readString(json, 'id'),
      name: LocalizedText.fromJson(_readMap(json, 'name')),
      story: LocalizedText.fromJson(_readMap(json, 'story')),
      qrLocationHint: LocalizedText.fromJson(_readMap(json, 'qrLocationHint')),
      coord: LatLng(_readDouble(coordJson, 'lat'), _readDouble(coordJson, 'lng')),
      coordSource: CoordSource.fromJson(json['coordSource']),
      checkin: CheckinSpec.fromJson(_readMap(json, 'checkin')),
      accessibility: Accessibility.fromJson(_readMap(json, 'accessibility')),
      crowdHint: CrowdHint.fromJson(_readMap(json, 'crowdHint')),
      arStampAsset: _readString(json, 'arStampAsset'),
      tags: _readStringList(json, 'tags'),
      sourceRefs: SourceRefs.fromJson(
        json['sourceRefs'] is Map<String, dynamic>
            ? json['sourceRefs'] as Map<String, dynamic>
            : null,
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name.toJson(),
    'story': story.toJson(),
    'qrLocationHint': qrLocationHint.toJson(),
    'coord': <String, dynamic>{
      'lat': coord.latitude,
      'lng': coord.longitude,
    },
    'coordSource': coordSource.jsonKey,
    'checkin': checkin.toJson(),
    'accessibility': accessibility.toJson(),
    'crowdHint': crowdHint.toJson(),
    'arStampAsset': arStampAsset,
    'tags': tags,
    'sourceRefs': sourceRefs.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is Checkpoint &&
      other.id == id &&
      other.name == name &&
      other.story == story &&
      other.qrLocationHint == qrLocationHint &&
      other.coord == coord &&
      other.coordSource == coordSource &&
      other.checkin == checkin &&
      other.accessibility == accessibility &&
      other.crowdHint == crowdHint &&
      other.arStampAsset == arStampAsset &&
      _listEquals(other.tags, tags) &&
      other.sourceRefs == sourceRefs;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    story,
    qrLocationHint,
    coord,
    coordSource,
    checkin,
    accessibility,
    crowdHint,
    arStampAsset,
    Object.hashAll(tags),
    sourceRefs,
  );

  @override
  String toString() => 'Checkpoint($id)';
}

class Course {
  const Course({
    required this.id,
    required this.name,
    required this.description,
    required this.checkpointIds,
    required this.durationMin,
    required this.difficulty,
  });

  final String id;
  final LocalizedText name;
  final LocalizedText description;

  /// 방문 순서. 지역의 checkpoint id를 참조한다.
  final List<String> checkpointIds;

  final int durationMin;
  final CourseDifficulty difficulty;

  static Course fromJson(Map<String, dynamic> json) => Course(
    id: _readString(json, 'id'),
    name: LocalizedText.fromJson(_readMap(json, 'name')),
    description: LocalizedText.fromJson(_readMap(json, 'description')),
    checkpointIds: _readStringList(json, 'checkpointIds'),
    durationMin: _readInt(json, 'durationMin'),
    difficulty: CourseDifficulty.fromJson(json['difficulty']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name.toJson(),
    'description': description.toJson(),
    'checkpointIds': checkpointIds,
    'durationMin': durationMin,
    'difficulty': difficulty.jsonKey,
  };

  @override
  bool operator ==(Object other) =>
      other is Course &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      _listEquals(other.checkpointIds, checkpointIds) &&
      other.durationMin == durationMin &&
      other.difficulty == difficulty;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    Object.hashAll(checkpointIds),
    durationMin,
    difficulty,
  );

  @override
  String toString() => 'Course($id)';
}

class Region {
  const Region({
    required this.schemaVersion,
    required this.id,
    required this.name,
    required this.description,
    required this.districtName,
    required this.bounds,
    required this.checkpoints,
    required this.courses,
    required this.dataSources,
  });

  final int schemaVersion;
  final String id;
  final LocalizedText name;
  final LocalizedText description;

  /// 자치구(영도구/사하구) 표기 — 4로케일.
  final LocalizedText districtName;

  final RegionBounds bounds;
  final List<Checkpoint> checkpoints;
  final List<Course> courses;

  /// 이 지역 데이터가 어떤 공공데이터에서 왔는지(앱 About·pitch에 표기).
  final List<String> dataSources;

  Checkpoint? checkpointById(String id) {
    for (final Checkpoint checkpoint in checkpoints) {
      if (checkpoint.id == id) {
        return checkpoint;
      }
    }
    return null;
  }

  /// 코스의 체크포인트를 순서대로 해석. 없는 id는 건너뛴다(검증은 validator 담당).
  List<Checkpoint> checkpointsForCourse(Course course) => course.checkpointIds
      .map(checkpointById)
      .whereType<Checkpoint>()
      .toList(growable: false);

  static Region fromJson(Map<String, dynamic> json) {
    final Object? version = json['schemaVersion'];
    if (version is! int) {
      throw const RegionParseException('schemaVersion(정수)이 없습니다');
    }
    if (version != kRegionSchemaVersion) {
      throw RegionParseException(
        'schemaVersion $version 은(는) 지원하지 않습니다 '
        '(앱이 기대하는 버전: $kRegionSchemaVersion)',
      );
    }
    return Region(
      schemaVersion: version,
      id: _readString(json, 'id'),
      name: LocalizedText.fromJson(_readMap(json, 'name')),
      description: LocalizedText.fromJson(_readMap(json, 'description')),
      districtName: LocalizedText.fromJson(_readMap(json, 'districtName')),
      bounds: RegionBounds.fromJson(_readMap(json, 'bounds')),
      checkpoints: _readObjectList(json, 'checkpoints')
          .map(Checkpoint.fromJson)
          .toList(growable: false),
      courses: _readObjectList(json, 'courses')
          .map(Course.fromJson)
          .toList(growable: false),
      dataSources: _readStringList(json, 'dataSources'),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'schemaVersion': schemaVersion,
    'id': id,
    'name': name.toJson(),
    'description': description.toJson(),
    'districtName': districtName.toJson(),
    'bounds': bounds.toJson(),
    'checkpoints': checkpoints
        .map((Checkpoint c) => c.toJson())
        .toList(growable: false),
    'courses': courses.map((Course c) => c.toJson()).toList(growable: false),
    'dataSources': dataSources,
  };

  @override
  String toString() =>
      'Region($id, checkpoints: ${checkpoints.length}, courses: ${courses.length})';
}

// ---------------------------------------------------------------------------
// JSON 읽기 헬퍼: 타입이 어긋나면 기본값으로 내려 파싱 자체는 실패하지 않게 하고,
// 실제 판정은 RegionValidator가 한 번에 모아서 보고한다.
// ---------------------------------------------------------------------------

String _readString(Map<String, dynamic> json, String key) {
  final Object? value = json[key];
  return value is String ? value : '';
}

int _readInt(Map<String, dynamic> json, String key) {
  final Object? value = json[key];
  if (value is int) {
    return value;
  }
  if (value is double) {
    return value.round();
  }
  return 0;
}

double _readDouble(Map<String, dynamic> json, String key) {
  final Object? value = json[key];
  if (value is num) {
    return value.toDouble();
  }
  return double.nan;
}

bool _readBool(Map<String, dynamic> json, String key) => json[key] == true;

Map<String, dynamic> _readMap(Map<String, dynamic> json, String key) {
  final Object? value = json[key];
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

List<String> _readStringList(Map<String, dynamic> json, String key) {
  final Object? value = json[key];
  if (value is! List<dynamic>) {
    return const <String>[];
  }
  return value.whereType<String>().toList(growable: false);
}

List<Map<String, dynamic>> _readObjectList(
  Map<String, dynamic> json,
  String key,
) {
  final Object? value = json[key];
  if (value is! List<dynamic>) {
    return const <Map<String, dynamic>>[];
  }
  return value.whereType<Map<String, dynamic>>().toList(growable: false);
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
