import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/domain/guides/guide_house.dart';

const String kGuideHousesAsset = 'assets/guides/guide_houses.json';

/// 부산관광공사 「문화관광해설사의 집」 에셋을 읽는다.
///
/// **오프라인 전제**(규칙 6): 갱신주기가 연 1회인 데이터라 번들해 두고 쓴다.
/// 네트워크를 타지 않으므로 골목에서도 항상 뜬다.
class GuideRepository {
  GuideRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<GuideHouses> load() async {
    final String raw = await _bundle.loadString(kGuideHousesAsset);
    return GuideHouses.fromJson(json.decode(raw) as Map<String, dynamic>);
  }
}

final Provider<GuideRepository> guideRepositoryProvider =
    Provider<GuideRepository>((Ref ref) => GuideRepository());

/// 해설사의 집 목록.
///
/// **실패해도 앱이 죽지 않아야 한다**(규칙 6) — 해설 정보는 부가 정보이고,
/// 없으면 해당 섹션만 빠진다. 그래서 오류를 삼켜 빈 목록을 준다.
final FutureProvider<GuideHouses> guideHousesProvider =
    FutureProvider<GuideHouses>((Ref ref) async {
      try {
        return await ref.watch(guideRepositoryProvider).load();
      } catch (_) {
        return GuideHouses.empty;
      }
    });
