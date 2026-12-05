import 'package:flutter_test/flutter_test.dart';
import 'package:promo_banner/promo_banner.dart';

const _b = '"image":"https://x.com/a.png","link":"https://x.com"';

void main() {
  group('PromoManifest.parse', () {
    test('reads banners and placements', () {
      final m = PromoManifest.parse('''
{
  "version": 2,
  "appCatalog": [{"id": "com.a", "name": "A"}],
  "placements": {"*": "sleep", "com.xbible.xbible": null, "com.b": "amen"},
  "banners": [{
    "id": "sleep",
    "title": "슬립 바이블 홍보",
    "image": {"ko": "https://hacokebu.com/promo/images/s_ko.webp", "en": "https://hacokebu.com/promo/images/s_en.webp"},
    "link": {"ios": "https://apps.apple.com/app/id1", "default": "https://hacokebu.com"},
    "promotes": "com.hckb.sleepbible",
    "start": "2026-12-10",
    "end": "2027-01-10",
    "aspectRatio": 2,
    "dismissButton": "week"
  }, {"id": "amen", $_b}]
}''');
      expect(m.banners.keys, ['sleep', 'amen']);
      final c = m.banners['sleep']!;
      expect(c.imageFor('en'), endsWith('s_en.webp'));
      expect(c.imageFor('ja'), endsWith('s_ko.webp')); // default 없으면 첫 이미지
      expect(c.linkFor('ios'), 'https://apps.apple.com/app/id1');
      expect(c.linkFor('android'), 'https://hacokebu.com');
      expect(c.promotes, 'com.hckb.sleepbible');
      expect((c.start, c.end), (DateTime(2026, 12, 10), DateTime(2027, 1, 10)));
      expect((c.aspectRatio, c.dismissButton), (2.0, DismissButton.week));
      // 배치: 앱이 있으면 그 값(null은 띄우지 않음), 없으면 기본값
      expect(m.bannerFor('com.b')!.id, 'amen');
      expect(m.bannerFor('com.xbible.xbible'), isNull);
      expect(m.bannerFor('com.new.app')!.id, 'sleep');
    });

    test('no default means apps not in the table show nothing', () {
      final m = PromoManifest.parse('{"version":2,"placements":{"com.a":"x"},"banners":[{"id":"x",$_b}]}');
      expect(m.bannerFor('com.a')!.id, 'x');
      expect(m.bannerFor('com.c'), isNull);
    });

    test('a placement pointing at a missing or disabled banner shows nothing', () {
      final m = PromoManifest.parse(
        '{"version":2,"placements":{"com.a":"gone","com.b":"off"},"banners":[{"id":"off","enabled":false,$_b}]}',
      );
      expect(m.bannerFor('com.a'), isNull);
      expect(m.bannerFor('com.b'), isNull);
      expect(m.knownIds, {'off'});
    });

    test('broken files and other versions show nothing', () {
      expect(PromoManifest.parse('not json').banners, isEmpty);
      expect(PromoManifest.parse('[]').banners, isEmpty);
      expect(PromoManifest.parse('{"banners":[{"id":"a",$_b}]}').banners, isEmpty);
      expect(PromoManifest.parse('{"version":1,"campaigns":[{"id":"a",$_b}]}').banners, isEmpty);
      expect(PromoManifest.parse('{"version":3,"banners":[{"id":"a",$_b}]}').banners, isEmpty);
    });

    test('one bad banner does not hide the others', () {
      final m = PromoManifest.parse('''
{"version":2,"banners":[
  {"id":"no-image","link":"https://x.com"},
  {"id":"http-only","image":"http://x.com/a.png","link":"https://x.com"},
  {"id":"bad-date",$_b,"end":"2026-02-30"},
  {"id":"",$_b},
  "oops",
  {"id":"ok",$_b}
]}''');
      expect(m.banners.keys, ['ok']);
    });

    test('out-of-range values fall back to defaults', () {
      final a = PromoManifest.parse(
        '{"version":2,"banners":[{"id":"a",$_b,"aspectRatio":100,"dismissButton":"never"}]}',
      ).banners['a']!;
      expect(
        (a.aspectRatio, a.dismissButton, a.promotes),
        (PromoCampaign.defaultAspectRatio, DismissButton.none, null),
      );
    });
  });

  test('activeOn compares calendar days and includes the end day', () {
    final c = PromoManifest.parse('{"version":2,"banners":[{"id":"a",$_b,"start":"2026-12-10","end":"2026-12-12"}]}')
        .banners['a']!;
    expect(c.activeOn(DateTime(2026, 12, 9, 23, 59)), isFalse);
    expect(c.activeOn(DateTime(2026, 12, 10, 0, 0)), isTrue);
    expect(c.activeOn(DateTime(2026, 12, 12, 23, 59)), isTrue);
    expect(c.activeOn(DateTime(2026, 12, 13)), isFalse);
  });
}
