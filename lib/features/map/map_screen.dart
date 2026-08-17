import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/guides/guide_repository.dart';
import 'package:wayu/domain/guides/guide_house.dart';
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

class _RegionMap extends ConsumerStatefulWidget {
  const _RegionMap({required this.region, this.courseId});

  final Region region;
  final String? courseId;

  @override
  ConsumerState<_RegionMap> createState() => _RegionMapState();
}

class _RegionMapState extends ConsumerState<_RegionMap> {
  /// 지금 라벨을 보여줄 체크포인트. null이면 라벨 없이 핀만 그린다.
  ///
  /// **왜 기본이 null인가**: 흰여울 10곳이 600 m 안에 몰려 있어 라벨을 전부
  /// 그리면 서로 겹쳐 판독이 불가능했다(실기 확인, R-01). 지도 앱의 통상 해법대로
  /// 눌러서 하나만 보여준다. 이름 전체는 아래 카드에 잘리지 않고 나온다.
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final Region region = widget.region;
    final String? courseId = widget.courseId;
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);
    final AsyncValue<PmTilesVectorTileProvider> tiles = ref.watch(
      pmTilesProvider,
    );
    // 부산관광공사 문화관광해설사의 집(15112288). 실패하면 마커만 빠진다.
    final List<GuideHouse> guides = foldAsync<GuideHouses, List<GuideHouse>>(
      ref.watch(guideHousesProvider),
      loading: () => const <GuideHouse>[],
      error: (Object _) => const <GuideHouse>[],
      data: (GuideHouses d) => d.near(region.bounds.center),
    );

    final Course? course = courseId == null
        ? null
        : region.courses.where((Course c) => c.id == courseId).firstOrNull;
    final List<Checkpoint> stops = course == null
        ? region.checkpoints
        : region.checkpointsForCourse(course);
    final Checkpoint? selected = stops
        .where((Checkpoint c) => c.id == _selectedId)
        .firstOrNull;

    // 지점이 하나도 없으면 좌표 fit이 던진다(LatLngBounds.fromPoints([])).
    // 그때만 지역 bounds로 물러난다.
    final CameraFit cameraFit = stops.isEmpty
        ? CameraFit.bounds(
            bounds: LatLngBounds(
              LatLng(region.bounds.minLat, region.bounds.minLng),
              LatLng(region.bounds.maxLat, region.bounds.maxLng),
            ),
            padding: const EdgeInsets.all(32),
          )
        : CameraFit.coordinates(
            coordinates: stops
                .map((Checkpoint c) => c.coord)
                .toList(growable: false),
            // **대칭 padding을 써야 한다.** 비대칭이면 flutter_map이
            // `(paddingBR - paddingTL)/2`만큼 중심을 옮겨, 계산된 줌에서
            // 최상단 지점이 화면 밖으로 밀린다(테스트로 재현함).
            padding: const EdgeInsets.all(56),
            // fit 쪽 maxZoom은 주지 않는다 — 위 중심 이동과 맞물려 지점을
            // 잘라먹는다. 상한은 MapOptions.maxZoom(19)이 이미 담당한다.
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          course == null
              ? region.name.resolve(locale)
              : course.name.resolve(locale),
        ),
      ),
      // 타일을 못 읽어도 **마커와 코스는 보여준다.**
      // 베이스맵이 없어도 지점 간 상대 위치와 순서는 여전히 길찾기에 쓸모 있고,
      // 오프라인 우선 앱이 타일 하나 때문에 통째로 죽는 것은 옳지 않다.
      // (부수 효과로 테스트가 벡터 레이어 없이도 마커·저작자표시를 검증할 수 있다)
      body: tiles.isLoading && !tiles.hasError
          ? const _Centered(child: CircularProgressIndicator())
          : Stack(
              children: <Widget>[
                FlutterMap(
                  options: MapOptions(
                    // **bounds가 아니라 실제 지점 좌표에 맞춘다**(R-02).
                    // region.bounds는 정사각에 가깝지만 체크포인트는 해안선을
                    // 따라 대각선으로 몰려 있어, bounds로 맞추면 화면 아래
                    // 절반이 빈 바다가 됐다(실기 확인).
                    initialCameraFit: cameraFit,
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
                    if (tiles.hasValue)
                      VectorTileLayer(
                        theme: ProtomapsThemes.lightV4(),
                        tileProviders: TileProviders(
                          <String, VectorTileProvider>{
                            'protomaps': tiles.requireValue,
                          },
                        ),
                        // z15 데이터를 더 확대해 보여준다(골목 단위 보행).
                        maximumZoom: 19,
                        layerMode: VectorTileLayerMode.vector,
                        // 주지 않으면 렌더러가 path_provider를 직접 호출한다 —
                        // 테스트에서 MissingPluginException으로 지도가 통째로 실패한다.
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
                    // 해설사의 집은 체크포인트보다 **먼저** 그린다 —
                    // 겹칠 때 여행 지점이 위에 오는 편이 맞다.
                    if (guides.isNotEmpty)
                      MarkerLayer(
                        markers: <Marker>[
                          for (final GuideHouse g in guides)
                            Marker(
                              point: g.coord,
                              width: 34,
                              height: 34,
                              child: _GuideMarker(
                                house: g,
                                supported: g.supportsLocale(locale),
                              ),
                            ),
                        ],
                      ),
                    MarkerLayer(
                      markers: <Marker>[
                        for (int i = 0; i < stops.length; i++)
                          Marker(
                            point: stops[i].coord,
                            width: 132,
                            // 원(26)+간격(2)+2행 라벨. 66이면 한글·중문 2행이 안 넘친다.
                            height: 66,
                            alignment: Alignment.topCenter,
                            child: _CheckpointMarker(
                              checkpoint: stops[i],
                              locale: locale,
                              order: course == null ? null : i + 1,
                              showLabel: stops[i].id == _selectedId,
                              onTap: () => setState(
                                () => _selectedId = stops[i].id == _selectedId
                                    ? null
                                    : stops[i].id,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                // 안내·저작자표시는 **전부 아래에 모은다.** 위에 두면 지도
                // 상단의 마커를 덮어 누를 수 없게 된다(테스트로 재현함).
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (tiles.hasError) ...<Widget>[
                        _BasemapMissingNotice(l10n: l10n),
                        const SizedBox(height: 6),
                      ],
                      if (selected == null)
                        _MapHintBar(text: l10n.mapTapMarkerHint)
                      else
                        _SelectedCheckpointCard(
                          checkpoint: selected,
                          locale: locale,
                          l10n: l10n,
                          onClose: () => setState(() => _selectedId = null),
                        ),
                      const SizedBox(height: 6),
                      const _MapAttribution(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// 눌러서 이름을 보라는 안내. 지점을 고르면 카드로 바뀐다.
class _MapHintBar extends StatelessWidget {
  const _MapHintBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey<String>('map-tap-hint'),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.82),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.touch_app, size: 12, color: Colors.black54),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 10, color: Colors.black87),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 고른 지점의 **전체 이름**. 마커 라벨은 2행에서 잘리므로 여기서 온전히 보여준다.
class _SelectedCheckpointCard extends StatelessWidget {
  const _SelectedCheckpointCard({
    required this.checkpoint,
    required this.locale,
    required this.l10n,
    required this.onClose,
  });

  final Checkpoint checkpoint;
  final AppLocale locale;
  final AppL10n l10n;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Card(
    key: const ValueKey<String>('map-selected-checkpoint'),
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  checkpoint.name.resolve(locale),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  l10n.crowdPeakLabel(checkpoint.crowdHint.peak),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey<String>('map-deselect'),
            tooltip: l10n.mapCloseLabel,
            icon: const Icon(Icons.close, size: 18),
            onPressed: onClose,
          ),
        ],
      ),
    ),
  );
}

/// 베이스맵 타일을 못 읽었을 때의 안내. 지도 자체는 계속 쓸 수 있다.
class _BasemapMissingNotice extends StatelessWidget {
  const _BasemapMissingNotice({required this.l10n});

  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      key: const ValueKey<String>('basemap-missing'),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: <Widget>[
            Icon(Icons.layers_clear, size: 18, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.mapBasemapMissing,
                style: TextStyle(fontSize: 12, color: scheme.onErrorContainer),
              ),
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
    required this.showLabel,
    required this.onTap,
    this.order,
  });

  final Checkpoint checkpoint;
  final AppLocale locale;

  /// 선택된 마커만 true. 전부 true로 두면 라벨이 겹쳐 판독 불가(R-01).
  final bool showLabel;
  final VoidCallback onTap;
  final int? order;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool steep =
        checkpoint.accessibility.steepGrade ||
        checkpoint.accessibility.stairs > 60;
    // 선택된 핀은 조금 키운다 — 라벨이 없어도 어느 것을 골랐는지 보여야 한다.
    final double size = showLabel ? 34 : 26;

    return GestureDetector(
      key: ValueKey<String>('marker-${checkpoint.id}'),
      onTap: onTap,
      // 26px 원만으로는 손가락으로 누르기 어렵다 — 마커 폭 전체를 히트영역으로.
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: steep ? scheme.error : scheme.primary,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: showLabel ? 3 : 2,
              ),
            ),
            alignment: Alignment.center,
            child: order == null
                ? Icon(
                    steep ? Icons.stairs : Icons.place,
                    size: showLabel ? 18 : 14,
                    color: Colors.white,
                  )
                : Text(
                    '$order',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: showLabel ? 16 : 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
          if (showLabel) ...<Widget>[
            const SizedBox(height: 2),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 1,
                ),
                child: Text(
                  checkpoint.name.resolve(locale),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, color: Colors.black87),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 문화관광해설사의 집 마커 (부산관광공사 15112288).
///
/// 내 언어로 해설을 받을 수 있는지를 **색으로 구분한다** — 감천은 해설사의 집이
/// 있지만 중국어 안내가 없어, 중화권 사용자에게는 이 구분이 실제 정보가 된다.
class _GuideMarker extends StatelessWidget {
  const _GuideMarker({required this.house, required this.supported});

  final GuideHouse house;
  final bool supported;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: house.name,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: supported ? scheme.tertiary : scheme.surfaceContainerHighest,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Center(
          child: Icon(
            Icons.record_voice_over,
            size: 16,
            color: supported ? Colors.white : scheme.outline,
          ),
        ),
      ),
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
