import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../design_system/design_system.dart';
import 'card_book_navigation.dart';
import 'card_exchange_repository.dart';

String? scannedExchangeToken(String value) => exchangeToken(value);

String scanCameraErrorMessage(MobileScannerErrorCode code) => switch (code) {
  MobileScannerErrorCode.permissionDenied =>
    '카메라 사용 권한이 필요해요.\n휴대폰 설정에서 카메라 권한을 허용한 뒤 다시 시도해 주세요.',
  MobileScannerErrorCode.unsupported =>
    '사용할 수 있는 카메라가 없어요.\n스마트폰 카메라 연결을 확인해 주세요.',
  _ => '카메라를 시작하지 못했어요.\n다른 앱이 카메라를 사용 중인지 확인해 주세요.',
};

typedef CardScanCameraBuilder =
    Widget Function(BuildContext context, ValueChanged<List<String>> onDetect);

class CardScanPage extends StatefulWidget {
  const CardScanPage({
    super.key,
    this.onScanned,
    this.onShowQr,
    this.cameraBuilder,
  });
  final Future<void> Function(String token)? onScanned;
  final VoidCallback? onShowQr;

  /// Injected preview surface for widget tests; production always uses a camera.
  final CardScanCameraBuilder? cameraBuilder;
  @override
  State<CardScanPage> createState() => _CardScanPageState();
}

class _CardScanPageState extends State<CardScanPage> {
  bool _handling = false;
  String? _message;
  int _cameraGeneration = 0;

  void _showQr() {
    if (widget.onShowQr != null) {
      widget.onShowQr!();
      return;
    }
    final fromQr =
        ModalRoute.of(context)?.settings.arguments is CardScanArguments;
    if (fromQr) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/card-exchange');
    }
  }

  Future<void> _detected(List<String> values) async {
    if (!mounted ||
        _handling ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final nonempty = values.where((v) => v.trim().isNotEmpty).toList();
    if (nonempty.isEmpty) return;
    final ids = nonempty.map(scannedExchangeToken).whereType<String>().toSet();
    if (ids.length != 1) {
      final message = ids.length > 1
          ? '명함 QR을 하나씩 비춰주세요.'
          : '신이어 명함 QR이 아니에요. 상대방의 내 QR 화면을 비춰주세요.';
      if (_message != message) setState(() => _message = message);
      return;
    }
    setState(() {
      _handling = true;
      _message = null;
    });
    // Remove the camera widget and its subscription before opening another view.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      if (widget.onScanned != null) {
        await widget.onScanned!(ids.single);
      } else {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('명함 QR을 읽었어요'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('교환 QR을 확인했어요'),
                const SizedBox(height: 8),
                const Text('공개 명함을 확인하는 단계로 이동할 수 있어요.'),
                const SizedBox(height: 16),
                const Text('명함 확인과 저장 화면은 다음 단계에서 연결됩니다.'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('다시 스캔'),
              ),
            ],
          ),
        );
      }
    } on Object {
      if (mounted) setState(() => _message = '읽은 명함을 처리하지 못했어요. 다시 스캔해 주세요.');
    } finally {
      if (mounted) {
        setState(() {
          _handling = false;
          _cameraGeneration++;
        });
      }
    }
  }

  Widget _guide() => IgnorePointer(
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 288,
          height: 288,
          child: SvgPicture.asset(
            'assets/icons/redesign/qr_scan_guide.svg',
            width: 288,
            height: 288,
          ),
        ),
      ),
    ),
  );

  Widget _cameraError(String message) => ColoredBox(
    color: Colors.black,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: SiniearTypography.formRegular.copyWith(
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => setState(() => _cameraGeneration++),
              child: const Text('다시 시도', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _camera(double size) {
    if (_handling) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: Text('QR을 읽었어요', style: TextStyle(color: Colors.white)),
        ),
      );
    }
    if (widget.cameraBuilder != null) {
      return Stack(
        fit: StackFit.expand,
        children: [widget.cameraBuilder!(context, _detected), _guide()],
      );
    }
    if (!kIsWeb &&
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return _cameraError('스마트폰에서 카메라 스캔을 사용할 수 있어요.');
    }
    return MobileScanner(
      key: ValueKey(_cameraGeneration),
      tapToFocus: true,
      scanWindow: kIsWeb ? null : Rect.fromLTWH(32, 32, size - 64, size - 64),
      onDetect: (capture) => _detected([
        for (final barcode in capture.barcodes)
          if (barcode.format == BarcodeFormat.qrCode &&
              barcode.rawValue != null)
            barcode.rawValue!,
      ]),
      onDetectError: (_, _) {
        if (mounted && !_handling) {
          setState(() => _message = 'QR을 읽지 못했어요. 다시 비춰주세요.');
        }
      },
      placeholderBuilder: (_) => Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          _guide(),
        ],
      ),
      overlayBuilder: (_, _) => _guide(),
      errorBuilder: (_, error) =>
          _cameraError(scanCameraErrorMessage(error.errorCode)),
    );
  }

  Widget _tab(String label, bool selected) => OutlinedButton(
    onPressed: selected ? () {} : _showQr,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(double.infinity, 56),
      padding: const EdgeInsets.all(8),
      textStyle: SiniearTypography.formRegular,
      shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
      backgroundColor: selected ? SiniearColors.tint : SiniearColors.background,
      side: BorderSide(
        color: selected ? SiniearColors.primary : SiniearColors.border,
      ),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: () => returnToCardBook(context),
                    child: const Text(
                      '‹  명함첩으로 돌아가기',
                      style: SiniearTypography.formRegular,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('명함 교환', style: SiniearTypography.formTitle),
                const SizedBox(height: 16),
                if (MediaQuery.textScalerOf(context).scale(16) > 24) ...[
                  _tab('내 QR 보여주기', false),
                  const SizedBox(height: 8),
                  _tab('QR 스캔하기', true),
                ] else
                  Row(
                    children: [
                      Expanded(child: _tab('내 QR 보여주기', false)),
                      const SizedBox(width: 16),
                      Expanded(child: _tab('QR 스캔하기', true)),
                    ],
                  ),
                const SizedBox(height: 16),
                AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: SiniearRadii.control,
                    child: LayoutBuilder(
                      builder: (_, constraints) =>
                          _camera(constraints.maxWidth),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '상대방의 QR을 네모 안에 맞춰주세요',
                  style: SiniearTypography.formRegular,
                ),
                if (_message != null) ...[
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _message!,
                      style: SiniearTypography.formRegular,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: SiniearButton(
                label: 'QR 보여주기',
                formTypography: true,
                onPressed: _showQr,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
