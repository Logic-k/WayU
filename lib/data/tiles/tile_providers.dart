import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:wayu/data/tiles/tile_archive_service.dart';

final Provider<TileArchiveService> tileArchiveServiceProvider =
    Provider<TileArchiveService>((Ref ref) => TileArchiveService());

/// PMTiles 벡터 타일 프로바이더.
///
/// **왜 중간 프로바이더를 두지 않는가**: 처음에는 `tileArchiveFileProvider`를
/// 따로 두고 여기서 `ref.watch(그것.future)`를 await했다. 그런데 상위가 실패하면
/// Riverpod 3이 그 상태를 `AsyncLoading(error: …)`로 유지하고, 그 `.future`를
/// await하는 이 프로바이더에는 **오류가 전파되지 않아 영구 로딩**이 됐다.
/// (지도 화면이 스피너만 돌던 원인 — 위젯 테스트가 잡았다)
///
/// 그래서 서비스를 직접 호출한다. 이 본문에서 던지면 확실히 `AsyncError`가 된다.
/// 중복 호출 걱정은 없다 — `ensureExtracted()`가 내부적으로 결과를 캐시한다.
///
/// `keepAlive`를 쓰지 않는다 — 지도 화면을 벗어나면 아카이브 핸들을 놓아
/// 메모리를 돌려준다. 재진입 시 파일은 이미 있으므로 복사 없이 다시 열린다.
final FutureProvider<PmTilesVectorTileProvider> pmTilesProvider =
    FutureProvider<PmTilesVectorTileProvider>((Ref ref) async {
      final TileArchiveService service = ref.watch(tileArchiveServiceProvider);
      final File file = await service.ensureExtracted();
      return PmTilesVectorTileProvider.fromSource(file.path);
    });
