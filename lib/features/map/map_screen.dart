import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/tiles/tile_archive_service.dart';
import 'package:wayu/data/tiles/tile_cache.dart';
import 'package:wayu/data/tiles/tile_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 오프라인 지도 화면.
///
/// 타일은 번들 PMTiles(assets/tiles) 하나뿐이다 — 네트워크를 타지 않는다(규칙 6).
/// 베이스맵 라벨은 OSM이 주는 만큼만 뜨고, 체크포인트 이름은 시드 JSON의
/// 4로케일 값을 마커로 직접 그린다. (docs/pmtiles-pipeline.md 참조)
class MapScreen extends ConsumerWidget {
  const MapScreen({required this.regionId, this.courseId, super.key});

  final String regionId;

  /// 지정하면 그 코스의 순서대로 폴리라인과 번호를 그린다.
  final String? courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Region>> regions = ref.watch(regionsProvider);

    // when()을 쓰면 Riverpod 3의 "loading + error" 상태에서 오류가 가려진다.
    // (lib/core/ui/async_view.dart 주석 참조)
    return foldAsync<List<Region>, Widget>(
      regions,
      loading: () => const _MapScaffold(
        child: _Centered(child: CircularProgressIndicator()),
      ),
      error: (Object error) =>
          _MapScaffold(child: _Centered(child: Text('$error'))),
      data: (List<Region> data) {
        final Region? region = data
            .where((Region r) => r.id == regionId)
            .firstOrNull;
        if (region == null) {
          return _MapScaffold(
            child: _Centered(child: Text('알 수 없는 지역: $regionId')),
          );
        }
        return _RegionMap(region: region, courseId: courseId);
      },
    );
  }
}

class _RegionMap extends ConsumerWidget {
  const _RegionMap({required this.region, this.courseId});

  final Region region;
  final String? courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocale locale = ref.watch(effectiveLocaleProvider);
    final AsyncValue<PmTilesVectorTileProvider> tiles = ref.watch(
      pmTilesProvider,
    );

    final Course? course = courseId == null
        ? null
        : region.courses.where((Course c) => c.id == courseId).firstOrNull;
    final List<Checkpoint> stops = course == null
        ? region.checkpoints
        : region.checkpointsForCourse(course);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          course == null
              ? region.name.resolve(locale)
              : course.name.resolve(locale),
        ),
      ),
      body: foldAsync<PmTilesVectorTileProvider, Widget>(
        tiles,
        loading: () => const _Centered(child: CircularProgressIndicator()),
        error: (Object error) => _Centered(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.map_outlined, size: 48),
                const SizedBox(height: 12),
                Text('$error', textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        data: (PmTilesVectorTileProvider provider) => Stack(
          children: <Widget>[
            FlutterMap(
              options: MapOptions(
                initialCameraFit: CameraFit.bounds(
                  bounds: LatLngBounds(
                    LatLng(region.bounds.minLat, region.bounds.minLng),
                    LatLng(region.bounds.maxLat, region.bounds.maxLng),
                  ),
                  padding: const EdgeInsets.all(32),
                ),
                // 아카이브가 덮는 범위를 벗어나면 빈 화면이 되므로 카메라를 묶는다.
                cameraConstraint: CameraConstraint.contain(
                  bounds: LatLngBounds(
                    const LatLng(kTileMinLat, kTileMinLng),
                    const LatLng(kTileMaxLat, kTileMaxLng),
                  ),
                ),
                minZoom: 12,
                // 원본 타일은 z15까지지만 벡터라 확대해도 형상이 유지된다.
                maxZoom: 19,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: <Widget>[
                VectorTileLayer(
                  theme: ProtomapsThemes.lightV4(),
                  tileProviders: TileProviders(<String, VectorTileProvider>{
                    'protomaps': provider,
                  }),
                  // z15 데이터를 더 확대해 보여준다(골목 단위 보행).
                  maximumZoom: 19,
                  layerMode: VectorTileLayerMode.vector,
                  // 주지 않으면 렌더러가 path_provider를 직접 호출한다 — 테스트에서
                  // MissingPluginException으로 지도가 통째로 실패한다.
                  cacheFolder: ref.watch(tileCacheFolderProvider),
                  fileCacheMaximumSizeInBytes: kTileFileCacheMaxBytes,
                  fileCacheTtl: kTileFileCacheTtl,
                ),
                if (course != null && stops.length >= 2)
                  PolylineLayer<Object>(
                    polylines: <Polyline<Object>>[
                      Polyline<Object>(
                        points: stops
                            .map((Checkpoint c) => c.coord)
                            .toList(growable: false),
                        strokeWidth: 4,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: <Marker>[
                    for (int i = 0; i < stops.length; i++)
                      Marker(
                        point: stops[i].coord,
                        width: 132,
                        // 원(26) + 간격(2) + 2행 라벨. 66이면 한글·중문 2행이 넘치지 않는다.
                        height: 66,
                        alignment: Alignment.topCenter,
                        child: _CheckpointMarker(
                          checkpoint: stops[i],
                          locale: locale,
                          order: course == null ? null : i + 1,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: _MapAttribution(),
            ),
          ],
        ),
      ),
    );
  }
}

/// 체크포인트 마커. 이름은 **시드 JSON의 4로케일 값**을 쓴다 —
/// OSM 베이스맵은 흰여울문화마을의 중문 이름을 갖고 있지 않기 때문이다.
class _CheckpointMarker extends StatelessWidget {
  const _CheckpointMarker({
    required this.checkpoint,
    required this.locale,
    this.order,
  });

  final Checkpoint checkpoint;
  final AppLocale locale;
  final int? order;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool steep =
        checkpoint.accessibility.steepGrade ||
        checkpoint.accessibility.stairs > 60;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: steep ? scheme.error : scheme.primary,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          alignment: Alignment.center,
          child: order == null
              ? Icon(
                  steep ? Icons.stairs : Icons.place,
                  size: 14,
                  color: Colors.white,
                )
              : Text(
                  '$order',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
        const SizedBox(height: 2),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            child: Text(
              checkpoint.name.resolve(locale),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.black87),
            ),
          ),
        ),
      ],
    );
  }
}

/// ODbL 저작자 표시. 지도가 보이는 동안 항상 노출된다 (라이선스 의무).
class _MapAttribution extends StatelessWidget {
  const _MapAttribution();

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.wifi_off, size: 12, color: Colors.black54),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '${l10n.offlineReadyNotice} · $kMapAttribution',
                style: const TextStyle(fontSize: 10, color: Colors.black87),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapScaffold extends StatelessWidget {
  const _MapScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(), body: child);
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(child: child);
}
