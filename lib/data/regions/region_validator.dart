import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/locale/localized_text.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/models/schema_version.dart';

enum IssueSeverity { error, warning }

class ValidationIssue {
  const ValidationIssue({
    required this.severity,
    required this.path,
    required this.message,
  });

  const ValidationIssue.error(this.path, this.message)
    : severity = IssueSeverity.error;

  const ValidationIssue.warning(this.path, this.message)
    : severity = IssueSeverity.warning;

  final IssueSeverity severity;

  /// 문제 위치. 예: `huinnyeoul/checkpoints/hy-03/checkin.qrPayload`
  final String path;

  final String message;

  bool get isError => severity == IssueSeverity.error;

  @override
  String toString() =>
      '[${severity == IssueSeverity.error ? 'ERROR' : 'WARN'}] $path — $message';
}

class ValidationResult {
  const ValidationResult(this.issues);

  final List<ValidationIssue> issues;

  List<ValidationIssue> get errors =>
      issues.where((ValidationIssue i) => i.isError).toList(growable: false);

  List<ValidationIssue> get warnings =>
      issues.where((ValidationIssue i) => !i.isError).toList(growable: false);

  bool get isValid => errors.isEmpty;

  @override
  String toString() => issues.isEmpty
      ? 'ValidationResult(문제 없음)'
      : 'ValidationResult(\n  ${issues.join('\n  ')}\n)';
}

/// 지역 데이터 정합성 검증.
///
/// 파싱(Region.fromJson)은 타입이 어긋나도 기본값으로 흡수하고, 실제 판정은
/// 여기서 한 번에 모아 보고한다 — 하나 고칠 때마다 다시 돌리는 낭비를 줄인다.
class RegionValidator {
  const RegionValidator();

  /// 도보 속도 상·하한(km/h). 골목·계단이 많아 느린 쪽을 넉넉히 잡는다.
  static const double _maxWalkKmh = 4.0;
  static const double _minWalkKmh = 1.5;

  /// 체크포인트당 체류 시간(분) 하한·상한.
  static const int _minDwellMin = 1;
  static const int _maxDwellMin = 15;

  /// 인접 체크포인트 간 거리(m). 하한 미만은 좌표 중복, 상한 초과는 동선 오류로 본다.
  /// 400 m 초과는 경고(해안산책로처럼 실제로 긴 구간이 있음), 600 m 초과는 오류.
  static const double _minLegM = 5;
  static const double _warnLegM = 400;
  static const double _maxLegM = 600;

  static final Distance _distance = const Distance();
  static final RegExp _idPattern = RegExp(r'^[a-z][a-z0-9-]{1,31}$');
  static final RegExp _peakPattern = RegExp(
    r'^([01]\d|2[0-3]):[0-5]\d-([01]\d|2[0-3]):[0-5]\d$',
  );

  ValidationResult validate(Region region) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final String root = region.id.isEmpty ? '<no-id>' : region.id;

    _validateRegionHeader(region, root, issues);
    _validateBounds(region, root, issues);
    _validateCheckpoints(region, root, issues);
    _validateCourses(region, root, issues);

    return ValidationResult(List<ValidationIssue>.unmodifiable(issues));
  }

  /// 여러 지역을 함께 검증. 지역 간 id·QR 페이로드 충돌까지 잡는다.
  ValidationResult validateAll(List<Region> regions) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final Map<String, int> regionIdCount = <String, int>{};
    final Map<String, String> qrOwner = <String, String>{};

    for (final Region region in regions) {
      issues.addAll(validate(region).issues);
      regionIdCount.update(
        region.id,
        (int v) => v + 1,
        ifAbsent: () => 1,
      );
      for (final Checkpoint checkpoint in region.checkpoints) {
        final String payload = checkpoint.checkin.qrPayload;
        if (payload.isEmpty) {
          continue;
        }
        final String owner = '${region.id}/${checkpoint.id}';
        final String? previous = qrOwner[payload];
        if (previous != null) {
          issues.add(
            ValidationIssue.error(
              '$owner/checkin.qrPayload',
              'QR 페이로드가 $previous 와 중복됩니다: $payload',
            ),
          );
        } else {
          qrOwner[payload] = owner;
        }
      }
    }

    regionIdCount.forEach((String id, int count) {
      if (count > 1) {
        issues.add(
          ValidationIssue.error('regions/$id', '지역 id가 $count번 중복됩니다'),
        );
      }
    });

    return ValidationResult(List<ValidationIssue>.unmodifiable(issues));
  }

  // -- region -------------------------------------------------------------

  void _validateRegionHeader(
    Region region,
    String root,
    List<ValidationIssue> issues,
  ) {
    if (region.schemaVersion != kRegionSchemaVersion) {
      issues.add(
        ValidationIssue.error(
          '$root/schemaVersion',
          '기대 $kRegionSchemaVersion, 실제 ${region.schemaVersion}',
        ),
      );
    }
    _requireId(region.id, '$root/id', issues);
    _requireComplete(region.name, '$root/name', issues);
    _requireComplete(region.description, '$root/description', issues);
    _requireComplete(region.districtName, '$root/districtName', issues);

    if (region.dataSources.isEmpty) {
      issues.add(
        ValidationIssue.error(
          '$root/dataSources',
          '공공데이터 출처가 비어 있습니다 (심사 핵심 항목)',
        ),
      );
    }
    if (region.checkpoints.isEmpty) {
      issues.add(
        ValidationIssue.error('$root/checkpoints', '체크포인트가 없습니다'),
      );
    }
    if (region.courses.isEmpty) {
      issues.add(ValidationIssue.error('$root/courses', '코스가 없습니다'));
    }
  }

  void _validateBounds(
    Region region,
    String root,
    List<ValidationIssue> issues,
  ) {
    final RegionBounds b = region.bounds;
    final String path = '$root/bounds';

    if (<double>[
      b.minLat,
      b.minLng,
      b.maxLat,
      b.maxLng,
    ].any((double v) => v.isNaN)) {
      issues.add(ValidationIssue.error(path, '경계 좌표에 숫자가 아닌 값이 있습니다'));
      return;
    }
    if (b.minLat >= b.maxLat || b.minLng >= b.maxLng) {
      issues.add(ValidationIssue.error(path, 'min 값이 max 값보다 크거나 같습니다'));
    }
    // 부산 대략 범위. 좌표계 혼동(위경도 뒤바뀜)을 잡기 위한 하한선.
    const double busanMinLat = 34.8;
    const double busanMaxLat = 35.5;
    const double busanMinLng = 128.7;
    const double busanMaxLng = 129.4;
    final bool inBusan =
        b.minLat >= busanMinLat &&
        b.maxLat <= busanMaxLat &&
        b.minLng >= busanMinLng &&
        b.maxLng <= busanMaxLng;
    if (!inBusan) {
      issues.add(
        ValidationIssue.error(
          path,
          '부산 범위를 벗어납니다 (위경도가 뒤바뀌지 않았는지 확인)',
        ),
      );
    }
  }

  // -- checkpoints --------------------------------------------------------

  void _validateCheckpoints(
    Region region,
    String root,
    List<ValidationIssue> issues,
  ) {
    final Set<String> seenIds = <String>{};

    for (final Checkpoint checkpoint in region.checkpoints) {
      final String path = '$root/checkpoints/${checkpoint.id}';

      _requireId(checkpoint.id, '$path/id', issues);
      if (!seenIds.add(checkpoint.id)) {
        issues.add(ValidationIssue.error('$path/id', 'id가 중복됩니다'));
      }

      _requireComplete(checkpoint.name, '$path/name', issues);
      _requireComplete(checkpoint.story, '$path/story', issues);
      _requireComplete(
        checkpoint.qrLocationHint,
        '$path/qrLocationHint',
        issues,
      );

      _validateCoord(region, checkpoint, path, issues);
      _validateCheckin(region, checkpoint, path, issues);
      _validateAccessibility(checkpoint, path, issues);
      _validateCrowdHint(checkpoint, path, issues);

      if (checkpoint.arStampAsset.isEmpty) {
        issues.add(ValidationIssue.error('$path/arStampAsset', '값이 비었습니다'));
      }
      if (checkpoint.tags.isEmpty) {
        issues.add(
          ValidationIssue.warning('$path/tags', '태그가 없어 플래너 가중치를 줄 수 없습니다'),
        );
      }
    }
  }

  void _validateCoord(
    Region region,
    Checkpoint checkpoint,
    String path,
    List<ValidationIssue> issues,
  ) {
    final LatLng coord = checkpoint.coord;
    if (coord.latitude.isNaN || coord.longitude.isNaN) {
      issues.add(ValidationIssue.error('$path/coord', '좌표가 숫자가 아닙니다'));
      return;
    }
    if (!region.bounds.contains(coord)) {
      issues.add(
        ValidationIssue.error(
          '$path/coord',
          '지역 bounds 밖입니다 (${coord.latitude}, ${coord.longitude})',
        ),
      );
    }
    if (!checkpoint.coordSource.isVerified) {
      issues.add(
        ValidationIssue.warning(
          '$path/coordSource',
          '추정 좌표입니다 — 현장 답사 또는 공공데이터로 승격 필요',
        ),
      );
    }
  }

  void _validateCheckin(
    Region region,
    Checkpoint checkpoint,
    String path,
    List<ValidationIssue> issues,
  ) {
    final CheckinSpec checkin = checkpoint.checkin;

    if (checkin.gpsRadiusM < kMinGpsRadiusM ||
        checkin.gpsRadiusM > kMaxGpsRadiusM) {
      issues.add(
        ValidationIssue.error(
          '$path/checkin.gpsRadiusM',
          '${checkin.gpsRadiusM}m 는 허용 범위 '
          '$kMinGpsRadiusM~${kMaxGpsRadiusM}m 를 벗어납니다',
        ),
      );
    }

    // 규칙 5: GPS 단독 판정 금지 → QR 경로가 반드시 있어야 한다.
    final String expected = CheckinSpec.buildQrPayload(
      regionId: region.id,
      checkpointId: checkpoint.id,
    );
    if (checkin.qrPayload.isEmpty) {
      issues.add(
        ValidationIssue.error(
          '$path/checkin.qrPayload',
          'QR 페이로드가 없습니다 (GPS 단독 체크인은 금지)',
        ),
      );
    } else if (checkin.qrPayload != expected) {
      issues.add(
        ValidationIssue.error(
          '$path/checkin.qrPayload',
          '형식이 다릅니다. 기대: $expected, 실제: ${checkin.qrPayload}',
        ),
      );
    }
  }

  void _validateAccessibility(
    Checkpoint checkpoint,
    String path,
    List<ValidationIssue> issues,
  ) {
    final Accessibility a = checkpoint.accessibility;
    if (a.stairs < 0) {
      issues.add(
        ValidationIssue.error('$path/accessibility.stairs', '음수일 수 없습니다'),
      );
    }
    if (a.wheelchair && (a.stairs > 0 || a.steepGrade)) {
      issues.add(
        ValidationIssue.error(
          '$path/accessibility',
          '휠체어 접근 가능인데 계단(${a.stairs})/급경사(${a.steepGrade})가 있습니다',
        ),
      );
    }
  }

  void _validateCrowdHint(
    Checkpoint checkpoint,
    String path,
    List<ValidationIssue> issues,
  ) {
    final CrowdHint hint = checkpoint.crowdHint;
    if (hint.peak.isEmpty) {
      issues.add(ValidationIssue.error('$path/crowdHint.peak', '값이 비었습니다'));
    } else if (!_peakPattern.hasMatch(hint.peak)) {
      issues.add(
        ValidationIssue.error(
          '$path/crowdHint.peak',
          'HH:MM-HH:MM 형식이어야 합니다: ${hint.peak}',
        ),
      );
    }
    if (hint.source.isEmpty) {
      issues.add(ValidationIssue.error('$path/crowdHint.source', '출처가 비었습니다'));
    } else if (!hint.isFromPublicData) {
      issues.add(
        ValidationIssue.warning(
          '$path/crowdHint.source',
          '공공데이터 출처가 아닙니다 (${hint.source}) — 유동인구 데이터로 교체 필요',
        ),
      );
    }
  }

  // -- courses ------------------------------------------------------------

  void _validateCourses(
    Region region,
    String root,
    List<ValidationIssue> issues,
  ) {
    final Set<String> seenIds = <String>{};

    for (final Course course in region.courses) {
      final String path = '$root/courses/${course.id}';

      _requireId(course.id, '$path/id', issues);
      if (!seenIds.add(course.id)) {
        issues.add(ValidationIssue.error('$path/id', 'id가 중복됩니다'));
      }
      _requireComplete(course.name, '$path/name', issues);
      _requireComplete(course.description, '$path/description', issues);

      if (course.checkpointIds.length < 2) {
        issues.add(
          ValidationIssue.error('$path/checkpointIds', '체크포인트가 2개 미만입니다'),
        );
        continue;
      }

      final Set<String> seenInCourse = <String>{};
      bool referencesOk = true;
      for (final String id in course.checkpointIds) {
        if (region.checkpointById(id) == null) {
          issues.add(
            ValidationIssue.error(
              '$path/checkpointIds',
              '존재하지 않는 체크포인트를 참조합니다: $id',
            ),
          );
          referencesOk = false;
        }
        if (!seenInCourse.add(id)) {
          issues.add(
            ValidationIssue.error('$path/checkpointIds', '같은 체크포인트가 반복됩니다: $id'),
          );
        }
      }
      if (!referencesOk) {
        continue;
      }

      _validateCourseGeometry(region, course, path, issues);
    }
  }

  void _validateCourseGeometry(
    Region region,
    Course course,
    String path,
    List<ValidationIssue> issues,
  ) {
    final List<Checkpoint> stops = region.checkpointsForCourse(course);
    double totalM = 0;

    for (int i = 0; i < stops.length - 1; i++) {
      final Checkpoint from = stops[i];
      final Checkpoint to = stops[i + 1];
      if (from.coord.latitude.isNaN || to.coord.latitude.isNaN) {
        return;
      }
      final double legM = _distance.as(LengthUnit.Meter, from.coord, to.coord);
      totalM += legM;

      final String legPath = '$path/leg/${from.id}→${to.id}';
      if (legM < _minLegM) {
        issues.add(
          ValidationIssue.error(
            legPath,
            '${legM.toStringAsFixed(1)}m — 좌표가 사실상 같습니다',
          ),
        );
      } else if (legM > _maxLegM) {
        issues.add(
          ValidationIssue.error(
            legPath,
            '${legM.toStringAsFixed(0)}m — ${_maxLegM.toStringAsFixed(0)}m 를 초과합니다 (동선 오류 의심)',
          ),
        );
      } else if (legM > _warnLegM) {
        issues.add(
          ValidationIssue.warning(
            legPath,
            '${legM.toStringAsFixed(0)}m — 긴 구간입니다 (대중교통·안내 문구 확인)',
          ),
        );
      }
    }

    if (course.durationMin <= 0) {
      issues.add(ValidationIssue.error('$path/durationMin', '0 이하일 수 없습니다'));
      return;
    }

    final double totalKm = totalM / 1000;
    final int stopCount = stops.length;
    final double floorMin =
        totalKm / _maxWalkKmh * 60 + stopCount * _minDwellMin;
    final double ceilMin = totalKm / _minWalkKmh * 60 + stopCount * _maxDwellMin;

    if (course.durationMin < floorMin) {
      issues.add(
        ValidationIssue.error(
          '$path/durationMin',
          '${course.durationMin}분은 최소 소요 ${floorMin.toStringAsFixed(0)}분보다 짧습니다 '
          '(총 ${totalM.toStringAsFixed(0)}m, $stopCount곳)',
        ),
      );
    } else if (course.durationMin > ceilMin) {
      issues.add(
        ValidationIssue.error(
          '$path/durationMin',
          '${course.durationMin}분은 최대 소요 ${ceilMin.toStringAsFixed(0)}분을 넘습니다 '
          '(총 ${totalM.toStringAsFixed(0)}m, $stopCount곳)',
        ),
      );
    }

    // 난이도와 접근성의 정합성: easy 코스에 급경사·다계단이 섞이면 잡는다.
    if (course.difficulty == CourseDifficulty.easy) {
      for (final Checkpoint stop in stops) {
        if (stop.accessibility.steepGrade || stop.accessibility.stairs > 60) {
          issues.add(
            ValidationIssue.warning(
              '$path/difficulty',
              'easy 코스에 급경사/계단 많은 지점이 포함됩니다: ${stop.id}',
            ),
          );
        }
      }
    }
  }

  // -- helpers ------------------------------------------------------------

  void _requireId(String id, String path, List<ValidationIssue> issues) {
    if (id.isEmpty) {
      issues.add(ValidationIssue.error(path, 'id가 비었습니다'));
    } else if (!_idPattern.hasMatch(id)) {
      issues.add(
        ValidationIssue.error(
          path,
          'id는 소문자·숫자·하이픈 2~32자여야 합니다: $id',
        ),
      );
    }
  }

  void _requireComplete(
    LocalizedText text,
    String path,
    List<ValidationIssue> issues,
  ) {
    final List<AppLocale> missing = text.missingLocales;
    if (missing.isEmpty) {
      return;
    }
    issues.add(
      ValidationIssue.error(
        path,
        '로케일 누락: ${missing.map((AppLocale l) => l.jsonKey).join(', ')}',
      ),
    );
  }
}
