import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_providers.dart';
import 'package:wayu/data/sensors/location_source.dart';
import 'package:wayu/domain/checkin/checkin_logic.dart';
import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/features/checkin/camera_preview_view.dart';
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
    this.camerasResolver,
    super.key,
  });

  final Region region;
  final Checkpoint checkpoint;

  /// 카메라 목록을 얻는 방법. 테스트에서 "카메라 없음"을 주입한다.
  /// null이면 실제 카메라(`availableCameras`)를 쓴다.
  final Future<List<CameraDescription>> Function()? camerasResolver;

  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen> {
  late final CheckinTarget _target = (
    regionId: widget.region.id,
    checkpointId: widget.checkpoint.id,
  );

  /// QR 스캐너가 떠 있는 동안 true.
  ///
  /// **왜 필요한가**: 라이트 AR 프리뷰와 QR 스캐너가 카메라를 동시에 열면
  /// 실기에서 UI가 통째로 멈춘다(실측). 스캐너가 뜨는 동안 AR 프리뷰가
  /// 카메라를 놓아야 한다. 스캐너를 닫으면 다시 잡는다.
  bool _scannerOpen = false;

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
          _ArView(
            state: state,
            l10n: l10n,
            camerasResolver: widget.camerasResolver,
            cameraEnabled: !_scannerOpen,
          ),
          const SizedBox(height: 16),
          // QR은 GPS 상태와 무관하게 항상 같은 자리에 있다 (규칙 5).
          _QrSection(
            region: widget.region,
            checkpoint: widget.checkpoint,
            target: _target,
            locale: locale,
            l10n: l10n,
            onScannerVisible: (bool visible) {
              if (mounted) {
                setState(() => _scannerOpen = visible);
              }
            },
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

/// 라이트 AR 영역 — 카메라 프리뷰 위에 거리와 방위 화살표를 얹는다(규칙 2).
class _ArView extends StatelessWidget {
  const _ArView({
    required this.state,
    required this.l10n,
    required this.cameraEnabled,
    this.camerasResolver,
  });

  final CheckinState state;
  final AppL10n l10n;

  /// QR 스캐너가 떠 있으면 false — 카메라를 양보한다.
  final bool cameraEnabled;

  /// 테스트에서 "카메라 없음"을 주입하기 위한 통로. 앱에서는 null(=실제 카메라).
  final Future<List<CameraDescription>> Function()? camerasResolver;

  /// 방위 화살표를 그릴지. 목표 위에 서 있으면 방위는 의미가 없다(R-09) —
  /// 0 m에서 북쪽을 가리키는 화살표는 사용자를 헷갈리게 만든다.
  /// 판정 기준은 "이동해서 줄일 수 있는 거리가 GPS 오차보다 큰가"다.
  static bool showsArrow(CheckinDecision d) {
    final double? distance = d.distanceM;
    if (d.relativeBearing == null || distance == null) {
      return false;
    }
    return distance > math.max(d.accuracyM ?? 10, 5);
  }

  @override
  Widget build(BuildContext context) {
    final CheckinDecision d = state.decision;
    final bool arrow = showsArrow(d);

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
            // 프리뷰가 없어도(권한 거부·카메라 없음) 이 위의 오버레이는 그대로다.
            Positioned.fill(
              child: LiveCameraPreview(
                preparingMessage: l10n.checkinCameraPreparing,
                unavailableMessage: l10n.checkinCameraUnavailable,
                enabled: cameraEnabled,
                camerasResolver: camerasResolver ?? availableCameras,
              ),
            ),
            if (arrow)
              Transform.rotate(
                angle: d.relativeBearing! * math.pi / 180,
                child: Icon(
                  Icons.navigation,
                  size: 96,
                  color: Theme.of(context).colorScheme.primary,
                  shadows: const <Shadow>[Shadow(blurRadius: 8)],
                ),
              )
            else if (d.outcome == CheckinOutcome.confirmedByGps ||
                d.outcome == CheckinOutcome.confirmedByQr)
              // 화살표를 지운 자리를 비워두지 않는다 — 도착했음을 명시한다.
              _ArBadge(
                icon: Icons.check_circle,
                label: l10n.checkinArrived,
                color: Theme.of(context).colorScheme.primary,
              ),
            // 조작 안내는 **맨 위**에 둔다 — 가운데에 두면 방위 화살표와 겹쳐
            // 둘 다 읽을 수 없게 된다(실기 확인, R-05).
            if (arrow)
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(
                      l10n.checkinCameraPlaceholder,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            // 카메라 프리뷰 위에 얹히므로 항상 대비가 확보되는 칩으로 그린다.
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

class _ArBadge extends StatelessWidget {
  const _ArBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Icon(
        icon,
        size: 72,
        color: color,
        shadows: const <Shadow>[Shadow(blurRadius: 8)],
      ),
      const SizedBox(height: 4),
      DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      ),
    ],
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state, required this.l10n});

  final CheckinState state;
  final AppL10n l10n;

  /// 스탬프 상태 한 줄. 아직 시도하지 않았으면 null(줄이 없다).
  static String? _stampLine(StampSaveResult? result, AppL10n l10n) =>
      switch (result) {
        null => null,
        StampSaveResult.collected => l10n.stampCollected,
        StampSaveResult.alreadyHad => l10n.stampAlreadyHad,
        StampSaveResult.failed => l10n.stampSaveFailed,
      };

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
                  // 여권에 실제로 남았는지를 말한다. 판정만 통과하고 저장이
                  // 실패했다면 "체크인 완료"는 사실보다 강한 문구가 된다(규칙 7).
                  if (_stampLine(state.stamp, l10n) case final String line)
                    Padding(
                      key: ValueKey<String>('stamp-${state.stamp!.name}'),
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            state.stamp == StampSaveResult.failed
                                ? Icons.sync_problem
                                : Icons.approval,
                            size: 14,
                            color: state.stamp == StampSaveResult.failed
                                ? scheme.error
                                : scheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              line,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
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
    required this.onScannerVisible,
  });

  final Region region;
  final Checkpoint checkpoint;
  final CheckinTarget target;
  final AppLocale locale;
  final AppL10n l10n;

  /// 스캐너가 열리고 닫히는 것을 부모에게 알린다 — AR 카메라를 놓게 하려고.
  final ValueChanged<bool> onScannerVisible;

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
    // AR 프리뷰가 카메라를 놓을 시간을 준 뒤에 스캐너를 띄운다.
    // 동시에 열면 실기에서 UI가 멈춘다(실측).
    onScannerVisible(true);
    final String? scanned;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!context.mounted) {
        return;
      }
      scanned = await showQrScanSheet(context);
    } finally {
      onScannerVisible(false);
    }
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
