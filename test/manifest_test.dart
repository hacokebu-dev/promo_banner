import 'package:flutter_test/flutter_test.dart';
import 'package:promo_banner/promo_banner.dart';

void main() {
  group('PromoManifest.parse', () {
    test('reads a full campaign', () {
      final m = PromoManifest.parse('''
{
  "version": 1,
  "minIntervalHours": 12,
  "campaigns": [{
    "id": "amenx-launch",
    "image": {"ko": "https://hacokebu.com/promo/images/a_ko.webp", "en": "https://hacokebu.com/promo/images/a_en.webp"},
    "link": {"ios": "https://apps.apple.com/app/id1", "default": "https://hacokebu.com/amenx"},
    "apps": ["*"],
    "excludeApps": ["com.xbible.xbible"],
    "start": "2026-12-10",
    "end": "2027-01-10",
    "maxPerDay": 2,
    "maxTotal": 5,
    "priority": 3,
    "aspectRatio": 2
  }]
}''');
      expect(m.minIntervalHours, 12);
      final c = m.campaigns.single;
      expect(c.id, 'amenx-launch');
      expect(c.imageFor('en'), endsWith('a_en.webp'));
      expect(c.imageFor('ja'), endsWith('a_ko.webp')); // default 없으면 첫 이미지
      expect(c.linkFor('ios'), 'https://apps.apple.com/app/id1');
      expect(c.linkFor('android'), 'https://hacokebu.com/amenx');
      expect(c.targets('com.other.app'), isTrue);
      expect(c.targets('com.xbible.xbible'), isFalse);
      expect(c.start, DateTime(2026, 12, 10));
      expect(c.end, DateTime(2027, 1, 10));
      expect((c.maxPerDay, c.maxTotal, c.priority, c.aspectRatio), (2, 5, 3, 2.0));
    });

    test('a single string image or link means default', () {
      final c = PromoManifest.parse(
        '{"version":1,"campaigns":[{"id":"a","image":"https://x.com/a.png","link":"https://x.com"}]}',
      ).campaigns.single;
      expect(c.imageFor('ko'), 'https://x.com/a.png');
      expect(c.linkFor('ios'), 'https://x.com');
      expect(c.apps, ['*']);
      expect(c.maxPerDay, 1);
    });

    test('broken files and unknown versions show nothing', () {
      expect(PromoManifest.parse('not json').campaigns, isEmpty);
      expect(PromoManifest.parse('[]').campaigns, isEmpty);
      expect(PromoManifest.parse('{"campaigns":[]}').campaigns, isEmpty);
      expect(
        PromoManifest.parse('{"version":2,"campaigns":[{"id":"a","image":"https://x.com/a","link":"https://x.com"}]}')
            .campaigns,
        isEmpty,
      );
    });

    test('one bad campaign does not hide the others', () {
      final m = PromoManifest.parse('''
{"version":1,"campaigns":[
  {"id":"no-image","link":"https://x.com"},
  {"id":"http-only","image":"http://x.com/a.png","link":"https://x.com"},
  {"id":"bad-date","image":"https://x.com/a.png","link":"https://x.com","end":"2026-02-30"},
  {"id":"","image":"https://x.com/a.png","link":"https://x.com"},
  "oops",
  {"id":"off","enabled":false,"image":"https://x.com/a.png","link":"https://x.com"},
  {"id":"ok","enabled":true,"image":"https://x.com/a.png","link":"https://x.com"}
]}''');
      expect(m.campaigns.map((c) => c.id), ['ok']);
    });

    test('out-of-range numbers fall back to defaults', () {
      final c = PromoManifest.parse(
        '{"version":1,"minIntervalHours":-1,"campaigns":[{"id":"a","image":"https://x.com/a","link":"https://x.com",'
        '"maxPerDay":0,"maxTotal":-3,"aspectRatio":100}]}',
      );
      expect(c.minIntervalHours, PromoManifest.defaultMinIntervalHours);
      final a = c.campaigns.single;
      expect((a.maxPerDay, a.maxTotal, a.aspectRatio), (1, null, PromoCampaign.defaultAspectRatio));
    });
  });

  test('activeOn compares calendar days and includes the end day', () {
    final c = PromoManifest.parse(
      '{"version":1,"campaigns":[{"id":"a","image":"https://x.com/a","link":"https://x.com",'
      '"start":"2026-12-10","end":"2026-12-12"}]}',
    ).campaigns.single;
    expect(c.activeOn(DateTime(2026, 12, 9, 23, 59)), isFalse);
    expect(c.activeOn(DateTime(2026, 12, 10, 0, 0)), isTrue);
    expect(c.activeOn(DateTime(2026, 12, 12, 23, 59)), isTrue);
    expect(c.activeOn(DateTime(2026, 12, 13)), isFalse);
  });

  test('dismissButton reads known values and ignores others', () {
    DismissButton read(String v) =>
        PromoManifest.parse('{"version":1,"campaigns":[{"id":"a","image":"https://x.com/a","link":"https://x.com"$v}]}')
            .campaigns
            .single
            .dismissButton;
    expect(read(''), DismissButton.none);
    expect(read(',"dismissButton":"today"'), DismissButton.today);
    expect(read(',"dismissButton":"week"'), DismissButton.week);
    expect(read(',"dismissButton":"never"'), DismissButton.none);
    expect(read(',"dismissButton":"weekly"'), DismissButton.none);
  });
}
