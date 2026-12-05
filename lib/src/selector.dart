import 'history.dart';
import 'manifest.dart';

/// 지금 이 앱·기기에 띄울 배너 하나와 그 이미지·링크.
class PromoPick {
  const PromoPick({required this.campaign, required this.imageUrl, required this.linkUrl});

  final PromoCampaign campaign;
  final String imageUrl;
  final String linkUrl;
}

/// 띄울 배너를 고른다. 없으면 null. 순수 함수라 네트워크·저장소 없이 테스트할 수 있다.
///
/// 규칙(위에서부터 하나라도 걸리면 그 배너는 제외):
/// 1. 마지막 배너를 띄운 뒤 `minIntervalHours`가 지나지 않았으면 아무것도 띄우지 않는다.
/// 2. 이 앱이 대상이 아니다(`apps`·`excludeApps`).
/// 3. 기간 밖이다(`start`·`end`, 기기 날짜 기준).
/// 4. 이 플랫폼에 열 링크가 없다.
/// 5. 오늘 `maxPerDay`번, 또는 모두 합쳐 `maxTotal`번 띄웠다.
/// 6. 사용자가 "오늘 그만 보기"나 "일주일간 열지 않기"를 눌렀고 그 기간 안이다.
/// 남은 배너 중 `priority`가 큰 것, 같으면 덜 본 것, 그것도 같으면 promo.json에서 앞에 있는 것.
PromoPick? selectPromo(
  PromoManifest manifest, {
  required String appId,
  required String platform,
  required String language,
  required DateTime now,
  required PromoHistory history,
}) {
  final last = history.lastShownAt;
  if (last != null && now.difference(last) < Duration(hours: manifest.minIntervalHours)) return null;

  final candidates = <(int, PromoCampaign)>[];
  for (final (i, c) in manifest.campaigns.indexed) {
    if (!c.targets(appId)) continue;
    if (!c.activeOn(now)) continue;
    if (c.linkFor(platform) == null) continue;
    if (history.shownOn(c.id, now) >= c.maxPerDay) continue;
    if (c.maxTotal != null && history.shownTotal(c.id) >= c.maxTotal!) continue;
    if (history.hiddenAt(c.id, now)) continue;
    candidates.add((i, c));
  }
  if (candidates.isEmpty) return null;
  candidates.sort((a, b) {
    final byPriority = b.$2.priority.compareTo(a.$2.priority);
    if (byPriority != 0) return byPriority;
    final bySeen = history.shownTotal(a.$2.id).compareTo(history.shownTotal(b.$2.id));
    if (bySeen != 0) return bySeen;
    return a.$1.compareTo(b.$1);
  });
  final c = candidates.first.$2;
  return PromoPick(campaign: c, imageUrl: c.imageFor(language), linkUrl: c.linkFor(platform)!);
}
