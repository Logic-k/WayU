import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/passport/certificate_subject.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 완주 인증서.
///
/// **에셋을 쓰지 않는다**(규칙 1) — 배경·테두리·문양을 전부 Flutter 도형으로
/// 그린다. 유료 스톡이나 폰트 파일이 필요 없고, 4로케일 텍스트가 그대로 들어간다.
///
/// 공유용 PNG는 [CertificateCapture]가 이 위젯을 그대로 캡처해 만든다 —
/// 화면에 보이는 것과 공유되는 것이 **같은 그림**이어야 한다.
class CertificateView extends StatelessWidget {
  const CertificateView({
    required this.subject,
    required this.locale,
    required this.l10n,
    super.key,
  });

  final CertificateSubject subject;
  final AppLocale locale;
  final AppL10n l10n;

  /// 인증서 종횡비. 3:4는 인스타그램 피드(4:5)와 스레드 모두에서 잘리지 않는다.
  static const double aspectRatio = 3 / 4;

  /// 로케일 무관하게 읽히는 날짜 표기.
  ///
  /// `intl`의 로케일 포맷을 쓰지 않는 이유: 인증서는 캡처해서 공유하는 이미지라
  /// **누가 봐도 같은 날짜로 읽혀야** 한다. 2026-08-17은 4로케일 모두에서 통한다.
  static String formatDate(DateTime at) {
    final DateTime local = at.toLocal();
    final String m = local.month.toString().padLeft(2, '0');
    final String d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }

  @override
  Widget build(BuildContext context) {
    const Color ink = Color(0xFF0B3D66);
    const Color gold = Color(0xFFD8A657);
    const Color paper = Color(0xFFFBF8F1);

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gold, width: 3),
        ),
        child: Padding
        (
          padding: const EdgeInsets.all(20),
          child: Column(
            children: <Widget>[
              Text(
                l10n.certificateTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Container(width: 48, height: 2, color: gold),
              const Spacer(),
              // 스탬프 도장 자리 — 도형으로만 그린다
              _StampSeal(count: subject.stampCount, ink: ink, gold: gold),
              const SizedBox(height: 20),
              Text(
                subject.region.name.resolve(locale),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              // 코스 완주면 어느 코스인지 밝힌다 — 지역 전체 완주와 구별되어야
              // 한다(같은 인증서로 보이면 증명서로서 값이 없다).
              if (subject.course case final Course course) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  course.name.resolve(locale),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ink.withValues(alpha: 0.8),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.certificateStampCount(subject.stampCount),
                textAlign: TextAlign.center,
                style: const TextStyle(color: ink, fontSize: 15),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.certificateIssuedOn(formatDate(subject.completedAt)),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ink.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              Text(
                l10n.certificateIssuer,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ink.withValues(alpha: 0.75),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              // 공공데이터 출처는 공유되는 이미지에도 남는다 (심사 항목 + 예의).
              Text(
                l10n.dataAttribution,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink.withValues(alpha: 0.55),
                  fontSize: 9,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 도장 문양. 이미지 파일 없이 원 + 눈금 + 숫자로 만든다.
class _StampSeal extends StatelessWidget {
  const _StampSeal({
    required this.count,
    required this.ink,
    required this.gold,
  });

  final int count;
  final Color ink;
  final Color gold;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 108,
    height: 108,
    child: Stack(
      alignment: Alignment.center,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: gold, width: 3),
          ),
          child: const SizedBox.expand(),
        ),
        Padding(
          padding: const EdgeInsets.all(9),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gold.withValues(alpha: 0.18),
              border: Border.all(color: gold),
            ),
            child: Center(
              child: Text(
                '$count',
                style: TextStyle(
                  color: ink,
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// [CertificateView]를 PNG로 캡처한다.
///
/// **화면에 뜬 위젯을 그대로 캡처한다** — 공유용으로 따로 그리면 둘이 어긋난다.
class CertificateCapture {
  const CertificateCapture._();

  /// [key]가 붙은 [RepaintBoundary]를 PNG 바이트로 만든다. 실패하면 null.
  ///
  /// [pixelRatio] 3이면 3:4 인증서가 대략 1080×1440이 되어 SNS 업로드에 충분하다.
  static Future<Uint8List?> toPng(
    GlobalKey key, {
    double pixelRatio = 3,
  }) async {
    try {
      final RenderObject? object = key.currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary) {
        return null;
      }
      final ui.Image image = await object.toImage(pixelRatio: pixelRatio);
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      // 캡처 실패로 화면이 깨지면 안 된다 — 화면은 캡션 복사로 물러난다.
      return null;
    }
  }
}
