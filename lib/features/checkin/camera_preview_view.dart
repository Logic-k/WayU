import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// 라이트 AR의 카메라 프리뷰.
///
/// **규칙 2**: ARCore/ARKit을 쓰지 않는다. 여기는 그냥 카메라 화면이고, 거리·방위
/// 오버레이는 [CheckinScreen]이 이 위에 얹는다. 중국 내수 GMS 미탑재 단말에서도
/// `camera` 플러그인은 동작한다(Play Services 무관).
///
/// **프리뷰가 없어도 체크인은 된다**: 카메라 권한 거부·카메라 없음·플러그인 미탑재
/// (위젯 테스트) 모두 [unavailableMessage]를 보여주고 조용히 물러난다. 거리·방위·QR은
/// 그대로 동작한다(규칙 5).
class LiveCameraPreview extends StatefulWidget {
  const LiveCameraPreview({
    required this.preparingMessage,
    required this.unavailableMessage,
    this.enabled = true,
    this.camerasResolver = availableCameras,
    super.key,
  });

  /// false면 카메라를 **놓는다**.
  ///
  /// QR 스캐너가 열릴 때 이걸 false로 내려야 한다. 안 그러면 한 앱이 카메라를
  /// 두 번 열게 되고, 실기에서 UI가 통째로 멈추는 것을 확인했다.
  final bool enabled;

  /// 첫 프레임 전에 보여줄 문구. **비워두지 않는다**(규칙 7 — 빈 화면은 고장과
  /// 구별되지 않는다. QR 시트에서 실제로 겪은 문제다).
  final String preparingMessage;

  /// 카메라를 못 쓸 때의 문구.
  final String unavailableMessage;

  /// 카메라 목록을 얻는 방법. 테스트에서 `() async => <CameraDescription>[]`로
  /// "카메라 없음"을 주입한다 — 플러그인 없이도 폴백 경로를 단정할 수 있다.
  final Future<List<CameraDescription>> Function() camerasResolver;

  @override
  State<LiveCameraPreview> createState() => _LiveCameraPreviewState();
}

enum _PreviewStage { preparing, ready, unavailable }

class _LiveCameraPreviewState extends State<LiveCameraPreview>
    with WidgetsBindingObserver {
  CameraController? _controller;
  _PreviewStage _stage = _PreviewStage.preparing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.enabled) {
      _start();
    }
  }

  @override
  void didUpdateWidget(LiveCameraPreview old) {
    super.didUpdateWidget(old);
    if (old.enabled == widget.enabled) {
      return;
    }
    if (widget.enabled) {
      if (_controller == null) {
        _stage = _PreviewStage.preparing;
        _start();
      }
    } else {
      _stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 컨트롤러를 놓지 않으면 다른 화면(QR 스캐너)이 카메라를 열지 못한다.
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _stop();
      case AppLifecycleState.resumed:
        if (widget.enabled &&
            _controller == null &&
            _stage != _PreviewStage.unavailable) {
          _start();
        }
    }
  }

  void _stop() {
    final CameraController? old = _controller;
    _controller = null;
    old?.dispose();
    if (mounted && _stage == _PreviewStage.ready) {
      setState(() => _stage = _PreviewStage.preparing);
    }
  }

  /// 카메라를 잡는다. [attempt]는 재시도 횟수(0부터).
  ///
  /// **재시도가 필요한 이유**: QR 스캐너를 닫고 돌아오면 스캐너가 카메라를
  /// 아직 완전히 놓지 않은 상태일 수 있다. 그때 `initialize()`가 실패해
  /// "카메라를 쓸 수 없다"로 굳어버렸다(실기 확인). 잠깐 뒤 다시 잡으면 된다.
  static const int _maxAttempts = 3;

  Future<void> _start({int attempt = 0}) async {
    try {
      final List<CameraDescription> cameras = await widget.camerasResolver();
      if (!mounted) {
        return;
      }
      if (cameras.isEmpty) {
        // 카메라가 아예 없는 것은 재시도해도 달라지지 않는다.
        setState(() => _stage = _PreviewStage.unavailable);
        return;
      }
      // 골목의 벽화·안내판을 향해 드는 화면이므로 후면 카메라가 맞다.
      final CameraDescription camera = cameras.firstWhere(
        (CameraDescription c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      // medium이면 골목 규모에서 충분하고 저사양 단말의 발열·지연이 작다.
      // 오버레이만 그리므로 오디오는 필요 없다(권한도 요구하지 않는다).
      final CameraController controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _stage = _PreviewStage.ready;
      });
    } catch (error) {
      // `on CameraException`만 잡으면 안 된다 — 위젯 테스트에서는
      // MissingPluginException이, 단말에서는 PlatformException이 온다.
      // 프리뷰 실패가 체크인 화면을 죽이는 일은 없어야 한다.
      if (!mounted) {
        return;
      }
      if (attempt + 1 < _maxAttempts && widget.enabled) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (mounted && widget.enabled && _controller == null) {
          await _start(attempt: attempt + 1);
        }
        return;
      }
      if (mounted) {
        setState(() => _stage = _PreviewStage.unavailable);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CameraController? controller = _controller;

    final Widget preparing = _PreviewNotice(
      key: const ValueKey<String>('camera-preparing'),
      message: widget.preparingMessage,
      showSpinner: true,
    );

    return switch (_stage) {
      // `initialize()`가 끝나도 **첫 프레임까지는 텍스처가 비어 있다**
      // (에뮬레이터에서 수십 초. 실기 저사양에서도 짧지 않다). 그동안 회색
      // 빈 상자만 보였다 — 그래서 안내를 프리뷰 **뒤에** 깔아둔다. 프레임이
      // 들어오면 텍스처가 위를 덮으므로 저절로 사라진다.
      _PreviewStage.ready when controller != null => Stack(
        fit: StackFit.expand,
        children: <Widget>[preparing, _Cover(controller: controller)],
      ),
      _PreviewStage.ready || _PreviewStage.preparing => preparing,
      _PreviewStage.unavailable => _PreviewNotice(
        key: const ValueKey<String>('camera-unavailable'),
        message: widget.unavailableMessage,
        showSpinner: false,
      ),
    };
  }
}

/// 프리뷰를 상자에 꽉 채운다. [CameraPreview]는 `AspectRatio`를 돌려주므로
/// 그대로 두면 상자 안에서 letterbox가 생긴다(실기에서 QR 시트가 그랬다).
class _Cover extends StatelessWidget {
  const _Cover({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    // previewSize는 센서 기준(가로)이라 세로 화면에서는 뒤집어 넣는다.
    final Size? preview = controller.value.previewSize;
    final double width = preview?.height ?? 3;
    final double height = preview?.width ?? 4;

    return ClipRRect(
      key: const ValueKey<String>('camera-preview'),
      borderRadius: BorderRadius.circular(12),
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: width,
          height: height,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

class _PreviewNotice extends StatelessWidget {
  const _PreviewNotice({
    required this.message,
    required this.showSpinner,
    super.key,
  });

  final String message;
  final bool showSpinner;

  @override
  // **상단 정렬이다.** 가운데 두면 방위 화살표와 겹쳐 둘 다 못 읽는다
  // (실기에서 확인했다 — 화살표는 상자 중앙에 그려진다).
  // 위쪽 56은 _ArView가 맨 위에 얹는 조작 안내 칩을 피하는 여유다.
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showSpinner) ...<Widget>[
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(height: 12),
          ] else ...<Widget>[
            Icon(
              Icons.no_photography_outlined,
              size: 32,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
