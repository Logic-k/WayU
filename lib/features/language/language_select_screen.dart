import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 첫 화면. 4개 로케일을 각자의 자국어 표기로 나란히 보여준다.
///
/// 중화권 FIT가 첫 타깃이므로, 간체/번체를 "중국어" 하나로 묶지 않고
/// 처음부터 분리해 노출하는 것이 제품의 핵심 주장이다.
class LanguageSelectScreen extends ConsumerWidget {
  const LanguageSelectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              children: <Widget>[
                Text(
                  l10n.appName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.appTagline,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 40),
                Text(
                  l10n.languageSelectTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                for (final AppLocale locale in AppLocale.ordered)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _LanguageButton(locale: locale),
                  ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Icon(Icons.wifi_off, size: 16),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        l10n.offlineReadyNotice,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageButton extends ConsumerWidget {
  const _LanguageButton({required this.locale});

  final AppLocale locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton.tonal(
      key: ValueKey<String>('language-${locale.jsonKey}'),
      onPressed: () =>
          ref.read(selectedLocaleProvider.notifier).select(locale),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
      ),
      // endonym은 어떤 로케일에서 보든 번역하지 않는다.
      child: Text(locale.endonym, style: const TextStyle(fontSize: 18)),
    );
  }
}
