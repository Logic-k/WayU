import 'package:hive_ce/hive.dart';
import 'package:wayu/core/locale/app_locale.dart';

/// 앱 설정 저장소 — 지금은 선택한 언어 하나다.
///
/// **왜 여권과 분리하는가**: 여권은 사용자의 성과이고 설정은 편의값이다.
/// "여권 초기화"가 언어 선택까지 날려버리면 안 된다.
abstract class SettingsStore {
  Future<AppLocale?> loadLocale();

  Future<void> saveLocale(AppLocale locale);

  Future<void> clearLocale();
}

class InMemorySettingsStore implements SettingsStore {
  InMemorySettingsStore([this._locale]);

  AppLocale? _locale;

  @override
  Future<AppLocale?> loadLocale() async => _locale;

  @override
  Future<void> saveLocale(AppLocale locale) async => _locale = locale;

  @override
  Future<void> clearLocale() async => _locale = null;
}

const String kSettingsBoxName = 'wayu_settings';
const String kLocaleKey = 'locale';

class HiveSettingsStore implements SettingsStore {
  HiveSettingsStore({required this.boxName});

  final String boxName;

  Future<Box<String>> _box() => Hive.isBoxOpen(boxName)
      ? Future<Box<String>>.value(Hive.box<String>(boxName))
      : Hive.openBox<String>(boxName);

  @override
  Future<AppLocale?> loadLocale() async {
    final Box<String> box = await _box();
    final String? raw = box.get(kLocaleKey);
    if (raw == null) {
      return null;
    }
    // 저장된 값이 알 수 없는 키면 **언어 선택 화면으로 되돌린다** —
    // 엉뚱한 언어로 앱을 여는 것보다 다시 묻는 편이 낫다.
    return AppLocale.fromJsonKey(raw);
  }

  @override
  Future<void> saveLocale(AppLocale locale) async {
    final Box<String> box = await _box();
    await box.put(kLocaleKey, locale.jsonKey);
  }

  @override
  Future<void> clearLocale() async {
    final Box<String> box = await _box();
    await box.delete(kLocaleKey);
  }
}
