import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wayu/l10n/generated/app_localizations.dart';

/// QR 스캐너를 시트로 띄우고 읽은 문자열을 돌려준다. 취소하면 null.
///
/// 카메라 권한이 거부되면 스캐너가 오류를 내는데, 그때도 **화면을 닫지 않고
/// 원인을 보여준다** — 사용자가 설정에서 권한을 켠 뒤 다시 시도할 수 있어야 한다.
Future<String?> showQrScanSheet(BuildContext context) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (BuildContext context) => const _QrScanSheet(),
);

class _QrScanSheet extends StatefulWidget {
  const _QrScanSheet();

  @override
  State<_QrScanSheet> createState() => _QrScanSheetState();
}

class _QrScanSheetState extends State<_QrScanSheet> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _handled = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) {
      return; // 한 번만 처리 — 연속 인식으로 화면이 여러 번 닫히지 않게.
    }
    for (final Barcode barcode in capture.barcodes) {
      final String? raw = barcode.rawValue;
      if (raw != null && raw.isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final double height = MediaQuery.sizeOf(context).height * 0.7;

    return SizedBox(
      height: height,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.checkinQrTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('close-qr-scanner'),
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: _error != null
                ? _ScannerError(message: _error!)
                : LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) =>
                        _scanner(context, l10n, c),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _scanner(BuildContext context, AppL10n l10n, BoxConstraints c) {
    // 조준창을 화면 중앙 정사각으로 잡는다. mobile_scanner에 같은 사각형을
    // scanWindow로 넘겨 **보이는 영역과 인식되는 영역을 일치**시킨다 —
    // 프레임 밖의 QR이 인식되면 사용자는 왜 됐는지 알 수 없다.
    final double side = math.min(c.maxWidth, c.maxHeight) * 0.68;
    final Rect window = Rect.fromCenter(
      center: Offset(c.maxWidth / 2, c.maxHeight / 2),
      width: side,
      height: side,
    );

    return MobileScanner(
      controller: _controller,
      onDetect: _onDetect,
      scanWindow: window,
      // 실기에서 프리뷰가 뜨기까지 수십 초 걸리는 것을 확인했다(R-03).
      // 기본값은 빈 위젯이라 사용자에게는 앱이 멈춘 것과 구별되지 않는다.
      placeholderBuilder: (BuildContext context) => _ScannerPlaceholder(
        message: l10n.checkinCameraPreparing,
      ),
      overlayBuilder: (BuildContext context, BoxConstraints _) =>
          _ScanWindowOverlay(window: window, hint: l10n.checkinQrAimHint),
      errorBuilder: (BuildContext context, MobileScannerException error) =>
          _ScannerError(message: _describe(error, l10n)),
    );
  }

  String _describe(MobileScannerException error, AppL10n l10n) =>
      switch (error.errorCode) {
        MobileScannerErrorCode.permissionDenied => l10n.checkinCameraDenied,
        MobileScannerErrorCode.unsupported => l10n.checkinCameraUnsupported,
        _ => l10n.checkinCameraError,
      };
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(Icons.no_photography_outlined, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

/// 카메라가 첫 프레임을 내놓기 전 구간. **비워두지 않는다**(규칙 7).
class _ScannerPlaceholder extends StatelessWidget {
  const _ScannerPlaceholder({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    key: const ValueKey<String>('qr-scanner-preparing'),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

/// 조준 프레임. `scanWindow`와 **같은 사각형**을 그린다.
class _ScanWindowOverlay extends StatelessWidget {
  const _ScanWindowOverlay({required this.window, required this.hint});

  final Rect window;
  final String hint;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      key: const ValueKey<String>('qr-scan-window'),
      children: <Widget>[
        Positioned.fromRect(
          rect: window,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: window.bottom + 16,
          child: Text(
            hint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              shadows: <Shadow>[Shadow(blurRadius: 4)],
            ),
          ),
        ),
      ],
    ),
  );
}
