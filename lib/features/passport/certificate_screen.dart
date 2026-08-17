import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/domain/passport/certificate_subject.dart';
import 'package:wayu/domain/share/share_preset.dart';
import 'package:wayu/features/passport/certificate_view.dart';
import 'package:wayu/features/share/share_service.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 완주 인증서 화면 — 인증서를 보여주고 공유한다.
///
/// **개별 SNS SDK를 쓰지 않는다**(규칙 1). 시스템 공유 시트로 넘기고,
/// 캡션은 따로 복사할 수 있게 한다 — 인스타그램·샤오홍슈는 공유 인텐트로 받은
/// 텍스트를 무시하는 경우가 많아서다.
class CertificateScreen extends ConsumerStatefulWidget {
  const CertificateScreen({required this.subject, super.key});

  final CertificateSubject subject;

  @override
  ConsumerState<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends ConsumerState<CertificateScreen> {
  final GlobalKey _captureKey = GlobalKey();
  bool _busy = false;

  /// 캡션 본문. **코스 완주와 지역 완주를 구분한다** — 코스 4곳을 돌고
  /// "모두 모았습니다"라고 하면 사실과 다르다.
  String _caption(AppL10n l10n, AppLocale locale) {
    final CertificateSubject s = widget.subject;
    final String region = s.region.name.resolve(locale);
    final String body = s.course == null
        ? l10n.shareCaptionBody(region, s.stampCount)
        : l10n.shareCaptionCourseBody(
            region,
            s.course!.name.resolve(locale),
            s.stampCount,
          );
    return SharePreset.of(locale).caption(body);
  }

  Future<void> _share(AppL10n l10n, AppLocale locale) async {
    setState(() => _busy = true);
    try {
      final Uint8List? png = await CertificateCapture.toPng(_captureKey);
      final ShareService service = ref.read(shareServiceProvider);
      final String caption = _caption(l10n, locale);

      // 캡처가 실패하면 이미지 없이 캡션만 공유한다 — 아무것도 못 하는 것보다 낫다.
      final ShareOutcome outcome = png == null
          ? await service.copyCaption(caption)
          : await service.shareImage(
              png: png,
              fileName: 'wayu-${widget.subject.slug}.png',
              caption: caption,
            );
      _report(outcome, l10n);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _copy(AppL10n l10n, AppLocale locale) async {
    final ShareOutcome outcome = await ref
        .read(shareServiceProvider)
        .copyCaption(_caption(l10n, locale));
    _report(outcome, l10n);
  }

  void _report(ShareOutcome outcome, AppL10n l10n) {
    if (!mounted) {
      return;
    }
    final String? message = switch (outcome) {
      // 공유 시트가 떴으면 아무 말도 하지 않는다 — 시트 자체가 피드백이다.
      ShareOutcome.shared => null,
      ShareOutcome.copied => l10n.certificateCaptionCopied,
      ShareOutcome.failed => l10n.certificateShareFailed,
    };
    if (message == null) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);
    final SharePreset preset = SharePreset.of(locale);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.certificateTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // 캡처 대상. 화면에 보이는 것이 그대로 공유된다.
          //
          // **높이를 제한한다**: 3:4 비율을 폭에 맞추면 세로가 화면을 넘어
          // 공유 버튼이 접혀 버린다(실측). 미리보기를 줄여도 캡처는
          // pixelRatio 3으로 하므로 공유되는 PNG는 SNS 업로드에 충분하다.
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.min(
                  560,
                  MediaQuery.sizeOf(context).height * 0.62,
                ),
              ),
              child: RepaintBoundary(
                key: _captureKey,
                child: CertificateView(
                  subject: widget.subject,
                  locale: locale,
                  l10n: l10n,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey<String>('certificate-share'),
              onPressed: _busy ? null : () => _share(l10n, locale),
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share),
              label: Text(l10n.certificateShare),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey<String>('certificate-copy-caption'),
              onPressed: _busy ? null : () => _copy(l10n, locale),
              icon: const Icon(Icons.content_copy),
              label: Text(l10n.certificateCopyCaption),
            ),
          ),
          const SizedBox(height: 12),
          // 로케일별 프리셋 — 이름만 안내하고 전송은 시스템 시트가 한다.
          Row(
            key: const ValueKey<String>('share-channel-hint'),
            children: <Widget>[
              Icon(
                Icons.share_outlined,
                size: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.shareChannelHint(preset.channels.join(' · ')),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
