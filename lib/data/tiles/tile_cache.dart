import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// `vector_map_tiles`가 쓰는 디스크 타일 캐시 폴더를 결정하는 함수.
typedef TileCacheFolderResolver = Future<Directory> Function();

/// 벡터 타일 렌더러의 디스크 캐시 위치.
///
/// **왜 프로바이더로 빼는가**: `vector_map_tiles`는 `cacheFolder`를 주지 않으면
/// `path_provider`의 `getTemporaryDirectory()`를 직접 호출한다. 위젯 테스트에는
/// 플러그인 구현이 없어 `MissingPluginException`이 나고, 그 예외가 지도 렌더를
/// 통째로 실패시킨다. 여기서 주입 가능하게 두면 테스트가 임시 폴더를 넘길 수 있다.
final Provider<TileCacheFolderResolver> tileCacheFolderProvider =
    Provider<TileCacheFolderResolver>((Ref ref) => getTemporaryDirectory);

/// 디스크 캐시 상한.
///
/// 타일 원본이 이미 기기 안의 PMTiles 파일이므로 캐시는 렌더 속도에만 기여하고
/// 저장 용량을 두 번 쓴다. 기본값(수십 MB)보다 크게 줄인다.
const int kTileFileCacheMaxBytes = 4 * 1024 * 1024;

/// 번들 아카이브는 앱 업데이트로만 바뀌므로 캐시를 오래 들고 있어도 안전하다.
const Duration kTileFileCacheTtl = Duration(days: 30);
