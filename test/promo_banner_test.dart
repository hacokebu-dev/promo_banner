import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:promo_banner/promo_banner.dart';

/// 1×1 투명 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUAAXpeqz8AAAAASUVORK5CYII=',
);

const _manifest = '''
{"version":2,"placements":{"*":"promo-1"},"banners":[{"id":"promo-1","image":{"ko":"https://x.com/ko.png","en":"https://x.com/en.png"},
"link":{"ios":"https://apps.apple.com/app/id1","default":"https://hacokebu.com"}}]}''';

/// 시트가 뜰 때까지 기다린다(이미지 해석은 실제 비동기 작업이라 runAsync 안에서 부른다). 5초 넘으면 실패.
Future<void> waitForSheet(WidgetTester tester) async {
  for (var i = 0; i < 250; i++) {
    if (find.byType(PromoSheet).evaluate().isNotEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await tester.pump();
  }
  fail('promo sheet did not appear');
}

void main() {
  late BuildContext ctx;
  late MemoryPromoStore store;
  late List<String> events;
  late List<Uri> opened;

  Future<void> pumpApp(WidgetTester tester) async {
    store = MemoryPromoStore();
    events = [];
    opened = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            ctx = context;
            return const Scaffold(body: Text('home'));
          },
        ),
      ),
    );
  }

  Future<PromoOutcome> show(
    WidgetTester tester, {
    String? manifest = _manifest,
    bool imageOk = true,
    bool Function()? canShow,
  }) => PromoBanner.maybeShow(
    ctx,
    appId: 'com.test',
    language: 'ko',
    platform: 'ios',
    store: store,
    clock: () => DateTime(2026, 12, 15, 10),
    fetch: (_) async => manifest,
    imageFor: (url) => imageOk ? MemoryImage(_png) : MemoryImage(Uint8List(4)),
    openLink: (url) async {
      opened.add(url);
      return true;
    },
    onEvent: (e, c) => events.add('$e:${c.id}'),
    canShow: canShow,
  );

  testWidgets('tapping the banner opens the platform link and records one view', (tester) async {
    await pumpApp(tester);
    late PromoOutcome outcome;
    await tester.runAsync(() async {
      final future = show(tester);
      await waitForSheet(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('홍보 배너, 자세히 보기'));
      await tester.pumpAndSettle();
      outcome = await future;
    });
    expect(outcome, PromoOutcome.tapped);
    expect(opened, [Uri.parse('https://apps.apple.com/app/id1')]);
    expect(events, ['shown:promo-1', 'tapped:promo-1']);
    expect(store.history.shownTotal('promo-1'), 1);
  });

  testWidgets('the close button closes without opening anything, and it shows again on the next call', (tester) async {
    await pumpApp(tester);
    late PromoOutcome first, second;
    await tester.runAsync(() async {
      final future = show(tester);
      await waitForSheet(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('닫기'));
      await tester.pumpAndSettle();
      first = await future;
      final again = show(tester);
      await waitForSheet(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('닫기'));
      await tester.pumpAndSettle();
      second = await again;
    });
    expect(first, PromoOutcome.closed);
    expect(second, PromoOutcome.closed);
    expect(opened, isEmpty);
    expect(events, ['shown:promo-1', 'closed:promo-1', 'shown:promo-1', 'closed:promo-1']);
    expect(store.history.shownTotal('promo-1'), 2);
  });

  for (final dismissLabel in <String?>[null, '오늘 그만 보기']) {
    testWidgets('the landscape image fills the sheet width with dismissLabel=$dismissLabel', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(844, 390);
      tester.view.padding = const FakeViewPadding(left: 47, right: 47, bottom: 21);
      addTearDown(tester.view.reset);
      await pumpApp(tester);

      final result = showPromoSheet(
        ctx,
        image: MemoryImage(_png),
        aspectRatio: 1.5,
        semanticLabel: '홍보 배너',
        closeLabel: '닫기',
        dismissLabel: dismissLabel,
      );
      await tester.pumpAndSettle();

      final sheet = find.byType(PromoSheet);
      final card = tester.getRect(find.descendant(of: sheet, matching: find.byType(Material)));
      final image = tester.getRect(find.descendant(of: sheet, matching: find.byType(Image)));
      expect(card.bottomCenter, const Offset(422, 390));
      expect(card.height, closeTo(390 * 0.8, 0.01));
      expect(image.left, card.left);
      expect(image.right, card.right);
      expect(image.width / image.height, closeTo(1.5, 0.01));
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      final close = find.text('닫기');
      expect(tester.getTopLeft(close).dy, greaterThan(image.bottom));
      if (dismissLabel != null) {
        expect(tester.getTopLeft(find.text(dismissLabel)).dy, greaterThan(image.bottom));
      }

      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(await result, PromoSheetResult.closed);
    });
  }

  for (final (where, spot) in [('above', const Offset(400, 20)), ('beside', const Offset(20, 580))]) {
    testWidgets('tapping the dimmed area $where the banner closes it', (tester) async {
      await pumpApp(tester);
      late PromoOutcome outcome;
      await tester.runAsync(() async {
        final future = show(tester);
        await waitForSheet(tester);
        await tester.pumpAndSettle();
        // 탭한 곳이 배너(흰 시트) 바깥인지 먼저 확인한다.
        final card = tester.getRect(find.descendant(of: find.byType(PromoSheet), matching: find.byType(Material)));
        expect(card.contains(spot), isFalse);
        await tester.tapAt(spot);
        await tester.pumpAndSettle();
        expect(find.byType(PromoSheet), findsNothing);
        outcome = await future;
      });
      expect(outcome, PromoOutcome.closed);
      expect(opened, isEmpty);
    });
  }

  testWidgets('quietly does nothing when offline, broken, or the image fails', (tester) async {
    await pumpApp(tester);
    await tester.runAsync(() async {
      expect(await show(tester, manifest: null), PromoOutcome.noManifest);
      expect(await show(tester, manifest: '{oops'), PromoOutcome.nothingToShow);
      expect(await show(tester, imageOk: false), PromoOutcome.imageFailed);
      expect(await show(tester, canShow: () => false), PromoOutcome.skipped);
    });
    await tester.pump();
    expect(find.byType(PromoSheet), findsNothing);
    expect(events, isEmpty);
    expect(store.history.shownTotal('promo-1'), 0);
  });

  for (final (kind, label, event) in [
    ('week', '일주일간 열지 않기', 'dismissed_week'),
    ('today', '오늘 그만 보기', 'dismissed_today'),
  ]) {
    testWidgets('the "$label" button hides the banner ($kind)', (tester) async {
      await pumpApp(tester);
      final m = _manifest.replaceFirst('"id":"promo-1"', '"id":"promo-1","dismissButton":"$kind"');
      late PromoOutcome outcome;
      await tester.runAsync(() async {
        final future = show(tester, manifest: m);
        await waitForSheet(tester);
        await tester.pumpAndSettle();
        expect(find.text('닫기'), findsOneWidget); // 글자 버튼 줄
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        outcome = await future;
      });
      expect(outcome, PromoOutcome.dismissed);
      expect(opened, isEmpty);
      expect(events, ['shown:promo-1', '$event:promo-1']);
      expect(store.history.hiddenAt('promo-1', DateTime(2026, 12, 15, 23)), isTrue);
      expect(store.history.hiddenAt('promo-1', DateTime(2026, 12, 16, 1)), kind == 'week');
      expect(store.history.hiddenAt('promo-1', DateTime(2026, 12, 21, 23)), kind == 'week');
      expect(store.history.hiddenAt('promo-1', DateTime(2026, 12, 22)), isFalse);
    });
  }
}
