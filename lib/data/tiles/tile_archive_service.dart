import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:path_provider/path_provider.dart';

/// 번들에 들어 있는 PMTiles 아카이브 경로.
/// 생성 절차는 docs/pmtiles-pipeline.md.
const String kTileArchiveAsset = 'assets/tiles/wayu-busan.pmtiles';

/// 아카이브가 실제로 덮는 영역 (추출 시 사용한 bbox).
/// 지역 bounds가 이 안에 들어 있어야 지도가 비지 않는다.
const double kTileMinLng = 129.000;
const double kTileMinLat = 35.070;
const double kTileMaxLng = 129.055;
const double kTileMaxLat = 35.105;

/// ODbL 저작자 표시 — 지도 화면에 항상 노출해야 한다.
const String kMapAttribution = '© OpenStreetMap contributors · Protomaps';

class TileArchiveException implements Exception {
  const TileArchiveException(this.message);

  final String message;

  @override
  String toString() => 'TileArchiveException: $message';
}

/// PMTiles 아카이브를 에셋에서 파일로 꺼내 준다.
///
/// **왜 복사가 필요한가**: `pmtiles` 패키지는 파일 경로나 URL만 열 수 있고
/// Flutter 에셋을 직접 읽지 못한다. 에셋은 APK 안에 있어 파일 경로가 없으므로,
/// 첫 실행 때 앱 문서 폴더로 한 번 복사한 뒤 그 경로를 넘긴다.
///
/// 규칙 6(오프라인 필수): 이 경로에 네트워크가 개입하지 않는다.
class TileArchiveService {
  TileArchiveService({
    AssetBundle? bundle,
    Future<Directory> Function()? directoryProvider,
    String assetPath = kTileArchiveAsset,
  }) : _bundle = bundle,
       _directoryProvider = directoryProvider ?? getApplicationSupportDirectory,
       _assetPath = assetPath;

  final AssetBundle? _bundle;
  final Future<Directory> Function() _directoryProvider;
  final String _assetPath;

  Future<File>? _pending;

  AssetBundle get _resolvedBundle => _bundle ?? rootBundle;

  String get fileName => _assetPath.split('/').last;

  /// 아카이브 파일을 준비해 돌려준다.
  ///
  /// 이미 같은 크기의 파일이 있으면 복사를 건너뛴다 — 매 실행마다 2 MB를
  /// 다시 쓰지 않는다. 앱 업데이트로 에셋 크기가 바뀌면 자동으로 갱신된다.
  /// 동시 호출은 같은 Future를 공유해 중복 복사를 막는다.
  Future<File> ensureExtracted() => _pending ??= _extract();

  Future<File> _extract() async {
    try {
      final Directory dir = await _directoryProvider();
      final File target = File('${dir.path}/$fileName');

      final ByteData data = await _resolvedBundle.load(_assetPath);
      final int expected = data.lengthInBytes;

      if (target.existsSync() && await target.length() == expected) {
        return target;
      }

      await target.parent.create(recursive: true);
      // 부분 기록된 파일이 유효한 아카이브로 오인되지 않도록 임시 파일에 쓴 뒤 옮긴다.
      final File temp = File('${target.path}.tmp');
      await temp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, expected),
        flush: true,
      );
      if (target.existsSync()) {
        await target.delete();
      }
      await temp.rename(target.path);
      return target;
    } catch (error) {
      _pending = null; // 실패를 캐시하지 않는다 — 다음 호출에서 재시도 가능.
      throw TileArchiveException('타일 아카이브를 준비하지 못했습니다: $error');
    }
  }

  /// 테스트·재설치 시나리오용.
  void reset() => _pending = null;
}
