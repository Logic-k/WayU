import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/locale/app_locale_flutter.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/features/language/language_select_screen.dart';
import 'package:wayu/features/regions/region_list_screen.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

class WayUApp extends ConsumerWidget {
  const WayUApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocale? selected = ref.watch(selectedLocaleProvider);

    return MaterialApp(
      onGenerateTitle: (BuildContext context) => AppL10n.of(context).appName,
      debugShowCheckedModeBanner: false,
      locale: (selected ?? AppLocale.ko).toLocale(),
      supportedLocales: AppLocaleResolver.supportedLocales,
      localizationsDelegates: AppL10n.localizationsDelegates,
      theme: _buildTheme(),
      home: selected == null
          ? const LanguageSelectScreen()
          : const RegionListScreen(),
    );
  }

  ThemeData _buildTheme() {
    final ThemeData base = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B6CA8)),
      useMaterial3: true,
    );
    // D-03(폰트 번들)은 미결. 그 전까지는 시스템 폰트 폴백으로 4로케일을 렌더한다.
    // 중국 내수 단말에서 한글 글리프가 없을 수 있어 M6 전에 결정해야 한다.
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamilyFallback: const <String>[
          'Noto Sans KR',
          'Noto Sans SC',
          'Noto Sans TC',
          'Malgun Gothic',
          'Microsoft YaHei',
          'PingFang SC',
          'sans-serif',
        ],
      ),
    );
  }
}
