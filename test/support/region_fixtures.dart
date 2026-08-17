import 'package:wayu/domain/models/schema_version.dart';

/// 테스트용 최소 유효 지역 JSON 생성기.
///
/// 각 테스트는 이 결과를 복사해 한 필드만 망가뜨린 뒤, validator가 그 필드만
/// 정확히 지적하는지 확인한다.
Map<String, dynamic> validRegionJson() => <String, dynamic>{
  'schemaVersion': kRegionSchemaVersion,
  'id': 'testville',
  'name': _text('테스트마을'),
  'description': _text('설명'),
  'districtName': _text('테스트구'),
  'bounds': <String, dynamic>{
    'minLat': 35.070,
    'minLng': 129.040,
    'maxLat': 35.080,
    'maxLng': 129.050,
  },
  'dataSources': <String>['busan-attraction:15063481'],
  'checkpoints': <Map<String, dynamic>>[
    checkpointJson(id: 'tv-01', lat: 35.0720, lng: 129.0420),
    checkpointJson(id: 'tv-02', lat: 35.0730, lng: 129.0430),
    checkpointJson(id: 'tv-03', lat: 35.0740, lng: 129.0440),
  ],
  'courses': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'tv-course-full',
      'name': _text('전체 코스'),
      'description': _text('전체 설명'),
      'checkpointIds': <String>['tv-01', 'tv-02', 'tv-03'],
      'durationMin': 30,
      'difficulty': 'normal',
    },
  ],
};

Map<String, dynamic> checkpointJson({
  required String id,
  required double lat,
  required double lng,
  String regionId = 'testville',
  int gpsRadiusM = 40,
  int stairs = 0,
  bool steepGrade = false,
  bool wheelchair = true,
}) => <String, dynamic>{
  'id': id,
  'name': _text('지점 $id'),
  'story': _text('이야기 $id'),
  'qrLocationHint': _text('QR 위치 $id'),
  'coord': <String, dynamic>{'lat': lat, 'lng': lng},
  'coordSource': 'survey',
  'checkin': <String, dynamic>{
    'gpsRadiusM': gpsRadiusM,
    'qrPayload': '$kQrPayloadPrefix:$regionId:$id',
  },
  'accessibility': <String, dynamic>{
    'stairs': stairs,
    'steepGrade': steepGrade,
    'wheelchair': wheelchair,
  },
  'crowdHint': <String, dynamic>{
    'peak': '13:00-16:00',
    'source': 'busan-bigdata-portal:floating-population',
  },
  'arStampAsset': 'assets/stamps/$id.png',
  'tags': <String>['view'],
  'sourceRefs': <String, dynamic>{'busanAttractionUcSeq': '1234'},
};

Map<String, dynamic> _text(String base) => <String, dynamic>{
  'ko': base,
  'zh-Hans': '$base-Hans',
  'zh-Hant': '$base-Hant',
  'en': '$base-en',
};

/// 깊은 복사(테스트에서 원본 오염 방지).
Map<String, dynamic> deepCopy(Map<String, dynamic> source) =>
    _copyMap(source);

Map<String, dynamic> _copyMap(Map<String, dynamic> source) {
  final Map<String, dynamic> copy = <String, dynamic>{};
  source.forEach((String key, dynamic value) {
    copy[key] = _copyValue(value);
  });
  return copy;
}

dynamic _copyValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return _copyMap(value);
  }
  if (value is List<dynamic>) {
    return value.map(_copyValue).toList();
  }
  return value;
}
