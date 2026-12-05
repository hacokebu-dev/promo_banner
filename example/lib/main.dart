import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:promo_banner/promo_banner.dart';

/// 시트 모양 미리보기. 배너 이미지는 서버 없이 보려고 앱 안에서 그린다.
/// `--dart-define=PREVIEW=1.5`로 실행하면 켜자마자 그 비율의 시트를 띄운다(스크린샷용).
const _autoPreview = String.fromEnvironment('PREVIEW');
var _autoPreviewDone = false;

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  var _mode = ThemeMode.light;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    themeMode: _mode,
    home: Home(
      dark: _mode == ThemeMode.dark,
      onToggleDark: () => setState(() => _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark),
    ),
  );
}

class Home extends StatelessWidget {
  const Home({super.key, required this.dark, required this.onToggleDark});

  final bool dark;
  final VoidCallback onToggleDark;

  Future<void> _preview(BuildContext context, double ratio, {String? dismissLabel}) async {
    final image = MemoryImage(await _sampleBanner(ratio));
    if (!context.mounted) return;
    final result = await showPromoSheet(
      context,
      image: image,
      aspectRatio: ratio,
      semanticLabel: '홍보 배너, 자세히 보기',
      closeLabel: '닫기',
      dismissLabel: dismissLabel,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('결과: ${result.name}')));
    }
  }

  Future<void> _live(BuildContext context, {bool draft = false}) async {
    final outcome = await PromoBanner.maybeShow(
      context,
      appId: 'com.hacokebu.promo_banner_example',
      language: 'ko',
      // 초안(draft.json)은 앱이 읽지 않는 파일이다. 배포 전 확인용.
      manifestUrl: draft ? Uri.parse('https://hacokebu.com/promo/draft.json') : null,
      store: MemoryPromoStore(), // 미리보기라 매번 처음 보는 것처럼
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('결과: ${outcome.name}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_autoPreview.isNotEmpty && !_autoPreviewDone) {
      _autoPreviewDone = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _preview(
          context,
          double.parse(_autoPreview.split(':')[0]),
          dismissLabel: _autoPreview.split(':').elementAtOrNull(1),
        ),
      );
    }
    return _scaffold(context);
  }

  Widget _scaffold(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('promo_banner'),
      actions: [IconButton(onPressed: onToggleDark, icon: Icon(dark ? Icons.light_mode : Icons.dark_mode))],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton(onPressed: () => _preview(context, 1.5), child: const Text('시트 미리보기 (3:2)')),
        const SizedBox(height: 8),
        FilledButton.tonal(onPressed: () => _preview(context, 1.0), child: const Text('시트 미리보기 (1:1)')),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: () => _preview(context, 1.5, dismissLabel: '오늘 그만 보기'),
          child: const Text('시트 미리보기 (오늘 그만 보기)'),
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: () => _preview(context, 1.5, dismissLabel: '일주일간 열지 않기'),
          child: const Text('시트 미리보기 (일주일간 열지 않기)'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => _live(context), child: const Text('실제 흐름 (hacokebu.com/promo/promo.json)')),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _live(context, draft: true),
          child: const Text('초안 받아 보기 (draft.json, 배포 전 확인)'),
        ),
      ],
    ),
  );
}

/// 1080 폭의 샘플 배너 PNG.
Future<Uint8List> _sampleBanner(double ratio) async {
  const w = 1080.0;
  final h = w / ratio;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Offset(0, 0) & Size(w, h),
    Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w, h), const [Color(0xFF3B5BDB), Color(0xFF9C36B5)]),
  );
  void text(String s, double size, double y, FontWeight weight) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: Colors.white, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 160);
    p.paint(canvas, Offset(80, y));
  }

  text('샘플 배너', 44, h * 0.22, FontWeight.w500);
  text('새 앱이 나왔어요', 96, h * 0.22 + 70, FontWeight.w800);
  text('탭해서 앱스토어에서 보기 →', 44, h - 140, FontWeight.w600);
  final image = await recorder.endRecording().toImage(w.toInt(), h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}
