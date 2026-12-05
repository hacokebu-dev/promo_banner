/// hacokebu.com에 올린 promo.json을 읽어 자체 홍보 배너를 하단 시트로 띄운다.
///
/// ```dart
/// await PromoBanner.maybeShow(
///   context,
///   appId: 'com.xbible.xbible',
///   language: 'ko',
/// );
/// ```
/// 앱에 영향을 주지 않는 것이 첫째 원칙이다. 오프라인·응답 지연·형식 오류·이미지 실패면 조용히 아무것도 하지 않는다.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'src/fetch.dart';
import 'src/history.dart';
import 'src/manifest.dart';
import 'src/selector.dart';
import 'src/sheet.dart';

export 'src/history.dart' show PromoStore, SharedPrefsPromoStore, MemoryPromoStore, PromoHistory;
export 'src/manifest.dart' show PromoManifest, PromoCampaign, DismissButton;
export 'src/selector.dart' show PromoPick, selectPromo;
export 'src/sheet.dart' show PromoSheet, PromoSheetResult, showPromoSheet;

/// 배너를 띄우지 않은 이유, 또는 띄운 결과.
enum PromoOutcome {
  /// 이미 다른 호출이 진행 중이다.
  busy,

  /// promo.json을 받지 못했다(오프라인·시간 초과·서버 오류).
  noManifest,

  /// 조건에 맞는 배너가 없다(대상 앱·기간·플랫폼 링크·숨김).
  nothingToShow,

  /// 이미지를 받지 못했다.
  imageFailed,

  /// 기다리는 동안 화면이 사라졌거나 [PromoBanner.maybeShow]의 `canShow`가 false를 돌려줬다.
  skipped,

  /// 배너를 눌러 링크를 열었다.
  tapped,

  /// 배너를 닫았다.
  closed,

  /// "오늘 그만 보기"나 "일주일간 열지 않기"를 눌렀다.
  dismissed,
}

/// 분석용 알림. [event]는 `shown`, `tapped`, `closed`, `dismissed_today`, `dismissed_week`, `link_failed`.
typedef PromoEventCallback = void Function(String event, PromoCampaign campaign);

class PromoBanner {
  PromoBanner._();

  /// 모든 앱이 함께 쓰는 기본 주소.
  static final defaultManifestUrl = Uri.parse('https://hacokebu.com/promo/promo.json');

  static bool _running = false;

  /// 조건에 맞는 배너가 있으면 하단 시트로 띄운다. 앱 시작 뒤 첫 화면이 뜬 다음에 부른다.
  ///
  /// - [appId]: 이 앱의 번들 ID(promo.json의 `apps`·`excludeApps`와 비교).
  /// - [language]: 앱 화면 언어(ko, en …). 언어별 이미지를 고른다.
  /// - [canShow]: 받기·이미지 준비가 끝나 띄우기 직전에 한 번 더 묻는다. 그 사이 다른 창(광고 동의 등)이 떴으면 false를 돌려준다.
  static Future<PromoOutcome> maybeShow(
    BuildContext context, {
    required String appId,
    required String language,
    Uri? manifestUrl,
    PromoStore? store,
    PromoEventCallback? onEvent,
    bool Function()? canShow,
    @visibleForTesting DateTime Function()? clock,
    @visibleForTesting Future<String?> Function(Uri url)? fetch,
    @visibleForTesting ImageProvider Function(String url)? imageFor,
    @visibleForTesting Future<bool> Function(Uri url)? openLink,
    @visibleForTesting String? platform,
  }) async {
    if (_running) return PromoOutcome.busy;
    _running = true;
    try {
      final now = (clock ?? DateTime.now)();
      final source = await (fetch ?? fetchManifest)(manifestUrl ?? defaultManifestUrl);
      if (source == null) return PromoOutcome.noManifest;
      final manifest = PromoManifest.parse(source);

      final historyStore = store ?? SharedPrefsPromoStore();
      final history = await historyStore.load();
      // 파일이 비었거나 깨졌을 때(받기 오류 등) 기록을 모두 지우지 않게, 배너가 하나라도 적혀 있을 때만 정리한다.
      if (manifest.knownIds.isNotEmpty) history.retainOnly(manifest.knownIds);
      final pick = selectPromo(
        manifest,
        appId: appId,
        platform: platform ?? _platform(),
        language: language,
        now: now,
        history: history,
      );
      if (pick == null) return PromoOutcome.nothingToShow;

      final image = await preloadImage((imageFor ?? NetworkImage.new)(pick.imageUrl));
      if (image == null) return PromoOutcome.imageFailed;
      if (!context.mounted || (canShow != null && !canShow())) return PromoOutcome.skipped;

      // 띄우는 순간 기록한다. 시트가 떠 있는 동안 앱이 꺼져도 횟수가 남는다.
      history.recordShown(pick.campaign.id, now);
      await historyStore.save(history);
      if (!context.mounted) return PromoOutcome.skipped;
      onEvent?.call('shown', pick.campaign);

      final ko = language == 'ko';
      final dismiss = pick.campaign.dismissButton;
      final result = await showPromoSheet(
        context,
        image: image,
        aspectRatio: pick.campaign.aspectRatio,
        semanticLabel: ko ? '홍보 배너, 자세히 보기' : 'Promotion, learn more',
        closeLabel: ko ? '닫기' : 'Close',
        dismissLabel: switch (dismiss) {
          DismissButton.none => null,
          DismissButton.today => ko ? '오늘 그만 보기' : 'Not today',
          DismissButton.week => ko ? '일주일간 열지 않기' : 'Hide for a week',
        },
      );
      if (result == PromoSheetResult.closed) {
        onEvent?.call('closed', pick.campaign);
        return PromoOutcome.closed;
      }
      if (result == PromoSheetResult.dismissed) {
        history.hideFor(pick.campaign.id, (clock ?? DateTime.now)(), days: dismiss == DismissButton.week ? 7 : 1);
        await historyStore.save(history);
        onEvent?.call(dismiss == DismissButton.week ? 'dismissed_week' : 'dismissed_today', pick.campaign);
        return PromoOutcome.dismissed;
      }
      onEvent?.call('tapped', pick.campaign);
      final opened = await (openLink ?? _open)(Uri.parse(pick.linkUrl));
      if (!opened) onEvent?.call('link_failed', pick.campaign);
      return PromoOutcome.tapped;
    } catch (e) {
      // 배너 때문에 앱이 멈추거나 오류 화면이 뜨면 안 된다.
      debugPrint('promo_banner: $e');
      return PromoOutcome.skipped;
    } finally {
      _running = false;
    }
  }

  static String _platform() => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => 'default',
  };

  /// 앱스토어 주소(apps.apple.com)는 앱스토어 앱이, 그 밖의 주소는 브라우저가 연다.
  static Future<bool> _open(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
