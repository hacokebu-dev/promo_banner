# promo_banner

hacokebu.com에 올린 `promo.json`을 읽어, 여러 앱에 **자체 홍보 배너**를 하단 시트로 띄우는 Flutter 공용 패키지.

- 배너는 이미지 한 장이다. 문구·버튼은 이미지에 그려 넣는다. 탭하면 앱스토어나 웹페이지를 연다.
- 배너 내용은 홈페이지(`hckb-website` 저장소의 `public/promo/`)에서 관리한다. 앱을 다시 내지 않고 바꾸거나 끌 수 있다.
- 이 저장소는 코드만 보관한다. 호스팅하지 않는다. 각 앱이 빌드할 때 가져다 쓴다.

```
[hacokebu.com/promo/]  ← promo.json, images/ (hckb-website 저장소, GitHub Pages)
        ↑ 앱 실행 중에 받아 감
[Amen X] [앱 B] [앱 C] …
        ↑ 빌드할 때 이 패키지를 넣음
[promo_banner]  ← 이 저장소
```

## 앱에 붙이기

`pubspec.yaml`:

```yaml
dependencies:
  promo_banner:
    git:
      url: https://github.com/hacokebu-dev/promo_banner.git
      ref: v0.2.0   # 태그로 고정한다
```

첫 화면이 뜬 뒤(온보딩·광고 동의 같은 다른 창이 없을 때) 한 번 부른다.

```dart
import 'package:promo_banner/promo_banner.dart';

await PromoBanner.maybeShow(
  context,
  appId: 'com.xbible.xbible',      // 이 앱의 번들 ID
  language: 'ko',                  // 앱 화면 언어
  canShow: () => !consentDialogOpen, // 띄우기 직전에 한 번 더 확인 (선택)
  onEvent: (event, campaign) => analytics.track('promo_$event', {'id': campaign.id}), // 선택
);
```

- 오프라인, 3초 안에 응답 없음, 형식 오류, 이미지 실패면 아무것도 하지 않는다. 앱에 오류를 내지 않는다.
- 이미지를 다 받은 뒤에만 띄운다.
- 결과는 `PromoOutcome`으로 돌려준다: `tapped`, `closed`, `dismissed`, `nothingToShow`, `noManifest`, `imageFailed`, `skipped`, `busy`.
- 분석 이벤트: `shown`, `tapped`, `closed`, `dismissed_today`, `dismissed_week`, `link_failed`.
- 기록(본 횟수·마지막 노출 시각)은 기기의 SharedPreferences `promo_banner.history.v1`에 남는다. 사용자를 식별하는 정보는 없다.

## promo.json 형식

주소: `https://hacokebu.com/promo/promo.json` (`hckb-website/public/promo/promo.json`)

```json
{
  "version": 1,
  "minIntervalHours": 24,
  "campaigns": [
    {
      "id": "amenx-launch-2026-12",
      "image": {
        "ko": "https://hacokebu.com/promo/images/amenx_ko.webp",
        "en": "https://hacokebu.com/promo/images/amenx_en.webp"
      },
      "aspectRatio": 1.5,
      "link": {
        "ios": "https://apps.apple.com/app/id0000000000",
        "android": "https://play.google.com/store/apps/details?id=com.example",
        "default": "https://hacokebu.com"
      },
      "apps": ["*"],
      "excludeApps": ["com.xbible.xbible"],
      "start": "2026-12-10",
      "end": "2027-01-10",
      "maxPerDay": 1,
      "maxTotal": 5,
      "dismissButton": "week",
      "priority": 10
    }
  ]
}
```

| 필드 | 필수 | 뜻 |
|---|---|---|
| `version` | 예 | 형식 버전. 지금은 `1`. 앱이 모르는 더 큰 버전이면 그 앱은 아무것도 띄우지 않는다. |
| `minIntervalHours` | | 어떤 배너든 한 번 띄운 뒤 다음 배너까지 최소 간격(시간). 기본 24. |
| `campaigns[].enabled` | | `false`면 띄우지 않는다(보관만). 기본 `true`. |
| `campaigns[].id` | 예 | 배너 이름. 본 횟수를 이 이름으로 센다. 바꾸면 새 배너로 본다. |
| `image` | 예 | 언어 코드(`ko`, `en` …) → 이미지 주소. 맞는 언어가 없으면 `default`, 그것도 없으면 첫 이미지. 문자열 하나만 써도 된다. |
| `aspectRatio` | | 이미지 가로÷세로. 기본 1.5(1080×720). |
| `link` | 예 | `ios`, `android`, `default` → 탭했을 때 열 주소. 그 플랫폼 주소도 `default`도 없으면 그 기기에는 띄우지 않는다. |
| `apps` | | 띄울 앱의 번들 ID 목록. `["*"]`는 모든 앱(기본). |
| `excludeApps` | | 띄우지 않을 앱. 홍보하는 앱 자신을 넣는다. |
| `start`, `end` | | `"YYYY-MM-DD"`. 기기 날짜 기준, 두 날 모두 포함. 없으면 제한 없음. |
| `maxPerDay` | | 한 기기에 하루 최대 노출. 기본 1. |
| `maxTotal` | | 한 기기에 모두 합쳐 최대 노출. 없으면 제한 없음. |
| `title`, `memo`, `promotes` | | 관리 페이지용 이름·메모·홍보 대상 앱. 앱은 읽지 않는다. |
| `dismissButton` | | 이미지 아래 닫기 옆 버튼. `"none"`(기본, 버튼 줄 없이 이미지 위 ✕), `"today"`(오늘 그만 보기: 그날 끝날 때까지 이 배너 숨김), `"week"`(일주일간 열지 않기: 오늘 포함 7일 동안 이 배너 숨김). 글자는 앱 언어가 한국어면 한국어, 그 밖에는 영어(Not today·Hide for a week·Close). |
| `priority` | | 여러 배너가 조건에 맞으면 큰 값이 먼저. 같으면 덜 본 배너, 그것도 같으면 파일에서 앞의 배너. |

최상위 `appCatalog`(앱 번들 ID·이름·스토어 링크 목록)도 관리 페이지만 쓰고 앱은 무시한다.

규칙:

- 주소는 모두 `https://`여야 한다(iOS가 http를 막는다). http 주소는 무시한다.
- 잘못된 캠페인은 그 캠페인만 건너뛴다. 날짜 형식 오류, 이미지·링크 없음, 빈 `id`가 여기에 해당한다. 다른 배너는 그대로 뜬다.
- 앱을 한 번 켤 때 배너는 최대 하나다.

## 배너 이미지

- 1080×720(가로:세로 3:2) 권장. 다른 비율이면 `aspectRatio`를 맞춘다.
- webp 또는 png, 200KB 이하.
- 이미지가 시트 폭을 꽉 채우고 위 두 모서리가 둥글게(24pt) 잘린다. 모서리 가까이에 중요한 글자를 두지 않는다.
- `dismissButton`이 `none`이면 오른쪽 위 모서리에 닫기(✕) 버튼이 겹친다.
- 언어별로 따로 만든다(`amenx_ko.webp`, `amenx_en.webp`).

## 배너 올리기·바꾸기·내리기

관리 페이지 **https://hacokebu.com/promo/admin/** 에서 한다(`hckb-website/public/promo/admin/index.html`). 직접 고칠 때는 아래 순서다.

1. `hckb-website/public/promo/images/`에 이미지를 넣는다.
2. `hckb-website/public/promo/promo.json`에 캠페인을 추가하거나 고친다.
3. `main`에 push한다. GitHub Actions가 배포한다. 캐시(`max-age=600`) 때문에 늦어도 10분 안에 앱에 반영된다.
4. 내리려면 캠페인을 지우거나 `end`를 지난 날짜로 바꾼다.

`hckb-website`는 공개 저장소라 올린 파일은 누구나 볼 수 있다. 공개 전 배너는 `start`로 노출만 미룬다.

## 개발

```sh
flutter test
flutter analyze
cd example && flutter run   # 시트 모양 미리보기
```

변경을 배포할 때는 `pubspec.yaml`의 `version`을 올리고 같은 이름의 태그(`v0.1.0`)를 push한다. 각 앱은 `ref`만 바꾸면 된다.
