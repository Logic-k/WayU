import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/sensors/location_source.dart';
import 'package:wayu/domain/checkin/checkin_logic.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/features/checkin/checkin_controller.dart';
import 'package:wayu/features/checkin/qr_scan_sheet.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// 체크인 화면 — 라이트 AR과 QR **두 경로를 동급으로** 제공한다(규칙 5).
///
/// 규칙 2에 따라 ARCore/ARKit을 쓰지 않는다. "라이트 AR"은 카메라 프리뷰 위에
/// 거리와 방위 화살표를 그리는 자체 구현이다. 카메라 권한이 없으면 프리뷰만
/// 빠지고 거리·화살표·QR은 그대로 동작한다.
class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({
    required this.region,
    required this.checkpoint,
    super.key,
  });

  final Region region;
  final Checkpoint checkpoint;

  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen> {
  late final CheckinTarget _target = (
    regionId: widget.region.id,
    checkpointId: widget.checkpoint.id,
  );

  @override
  void initState() {
    super.initState();
    // 프레임 이후에 시작한다 — build 중 상태 변경을 피한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref
          .read(checkinControllerProvider(_target).notifier)
          .start(region: widget.region, checkpoint: widget.checkpoint);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final AppLocale locale = ref.watch(effectiveLocaleProvider);
    final CheckinState state = ref.watch(checkinControllerProvider(_target));

    return Scaffold(
      appBar: AppBar(title: Text(widget.checkpoint.name.resolve(locale))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // 사용자의 질문은 "체크인 됐나?"다 — 답을 맨 위에 둔다.
          // (AR 뷰를 위에 두면 화면 높이를 넘겨 결과가 스크롤 아래로 밀린다)
          _StatusCard(state: state, l10n: l10n),
          const SizedBox(height: 16),
          _ArView(state: state, l10n: l10n),
          const SizedBox(height: 16),
          // QR은 GPS 상태와 무관하게 항상 같은 자리에 있다 (규칙 5).
          _QrSection(
            region: widget.region,
            checkpoint: widget.checkpoint,
            target: _target,
            locale: locale,
            l10n: l10n,
          ),
          if (state.locationBlocked) ...<Widget>[
            const SizedBox(height: 16),
            _LocationBlockedNotice(state: state, l10n: l10n),
          ],
          if (state.headingUnavailable) ...<Widget>[
            const SizedBox(height: 16),
            _InfoTile(
              icon: Icons.explore_off,
              text: l10n.checkinNoCompass,
            ),
          ],
        ],
      ),
    );
  }
}

/// 라이트 AR 영역. 카메라 프리뷰는 M4 범위에서 **자리와 폴백만** 구현한다 —
/// 실기 카메라 연결은 권한 흐름과 함께 확인해야 하므로 별도 위젯으로 분리했다.
class _ArView extends StatelessWidget {
  const _ArView({required this.state, required this.l10n});

  final CheckinState state;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final CheckinDecision d = state.decision;
    final double? relative = d.relativeBearing;

    // 3:4 비율로 두면 세로 화면에서 높이가 화면을 넘어 아래 내용이 밀린다.
    // 화면 높이의 40%, 최대 320으로 제한한다.
    final double height = math.min(
      320,
      MediaQuery.sizeOf(context).height * 0.4,
    );

    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // 카메라 프리뷰 자리. 권한 거부·미연결 시 이 안내가 남는다.
            Positioned.fill(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.checkinCameraPlaceholder,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ),
            if (relative != null)
              Transform.rotate(
                angle: relative * math.pi / 180,
                child: Icon(
                  Icons.navigation,
                  size: 96,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            if (d.distanceM != null)
              Positioned(
                bottom: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      l10n.checkinDistanceMeters(d.distanceM!.round()),
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state, required this.l10n});

  final CheckinState state;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final CheckinDecision d = state.decision;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final (IconData icon, String message, Color color) = switch (d.outcome) {
      CheckinOutcome.confirmedByGps => (
        Icons.check_circle,
        l10n.checkinConfirmedGps,
        scheme.primary,
      ),
      CheckinOutcome.confirmedByQr => (
        Icons.qr_code_2,
        l10n.checkinConfirmedQr,
        scheme.primary,
      ),
      CheckinOutcome.tooFar => (
        Icons.directions_walk,
        l10n.checkinTooFar(d.requiredRadiusM ?? 0),
        scheme.onSurfaceVariant,
      ),
      CheckinOutcome.gpsUnreliable => (
        Icons.gps_not_fixed,
        l10n.checkinGpsUnreliable(d.accuracyM?.round() ?? 0),
        scheme.error,
      ),
      CheckinOutcome.noFix => (
        Icons.location_searching,
        l10n.checkinNoFix,
        scheme.onSurfaceVariant,
      ),
      CheckinOutcome.qrUnrecognized => (
        Icons.error_outline,
        l10n.checkinQrUnrecognized,
        scheme.error,
      ),
      CheckinOutcome.qrMismatch => (
        Icons.swap_horiz,
        l10n.checkinQrMismatch,
        scheme.error,
      ),
    };

    return Card(
      key: const ValueKey<String>('checkin-status'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Icon(icon, color: color, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    message,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (d.accuracyM != null)
                    Text(
                      l10n.checkinAccuracyMeters(d.accuracyM!.round()),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QrSection extends ConsumerWidget {
  const _QrSection({
    required this.region,
    required this.checkpoint,
    required this.target,
    required this.locale,
    required this.l10n,
  });

  final Region region;
  final Checkpoint checkpoint;
  final CheckinTarget target;
  final AppLocale locale;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.qr_code_scanner),
                const SizedBox(width: 8),
                Text(
                  l10n.checkinQrTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 현장에서 QR을 어디서 찾아야 하는지 — 4로케일 필수 필드
            Text(checkpoint.qrLocationHint.resolve(locale)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey<String>('open-qr-scanner'),
                onPressed: () => _openScanner(context, ref),
                icon: const Icon(Icons.photo_camera),
                label: Text(l10n.checkinQrScanButton),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openScanner(BuildContext context, WidgetRef ref) async {
    final String? scanned = await showQrScanSheet(context);
    if (scanned == null || !context.mounted) {
      return;
    }
    final CheckinController controller = ref.read(
      checkinControllerProvider(target).notifier,
    );
    final CheckinDecision decision = controller.submitScan(scanned);

    if (decision.outcome == CheckinOutcome.qrMismatch) {
      final Checkpoint? other = controller.resolveScan(scanned);
      if (other != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.checkinQrIsForOther(other.name.resolve(locale)),
            ),
          ),
        );
      }
    }
  }
}

class _LocationBlockedNotice extends StatelessWidget {
  const _LocationBlockedNotice({required this.state, required this.l10n});

  final CheckinState state;
  final AppL10n l10n;

  @override
  Widget build(BuildContext context) {
    final String message = switch (state.availability) {
      LocationAvailability.deniedForever => l10n.checkinLocationDeniedForever,
      LocationAvailability.serviceDisabled => l10n.checkinLocationServiceOff,
      _ => l10n.checkinLocationDenied,
    };
    return _InfoTile(
      key: const ValueKey<String>('location-blocked'),
      icon: Icons.location_off,
      text: message,
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
