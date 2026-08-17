import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:wayu/app.dart';
import 'package:wayu/data/passport/passport_providers.dart';
import 'package:wayu/data/passport/passport_store.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/settings/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 저장소 초기화가 실패해도 **앱은 떠야 한다**(규칙 6). 그때는 in-memory
  // 기본값이 그대로 쓰이고, 여권이 세션 안에서만 유지된다. 스탬프를 못 남기는
  // 것보다 앱이 안 열리는 것이 훨씬 나쁘다.
  bool storageReady = true;
  try {
    await Hive.initFlutter();
  } catch (_) {
    storageReady = false;
  }

  // 타입 표기를 생략한다 — `Override`는 flutter_riverpod 3.3.2의 공개 export에
  // 없다(CLAUDE.md의 M2 기록과 같은 상황).
  // 삼항으로 빈 리스트를 주면 `List<dynamic>`으로 추론된다 — 컬렉션 `if`를 쓰면
  // 원소의 정적 타입에서 추론되므로 표기 없이도 `List<Override>`가 된다.
  final overrides = [
    if (storageReady)
      passportStoreProvider.overrideWithValue(
        HivePassportStore(boxName: kPassportBoxName),
      ),
    if (storageReady)
      settingsStoreProvider.overrideWithValue(
        HiveSettingsStore(boxName: kSettingsBoxName),
      ),
  ];

  runApp(
    ProviderScope(
      overrides: overrides,
      child: const WayUApp(),
    ),
  );
}
