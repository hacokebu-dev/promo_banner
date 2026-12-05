import 'package:flutter_test/flutter_test.dart';
import 'package:promo_banner/promo_banner.dart';

PromoManifest manifest(String campaigns, {int interval = 24}) =>
    PromoManifest.parse('{"version":1,"minIntervalHours":$interval,"campaigns":[$campaigns]}');

String campaign(String id, {String extra = ''}) =>
    '{"id":"$id","image":{"ko":"https://x.com/$id-ko.png","en":"https://x.com/$id-en.png"},'
    '"link":{"ios":"https://apps.apple.com/$id","android":"https://play.google.com/$id"}$extra}';

PromoPick? pick(PromoManifest m, {String app = 'com.a', String platform = 'ios', DateTime? now, PromoHistory? h}) =>
    selectPromo(
      m,
      appId: app,
      platform: platform,
      language: 'en',
      now: now ?? DateTime(2026, 12, 15, 10),
      history: h ?? PromoHistory(),
    );

void main() {
  test('picks image by language and link by platform', () {
    final p = pick(manifest(campaign('a')))!;
    expect(p.imageUrl, 'https://x.com/a-en.png');
    expect(p.linkUrl, 'https://apps.apple.com/a');
    expect(pick(manifest(campaign('a')), platform: 'android')!.linkUrl, 'https://play.google.com/a');
  });

  test('skips campaigns without a link for this platform', () {
    final m = manifest('{"id":"a","image":"https://x.com/a.png","link":{"ios":"https://apps.apple.com/a"}}');
    expect(pick(m, platform: 'android'), isNull);
    expect(pick(m, platform: 'ios'), isNotNull);
  });

  test('respects apps and excludeApps', () {
    final m = manifest(campaign('a', extra: ',"apps":["com.a","com.b"],"excludeApps":["com.b"]'));
    expect(pick(m, app: 'com.a'), isNotNull);
    expect(pick(m, app: 'com.b'), isNull);
    expect(pick(m, app: 'com.c'), isNull);
  });

  test('respects the date range', () {
    final m = manifest(campaign('a', extra: ',"start":"2026-12-20","end":"2026-12-31"'));
    expect(pick(m, now: DateTime(2026, 12, 19)), isNull);
    expect(pick(m, now: DateTime(2026, 12, 20)), isNotNull);
    expect(pick(m, now: DateTime(2027, 1, 1)), isNull);
  });

  test('maxPerDay resets the next day, maxTotal does not', () {
    final m = manifest(campaign('a', extra: ',"maxPerDay":1,"maxTotal":2'), interval: 0);
    final h = PromoHistory();
    final day1 = DateTime(2026, 12, 15, 9);
    expect(pick(m, now: day1, h: h), isNotNull);
    h.recordShown('a', day1);
    expect(pick(m, now: day1.add(const Duration(hours: 5)), h: h), isNull);
    final day2 = DateTime(2026, 12, 16, 9);
    expect(pick(m, now: day2, h: h), isNotNull);
    h.recordShown('a', day2);
    expect(pick(m, now: DateTime(2026, 12, 17, 9), h: h), isNull);
  });

  test('minIntervalHours applies across all campaigns', () {
    final m = manifest('${campaign('a')},${campaign('b')}', interval: 24);
    final h = PromoHistory()..recordShown('a', DateTime(2026, 12, 15, 9));
    expect(pick(m, now: DateTime(2026, 12, 16, 8), h: h), isNull);
    expect(pick(m, now: DateTime(2026, 12, 16, 9), h: h)!.campaign.id, 'b');
  });

  test('orders by priority, then least seen, then file order', () {
    final m = manifest(
      '${campaign('low', extra: ',"priority":1')},${campaign('high', extra: ',"priority":5')},'
      '${campaign('high2', extra: ',"priority":5')}',
      interval: 0,
    );
    expect(pick(m)!.campaign.id, 'high');
    final h = PromoHistory()..recordShown('high', DateTime(2026, 12, 1));
    expect(pick(m, h: h)!.campaign.id, 'high2');
  });

  test('history survives a JSON round trip and forgets removed campaigns', () {
    final h = PromoHistory()
      ..recordShown('a', DateTime(2026, 12, 15, 9))
      ..recordShown('b', DateTime(2026, 12, 15, 10));
    final back = PromoHistory.fromJson(h.toJson());
    expect(back.shownOn('a', DateTime(2026, 12, 15)), 1);
    expect(back.shownTotal('b'), 1);
    expect(back.lastShownAt, DateTime(2026, 12, 15, 10));
    back.retainOnly(['b']);
    expect(back.shownTotal('a'), 0);
    expect(PromoHistory.fromJson('garbage').records, isEmpty);
  });

  test('hidden campaigns are skipped: one day until midnight, a week through the 7th day', () {
    final m = manifest('${campaign('a')},${campaign('b')}', interval: 0);
    final h = PromoHistory()..hideFor('a', DateTime(2026, 12, 15, 22), days: 1);
    expect(pick(m, now: DateTime(2026, 12, 15, 23, 59), h: h)!.campaign.id, 'b');
    expect(pick(m, now: DateTime(2026, 12, 16, 0, 0), h: h)!.campaign.id, 'a');
    h.hideFor('a', DateTime(2026, 12, 30, 9), days: 7); // 12/30~1/5 숨김, 해를 넘겨도 계산
    expect(pick(m, now: DateTime(2027, 1, 5, 23), h: h)!.campaign.id, 'b');
    expect(pick(m, now: DateTime(2027, 1, 6), h: h)!.campaign.id, 'a');
    final back = PromoHistory.fromJson(h.toJson());
    expect(back.hiddenAt('a', DateTime(2027, 1, 5)), isTrue);
    expect(back.hiddenAt('b', DateTime(2027, 1, 5)), isFalse);
  });
}
