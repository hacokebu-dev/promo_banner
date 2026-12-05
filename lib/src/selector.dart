import 'history.dart';
import 'manifest.dart';

/// 지금 이 앱·기기에 띄울 배너와 그 이미지·링크.
class PromoPick {
  const PromoPick({required this.campaign, required this.imageUrl, required this.linkUrl});

  final PromoCampaign campaign;
  final String imageUrl;
  final String linkUrl;
}

/// 띄울 배너를 고른다. 없으면 null. 순수 함수라 네트워크·저장소 없이 테스트할 수 있다.
///
/// 앱에 걸린 배너는 배치표로 정해진다(앱 → 배너 하나, 없으면 기본값). 그 배너가 아래 중 하나면 띄우지 않는다.
/// 1. "띄우지 않음"이거나 배너가 없다(꺼졌거나 형식 오류 포함).
/// 2. 이 앱 자신을 홍보하는 배너다(`promotes`).
/// 3. 기간 밖이다(`start`·`end`, 기기 날짜 기준).
/// 4. 이 플랫폼에 열 링크가 없다.
/// 5. 오늘 이미 한 번 띄웠다(하루 1번).
/// 6. 사용자가 "오늘 그만 보기"나 "일주일간 열지 않기"를 눌렀고 그 기간 안이다.
PromoPick? selectPromo(
  PromoManifest manifest, {
  required String appId,
  required String platform,
  required String language,
  required DateTime now,
  required PromoHistory history,
}) {
  final c = manifest.bannerFor(appId);
  if (c == null) return null;
  if (c.promotes == appId) return null;
  if (!c.activeOn(now)) return null;
  final link = c.linkFor(platform);
  if (link == null) return null;
  if (history.shownOn(c.id, now) >= 1) return null;
  if (history.hiddenAt(c.id, now)) return null;
  return PromoPick(campaign: c, imageUrl: c.imageFor(language), linkUrl: link);
}
