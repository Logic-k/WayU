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
                : MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    errorBuilder:
                        (
                          BuildContext context,
                          MobileScannerException error,
                        ) => _ScannerError(
                          message: _describe(error, l10n),
                        ),
                  ),
          ),
        ],
      ),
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
