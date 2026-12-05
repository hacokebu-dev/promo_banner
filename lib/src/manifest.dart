import 'dart:convert';

/// hacokebu.com/promo/promo.json 한 파일의 내용(형식 2판).
///
/// 배너 목록(`banners`)과 앱별 배치(`placements`)로 나뉜다. 한 앱에는 배너가 최대 하나만 걸린다.
/// 형식은 README.md의 "promo.json 형식"을 따른다. 알 수 없는 필드는 무시하고,
/// 필수 값이 빠졌거나 잘못된 배너는 그 배너만 건너뛴다(한 항목의 실수로 모든 배너가 멈추지 않게).
class PromoManifest {
  const PromoManifest({required this.banners, required this.placements, this.knownIds = const {}});

  /// 지원하는 형식 버전. 다른 버전의 파일은 읽지 않는다(형식을 모르는 앱이 잘못 띄우지 않게).
  static const supportedVersion = 2;

  /// 배치표에서 "기본값"을 뜻하는 키. 배치표에 없는 앱(새 앱 포함)은 이 배너를 따른다.
  static const defaultKey = '*';

  /// 배너 ID → 배너. 잘못된 배너는 빠져 있다.
  final Map<String, PromoCampaign> banners;

  /// 앱 번들 ID(또는 [defaultKey]) → 배너 ID. 값이 null이면 "띄우지 않음".
  final Map<String, String?> placements;

  /// 파일에 적힌 모든 배너 ID(꺼진 배너 포함). 기기 기록을 정리할 때 이 밖의 기록만 지운다.
  final Set<String> knownIds;

  static const empty = PromoManifest(banners: {}, placements: {});

  /// JSON 문자열을 읽는다. 형식이 깨졌거나 버전이 맞지 않으면 [empty]를 돌려준다.
  factory PromoManifest.parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      return empty;
    }
    if (decoded is! Map<String, dynamic>) return empty;
    if (decoded['version'] != supportedVersion) return empty;
    final list = decoded['banners'];
    final banners = <String, PromoCampaign>{};
    if (list is List) {
      for (final item in list) {
        final c = item is Map<String, dynamic> ? PromoCampaign.tryParse(item) : null;
        if (c != null) banners[c.id] = c;
      }
    }
    final p = decoded['placements'];
    final placements = <String, String?>{
      if (p is Map<String, dynamic>)
        for (final e in p.entries)
          if (e.value == null || e.value is String) e.key: e.value as String?,
    };
    final knownIds = <String>{
      if (list is List)
        for (final item in list)
          if (item is Map<String, dynamic> && item['id'] is String) (item['id'] as String).trim(),
    };
    return PromoManifest(banners: banners, placements: placements, knownIds: knownIds);
  }

  /// 이 앱에 걸린 배너. 배치표에 앱이 있으면 그 값, 없으면 기본값을 따른다.
  /// "띄우지 않음"이거나 배너를 찾을 수 없으면 null.
  PromoCampaign? bannerFor(String appId) {
    final id = placements.containsKey(appId) ? placements[appId] : placements[defaultKey];
    return id == null ? null : banners[id];
  }
}

/// 시트 아래쪽, 닫기 옆에 둘 버튼.
enum DismissButton {
  /// 버튼 없음. 이미지 위 ✕로만 닫는다.
  none,

  /// "오늘 그만 보기": 이 배너를 기기 날짜로 오늘 끝날 때까지 띄우지 않는다.
  today,

  /// "일주일간 열지 않기": 이 배너를 오늘 포함 7일 동안(기기 날짜 기준) 띄우지 않는다.
  week,
}

/// 배너 하나.
class PromoCampaign {
  const PromoCampaign({
    required this.id,
    required this.images,
    required this.links,
    this.promotes,
    this.start,
    this.end,
    this.aspectRatio = defaultAspectRatio,
    this.dismissButton = DismissButton.none,
  });

  /// 이미지 가로:세로 기본값(1080×720).
  static const defaultAspectRatio = 1.5;

  /// 배너 이름(영문 ID). 본 횟수·숨김 기록을 이 이름으로 센다. 바꾸면 새 배너로 본다.
  final String id;

  /// 언어 코드(ko, en …) 또는 `default` → https 이미지 주소.
  final Map<String, String> images;

  /// `ios`, `android`, `default` → 탭했을 때 열 https 주소.
  final Map<String, String> links;

  /// 이 배너가 홍보하는 앱의 번들 ID. 그 앱 자신에게는 띄우지 않는다.
  final String? promotes;

  /// 이 날짜(기기 시간 0시)부터 띄운다. 없으면 바로.
  final DateTime? start;

  /// 이 날짜가 끝날 때까지 띄운다(그날 포함). 없으면 계속.
  final DateTime? end;

  /// 이미지 가로÷세로. 이미지를 받기 전에 시트 높이를 잡는 데 쓴다.
  final double aspectRatio;

  /// 닫기 옆에 둘 버튼. 모르는 값이면 [DismissButton.none].
  final DismissButton dismissButton;

  static PromoCampaign? tryParse(Map<String, dynamic> j) {
    final id = j['id'];
    if (id is! String || id.trim().isEmpty) return null;
    // 관리 페이지에서 끈 배너. 지우지 않고 보관만 한다.
    if (j['enabled'] == false) return null;
    final images = _httpsMap(j['image']);
    final links = _httpsMap(j['link']);
    if (images.isEmpty || links.isEmpty) return null;
    final start = _date(j['start']);
    final end = _date(j['end']);
    if (j['start'] != null && start == null) return null;
    if (j['end'] != null && end == null) return null;
    final ratio = j['aspectRatio'];
    final promotes = j['promotes'];
    final dismiss = DismissButton.values.where((v) => v.name == j['dismissButton']).firstOrNull;
    return PromoCampaign(
      id: id.trim(),
      images: images,
      links: links,
      promotes: promotes is String && promotes.isNotEmpty ? promotes : null,
      start: start,
      end: end,
      aspectRatio: ratio is num && ratio > 0.2 && ratio < 5 ? ratio.toDouble() : defaultAspectRatio,
      dismissButton: dismiss ?? DismissButton.none,
    );
  }

  /// [now](기기 시간)가 기간 안인지. 날짜만 비교한다.
  bool activeOn(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (start != null && today.isBefore(start!)) return false;
    if (end != null && today.isAfter(end!)) return false;
    return true;
  }

  /// 언어에 맞는 이미지. 없으면 `default`, 그것도 없으면 첫 이미지.
  String imageFor(String language) => images[language] ?? images['default'] ?? images.values.first;

  /// 플랫폼(ios, android)에 맞는 링크. 없으면 `default`. 둘 다 없으면 null(이 기기에는 띄우지 않는다).
  String? linkFor(String platform) => links[platform] ?? links['default'];
}

/// 값이 https 주소인 항목만 남긴다(http는 iOS가 막는다).
Map<String, String> _httpsMap(Object? v) {
  if (v is String) return _isHttps(v) ? {'default': v} : const {};
  if (v is! Map) return const {};
  return {
    for (final e in v.entries)
      if (e.key is String && e.value is String && _isHttps(e.value as String)) e.key as String: e.value as String,
  };
}

bool _isHttps(String s) {
  final uri = Uri.tryParse(s);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

/// "2026-12-10" 형식만 받는다.
DateTime? _date(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  if (m == null) return null;
  final date = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  // 2026-02-30 같은 날짜는 받지 않는다.
  if (date.month != int.parse(m[2]!) || date.day != int.parse(m[3]!)) return null;
  return date;
}
