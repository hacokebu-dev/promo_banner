import 'package:flutter_test/flutter_test.dart';
import 'package:promo_banner/promo_banner.dart';

String banner(String id, {String extra = ''}) =>
    '{"id":"$id","image":{"ko":"https://x.com/$id-ko.png","en":"https://x.com/$id-en.png"},'
    '"link":{"ios":"https://apps.apple.com/$id","android":"https://play.google.com/$id"}$extra}';

PromoManifest manifest(String banners, {String placements = '{"*":"a"}'}) =>
    PromoManifest.parse('{"version":2,"placements":$placements,"banners":[$banners]}');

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
    final p = pick(manifest(banner('a')))!;
    expect(p.imageUrl, 'https://x.com/a-en.png');
    expect(p.linkUrl, 'https://apps.apple.com/a');
    expect(pick(manifest(banner('a')), platform: 'android')!.linkUrl, 'https://play.google.com/a');
  });

  test('each app gets only its own placement', () {
    final m = manifest('${banner('a')},${banner('b')}', placements: '{"*":"a","com.b":"b","com.none":null}');
    expect(pick(m, app: 'com.a')!.campaign.id, 'a');
    expect(pick(m, app: 'com.b')!.campaign.id, 'b');
    expect(pick(m, app: 'com.none'), isNull);
  });

  test('never shows an app its own promotion', () {
    final m = manifest(banner('a', extra: ',"promotes":"com.a"'));
    expect(pick(m, app: 'com.a'), isNull);
    expect(pick(m, app: 'com.other'), isNotNull);
  });

  test('skips banners without a link for this platform', () {
    final m = manifest('{"id":"a","image":"https://x.com/a.png","link":{"ios":"https://apps.apple.com/a"}}');
    expect(pick(m, platform: 'android'), isNull);
    expect(pick(m, platform: 'ios'), isNotNull);
  });

  test('respects the date range', () {
    final m = manifest(banner('a', extra: ',"start":"2026-12-20","end":"2026-12-31"'));
    expect(pick(m, now: DateTime(2026, 12, 19)), isNull);
    expect(pick(m, now: DateTime(2026, 12, 20)), isNotNull);
    expect(pick(m, now: DateTime(2027, 1, 1)), isNull);
  });

  test('has no daily limit: a banner already shown today is picked again', () {
    final m = manifest(banner('a'));
    final h = PromoHistory()
      ..recordShown('a', DateTime(2026, 12, 15, 9))
      ..recordShown('a', DateTime(2026, 12, 15, 10));
    expect(pick(m, now: DateTime(2026, 12, 15, 23), h: h), isNotNull);
  });

  test('hidden banners are skipped: one day until midnight, a week through the 7th day', () {
    final m = manifest(banner('a'));
    final h = PromoHistory()..hideFor('a', DateTime(2026, 12, 15, 22), days: 1);
    expect(pick(m, now: DateTime(2026, 12, 15, 23, 59), h: h), isNull);
    expect(pick(m, now: DateTime(2026, 12, 16, 0, 0), h: h), isNotNull);
    h.hideFor('a', DateTime(2026, 12, 30, 9), days: 7); // 12/30~1/5 숨김, 해를 넘겨도 계산
    expect(pick(m, now: DateTime(2027, 1, 5, 23), h: h), isNull);
    expect(pick(m, now: DateTime(2027, 1, 6), h: h), isNotNull);
  });

  test('history survives a JSON round trip and forgets removed banners', () {
    final h = PromoHistory()
      ..recordShown('a', DateTime(2026, 12, 15, 9))
      ..hideFor('b', DateTime(2026, 12, 15), days: 7);
    final back = PromoHistory.fromJson(h.toJson());
    expect(back.shownOn('a', DateTime(2026, 12, 15)), 1);
    expect(back.hiddenAt('b', DateTime(2026, 12, 20)), isTrue);
    back.retainOnly(['b']);
    expect(back.shownTotal('a'), 0);
    expect(PromoHistory.fromJson('garbage').records, isEmpty);
  });
}
