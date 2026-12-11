# promo_banner

hacokebu.com에 올린 `promo.json`을 읽어, 여러 앱에 **자체 홍보 배너**를 하단 시트로 띄우는 Flutter 공용 패키지.

- 배너는 이미지 한 장이다. 문구·버튼은 이미지에 그려 넣는다. 탭하면 앱스토어나 웹페이지를 연다.
- **한 앱에는 배너가 최대 하나만 걸린다.** 배너 목록과 "앱마다 어떤 배너를 띄울지" 배치표가 따로 있다.
- 배너 내용은 홈페이지(`hckb-website` 저장소의 `public/promo/`)에서 관리 페이지로 고친다. 앱을 다시 내지 않고 바꾸거나 끌 수 있다.
- 이 저장소는 코드만 보관한다. 호스팅하지 않는다. 각 앱이 빌드할 때 가져다 쓴다.

**운영 방법(배너 올리기, 다른 앱에 넣기, 안 뜰 때 확인할 것)은 [MANUAL.md](MANUAL.md)에 있다.**

```
[hacokebu.com/promo/]  ← promo.json(라이브), draft.json(초안), images/ (hckb-website 저장소, GitHub Pages)
        ↑ 앱 실행 중에 받아 감
[Amen X] [앱 B] [앱 C] …
        ↑ 빌드할 때 이 패키지를 넣음
[promo_banner]  ← 이 저장소
```

## 관리 페이지

**https://hacokebu.com/promo/admin/** (`hckb-website/public/promo/admin/index.html`)

- **앱별 배너** 탭: 앱마다 띄울 배너를 하나 고른다. "기본값" 줄에 고른 배너는 "기본값 따름"인 앱과 새 앱에 뜬다.
- **배너** 탭: 이미지(언어별), 링크, 기간, 닫기 옆 버튼을 만든다.
- **앱 목록** 탭: 앱스토어 ID 숫자만 넣으면 이름·번들 ID·아이콘을 가져온다.
- **임시 저장**은 `draft.json`에만 쓴다. 앱은 읽지 않는다. **배포**를 눌러야 바뀐 점 요약을 확인한 뒤 `promo.json`(라이브)에 반영한다.
- 저장하지 않은 변경은 그 브라우저에 자동 보관된다.
- 저장·배포는 GitHub API로 `hckb-website`에 직접 커밋한다. 처음 한 번 fine-grained 토큰(그 저장소의 Contents 읽기·쓰기)이 필요하다.

## 새 앱에 붙이기 (앱마다 한 번)

그 앱 폴더에서 Claude Code에 "promo_banner 붙여줘"라고 하면 아래를 따른다.

1. `pubspec.yaml`:

   ```yaml
   dependencies:
     promo_banner:
       git:
         url: https://github.com/hacokebu-dev/promo_banner.git
         ref: v0.2.1   # 태그로 고정한다
   ```

2. 첫 화면이 뜬 뒤 한 번 부른다. 온보딩·광고 동의(UMP·ATT)·평점 요청 같은 다른 창과 겹치지 않는 시점이어야 한다.

   ```dart
   import 'package:promo_banner/promo_banner.dart';

   await PromoBanner.maybeShow(
     context,
     appId: 'com.xbible.xbible',        // 관리 페이지 앱 목록의 번들 ID(= iOS 번들 ID). 안드로이드에서도 같은 값.
     language: 'ko',                    // 앱 화면 언어. 'ko'면 버튼이 한국어, 그 밖에는 영어.
     canShow: () => !consentDialogOpen, // 띄우기 직전에 한 번 더 확인 (선택)
     onEvent: (event, banner) => analytics.track('promo_$event', {'banner': banner.id}), // 선택
   );
   ```

3. 관리 페이지 앱 목록에 그 앱이 있는지 확인한다(없으면 앱스토어 ID로 추가). 출시 후 "배너 기능 출시"에 체크한다.
4. 앱 업데이트를 낸다. 그 뒤로는 배너를 바꿔도 앱을 다시 낼 필요가 없다.

주의:

- `appId`는 **iOS 번들 ID 하나로 통일**한다. 안드로이드 패키지 이름이 달라도 같은 값을 넘긴다(예: 스마일 카피 박스는 `com.hckb.smile-copy-box`).
- 이 저장소는 비공개다. 앱을 빌드하는 곳이 `hacokebu-dev`에 접근할 수 있는 GitHub 계정으로 로그인돼 있어야 한다(이 Mac은 됨). Xcode Cloud 같은 외부 빌드 서비스는 접근 권한을 따로 줘야 한다.
- 배포 전 확인: `manifestUrl: Uri.parse('https://hacokebu.com/promo/draft.json')`과 `store: MemoryPromoStore()`를 넘기면 초안을 매번 처음 보는 것처럼 띄운다. 테스트 빌드에서만 쓴다.

동작:

- 오프라인, 3초 안에 응답 없음, 형식 오류, 이미지 실패면 아무것도 하지 않는다. 앱에 오류를 내지 않는다.
- 이미지를 다 받은 뒤에만 띄운다. 하루 횟수 제한은 없다. 사용자가 숨기지 않았으면 부를 때마다 뜬다.
- 결과는 `PromoOutcome`으로 돌려준다: `tapped`, `closed`, `dismissed`, `nothingToShow`, `noManifest`, `imageFailed`, `skipped`, `busy`.
- 분석 이벤트: `shown`, `tapped`, `closed`, `dismissed_today`, `dismissed_week`, `link_failed`.
- 기록(본 횟수·숨김 기한)은 기기의 SharedPreferences `promo_banner.history.v1`에 남는다. 사용자를 식별하는 정보는 없다.

## promo.json 형식 (2판)

라이브 `https://hacokebu.com/promo/promo.json`, 초안 `https://hacokebu.com/promo/draft.json`. 관리 페이지가 쓰므로 직접 고칠 일은 드물다.

```json
{
  "version": 2,
  "placements": {
    "*": "sleepbible-2026-12",
    "com.hckb.crocotooth": "amenx-launch",
    "com.hckb.decibelmaster": null
  },
  "banners": [
    {
      "id": "sleepbible-2026-12",
      "title": "슬립 바이블 연말 홍보",
      "promotes": "com.hckb.sleepbible",
      "image": {
        "ko": "https://hacokebu.com/promo/images/sleepbible-2026-12_ko_20261205.webp",
        "en": "https://hacokebu.com/promo/images/sleepbible-2026-12_en_20261205.webp"
      },
      "aspectRatio": 1.5,
      "link": { "ios": "https://apps.apple.com/app/id6760937136", "default": "https://hacokebu.com" },
      "start": "2026-12-10",
      "end": "2027-01-10",
      "dismissButton": "week"
    }
  ],
  "appCatalog": [
    { "id": "com.xbible.xbible", "name": "Amen X", "ios": "https://apps.apple.com/app/id6838712440", "icon": "https://…", "integrated": true }
  ]
}
```

**`placements`** (앱 → 배너 하나):

- 키는 앱 번들 ID, 값은 배너 `id`. 값이 `null`이면 그 앱에는 띄우지 않는다.
- 표에 없는 앱은 `"*"`(기본값)를 따른다. `"*"`도 없으면 띄우지 않는다.
- 없는 배너나 꺼진 배너를 가리키면 띄우지 않는다.

**`banners[]`**:

| 필드 | 필수 | 뜻 |
|---|---|---|
| `id` | 예 | 배너 이름(영문 소문자). 기기의 노출·숨김 기록을 이 이름으로 센다. 바꾸면 새 배너로 본다. |
| `enabled` | | `false`면 띄우지 않는다(보관만). 기본 `true`. |
| `image` | 예 | 언어 코드(`ko`, `en` …) → 이미지 주소. 맞는 언어가 없으면 `default`, 그것도 없으면 첫 이미지. 문자열 하나만 써도 된다. |
| `aspectRatio` | | 이미지 가로÷세로. 기본 1.5(1080×720). |
| `link` | 예 | `ios`, `android`, `default` → 탭했을 때 열 주소. 그 플랫폼 주소도 `default`도 없으면 그 기기에는 띄우지 않는다. |
| `promotes` | | 홍보하는 앱의 번들 ID. 그 앱 자신에게는 띄우지 않는다. |
| `start`, `end` | | `"YYYY-MM-DD"`. 기기 날짜 기준, 두 날 모두 포함. 없으면 제한 없음. 끝나면 이 배너를 고른 모든 앱에서 내려간다. |
| `dismissButton` | | 이미지 아래 닫기 옆 버튼. `"none"`(기본, 닫기만 표시), `"today"`(오늘 그만 보기: 그날 자정까지 숨김), `"week"`(일주일간 열지 않기: 오늘 포함 7일 숨김). 글자는 앱 언어가 한국어면 한국어, 그 밖에는 영어(Not today·Hide for a week·Close). |
| `title`, `memo` | | 관리 페이지용. 앱은 읽지 않는다. |

`appCatalog`(앱 이름·아이콘·스토어 링크·`integrated`)는 관리 페이지만 쓰고 앱은 무시한다.

규칙:

- `version`이 `2`가 아니면 읽지 않는다(형식을 모르는 앱이 잘못 띄우지 않게).
- 주소는 모두 `https://`여야 한다(iOS가 http를 막는다). http 주소는 무시한다.
- 잘못된 배너는 그 배너만 건너뛴다. 날짜 형식 오류, 이미지·링크 없음, 빈 `id`가 여기에 해당한다.

## 배너 이미지

- 1080×720(가로:세로 3:2) 권장. 다른 비율이면 `aspectRatio`를 맞춘다. 관리 페이지는 처음 올린 이미지의 비율로 맞춘다.
- webp 또는 png, 200KB 이하. 관리 페이지가 1080px보다 크면 자동으로 줄인다.
- 이미지가 시트 폭을 꽉 채우고 위 두 모서리가 둥글게(24pt) 잘린다. 모서리 가까이에 중요한 글자를 두지 않는다.
- 이미지와 하단 버튼 줄의 너비는 같다. 높이가 낮은 가로 화면에서는 이미지 비율에 맞춰 시트 너비도 줄어든다.
- 하단의 닫기 버튼이나 배너 밖의 어두운 영역을 탭하면 닫힌다.
- 언어별로 따로 만든다.
- `hckb-website`는 공개 저장소라 올린 이미지와 초안은 누구나 볼 수 있다. 공개 전 배너는 `start`로 노출만 미룬다.

## 개발

```sh
flutter test
flutter analyze
cd example && flutter run   # 시트 모양 미리보기, 라이브·초안 받아 보기
```

변경을 배포할 때는 `pubspec.yaml`의 `version`을 올리고 같은 이름의 태그(`v0.2.1`)를 push한다. 각 앱은 `ref`만 바꾸면 된다.
