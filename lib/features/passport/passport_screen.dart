import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/passport/passport_providers.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/domain/passport/stamp_record.dart';
import 'package:wayu/features/passport/certificate_screen.dart';
import 'package:wayu/features/passport/certificate_view.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 스탬프 여권 — 모은 스탬프와 진행률, 완주 시 인증서 입구.
class PassportScreen extends ConsumerWidget {
  const PassportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);

    // `when()`을 쓰면 Riverpod 3의 "loading + error" 상태에서 오류가 가려진다.
    // (lib/core/ui/async_view.dart 주석 참조)
    return Scaffold(
      appBar: AppBar(title: Text(l10n.passportTitle)),
      body: foldAsync<List<Region>, Widget>(
        ref.watch(regionsProvider),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error) => Center(child: Text('$error')),
        data: (List<Region> regions) => foldAsync<Passport, Widget>(
          ref.watch(passportProvider),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error) => Center(child: Text('$error')),
          data: (Passport passport) => _Body(
            regions: regions,
            passport: passport,
            locale: locale,
            l10n: l10n,
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.regions,
    required this.passport,
    required this.locale,
    required this.l10n,
  });

  final List<Region> regions;
  final Passport passport;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    if (passport.isEmpty) {
      return Center(
        key: const ValueKey<String>('passport-empty'),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.approval_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(l10n.passportEmpty, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    return ListView(
      key: const ValueKey<String>('passport-list'),
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        for (final Region region in regions)
          _RegionSection(
            region: region,
            passport: passport,
            locale: locale,
            l10n: l10n,
          ),
      ],
    );
  }
}

class _RegionSection extends StatelessWidget {
  const _RegionSection({
    required this.region,
    required this.passport,
    required this.locale,
    required this.l10n,
  });

  final Region region;
  final Passport passport;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final List<String> ids = region.checkpoints
        .map((Checkpoint c) => c.id)
        .toList(growable: false);
    final int collected = passport.progress(region.id, ids);
    final bool completed = passport.hasAll(region.id, ids);
    final DateTime? completedAt = passport.completedAt(region.id, ids);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  region.name.resolve(locale),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (completed)
                Container(
                  key: ValueKey<String>('completed-${region.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.passportCompletedBadge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            l10n.passportProgress(collected, ids.length),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              key: ValueKey<String>('progress-${region.id}'),
              value: ids.isEmpty ? 0 : collected / ids.length,
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 12),
          // 미획득 지점도 **자리를 보여준다** — 몇 개가 남았는지 보이는 것이
          // 여권의 핵심이다(빈 칸이 다음 목적지가 된다).
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final Checkpoint c in region.checkpoints)
                _StampTile(
                  checkpoint: c,
                  stamp: passport.stampFor(region.id, c.id),
                  locale: locale,
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: completed && completedAt != null
                ? FilledButton.tonalIcon(
                    key: ValueKey<String>('open-certificate-${region.id}'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => CertificateScreen(
                          region: region,
                          stampCount: collected,
                          completedAt: completedAt,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium),
                    label: Text(l10n.certificateOpen),
                  )
                : OutlinedButton.icon(
                    key: ValueKey<String>('certificate-locked-${region.id}'),
                    // 잠긴 버튼을 숨기지 않는다 — 목표가 보여야 모으고 싶어진다.
                    onPressed: null,
                    icon: const Icon(Icons.lock_outline),
                    label: Text(l10n.certificateNotYet),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StampTile extends StatelessWidget {
  const _StampTile({
    required this.checkpoint,
    required this.stamp,
    required this.locale,
  });

  final Checkpoint checkpoint;
  final StampRecord? stamp;
  final AppLocale locale;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool has = stamp != null;

    return SizedBox(
      width: 84,
      child: Column(
        children: <Widget>[
          Container
          (
            key: ValueKey<String>(
              'stamp-tile-${checkpoint.id}-${has ? 'on' : 'off'}',
            ),
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: has ? scheme.primaryContainer : scheme.surfaceContainerHighest,
              border: Border.all(
                color: has ? scheme.primary : scheme.outlineVariant,
                width: has ? 2 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: has
                ? Icon(
                    stamp!.method == StampMethod.qr
                        ? Icons.qr_code_2
                        : Icons.check,
                    color: scheme.onPrimaryContainer,
                  )
                : Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: scheme.outline,
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            checkpoint.name.resolve(locale),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: has ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
          if (has)
            Text(
              CertificateView.formatDate(stamp!.at),
              style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}
