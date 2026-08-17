import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/ui/async_view.dart';
import 'package:wayu/data/passport/passport_providers.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/passport/certificate_subject.dart';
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
          // 코스별 인증서 — 지역 전체(10~12곳)를 다 돌지 않아도 45분 코스를
          // 완주하면 받을 수 있다(B-09). 실제 방문객 대부분이 그렇다.
          for (final Course course in region.courses)
            _CourseRow(
              region: region,
              course: course,
              passport: passport,
              locale: locale,
              l10n: l10n,
            ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: completed && completedAt != null
                ? FilledButton.tonalIcon(
                    key: ValueKey<String>('open-certificate-${region.id}'),
                    onPressed: () => _openCertificate(
                      context,
                      CertificateSubject(
                        region: region,
                        stampCount: collected,
                        completedAt: completedAt,
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium),
                    label: Text(l10n.certificateOpenAll),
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

void _openCertificate(BuildContext context, CertificateSubject subject) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            CertificateScreen(subject: subject),
      ),
    );

/// 코스 한 줄 — 진행률과 인증서 입구.
///
/// 완주하지 않은 코스도 보여준다. "3/4"가 보이면 한 곳만 더 가면 된다는 뜻이고,
/// 그것이 다음 행동을 만든다.
class _CourseRow extends StatelessWidget {
  const _CourseRow({
    required this.region,
    required this.course,
    required this.passport,
    required this.locale,
    required this.l10n,
  });

  final Region region;
  final Course course;
  final Passport passport;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final int collected = passport.progress(region.id, course.checkpointIds);
    final int total = course.checkpointIds.length;
    final CertificateSubject? subject = CertificateSubject.forCourse(
      region,
      course,
      passport,
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Icon(
            subject == null ? Icons.lock_outline : Icons.workspace_premium,
            size: 16,
            color: subject == null ? scheme.outline : scheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  course.name.resolve(locale),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Text(
                  l10n.passportProgress(collected, total),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          if (subject != null)
            TextButton(
              key: ValueKey<String>('open-certificate-course-${course.id}'),
              onPressed: () => _openCertificate(context, subject),
              child: Text(l10n.certificateOpen),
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
