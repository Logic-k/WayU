import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:wayu/data/regions/region_validator.dart';
import 'package:wayu/domain/models/region.dart';

/// 번들에 포함된 지역 파일 목록.
///
/// AssetManifest를 훑는 대신 명시 목록을 쓴다 — 어떤 지역이 출품 대상인지
/// 코드에서 바로 읽히고, 실수로 임시 파일이 섞여 들어가지 않는다.
const List<String> kBundledRegionAssets = <String>[
  'assets/regions/huinnyeoul.json',
  'assets/regions/gamcheon.json',
];

class RegionLoadException implements Exception {
  const RegionLoadException(this.assetPath, this.message);

  final String assetPath;
  final String message;

  @override
  String toString() => 'RegionLoadException($assetPath): $message';
}

/// 지역 데이터 저장소.
///
/// 규칙 6(오프라인 필수): 오직 번들 에셋만 읽는다. 네트워크 경로는 없다.
/// 실 API 연동(M2)은 이 클래스를 대체하지 않고, 시드를 보강하는 개발기 도구로 붙인다.
class RegionRepository {
  RegionRepository({
    AssetBundle? bundle,
    List<String>? assetPaths,
    RegionValidator validator = const RegionValidator(),
  }) : _bundle = bundle,
       _assetPaths = assetPaths ?? kBundledRegionAssets,
       _validator = validator;

  final AssetBundle? _bundle;
  final List<String> _assetPaths;
  final RegionValidator _validator;

  List<Region>? _cache;

  AssetBundle get _resolvedBundle => _bundle ?? rootBundle;

  /// 모든 지역을 로드한다. 두 번째 호출부터는 캐시를 돌려준다.
  ///
  /// 검증 오류가 있으면 [RegionLoadException]을 던진다 — 잘못된 데이터로
  /// 조용히 동작하느니 개발 단계에서 크게 실패하는 편이 낫다.
  Future<List<Region>> loadAll() async {
    final List<Region>? cached = _cache;
    if (cached != null) {
      return cached;
    }

    final List<Region> regions = <Region>[];
    for (final String path in _assetPaths) {
      regions.add(await _loadOne(path));
    }

    final ValidationResult result = _validator.validateAll(regions);
    if (!result.isValid) {
      throw RegionLoadException(
        _assetPaths.join(', '),
        '지역 데이터 검증 실패:\n${result.errors.join('\n')}',
      );
    }

    _cache = List<Region>.unmodifiable(regions);
    return _cache!;
  }

  Future<Region> _loadOne(String assetPath) async {
    final String raw;
    try {
      raw = await _resolvedBundle.loadString(assetPath);
    } catch (error) {
      // 에셋 누락은 FlutterError(Error 계열)로 오므로 Exception만 잡으면 놓친다.
      throw RegionLoadException(assetPath, '에셋을 읽지 못했습니다: $error');
    }

    final Object? decoded;
    try {
      decoded = json.decode(raw);
    } on FormatException catch (error) {
      throw RegionLoadException(assetPath, 'JSON 파싱 실패: ${error.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw RegionLoadException(assetPath, '최상위가 객체가 아닙니다');
    }

    try {
      return Region.fromJson(decoded);
    } on RegionParseException catch (error) {
      throw RegionLoadException(assetPath, error.message);
    }
  }

  /// 검증 경고까지 포함해 보고한다. 개발·테스트용.
  Future<ValidationResult> validateAll() async {
    final List<Region> regions = await loadAll();
    return _validator.validateAll(regions);
  }

  void clearCache() => _cache = null;
}
