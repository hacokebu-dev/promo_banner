## 0.2.1

- 하루 1번 제한 없앰. 숨기지 않은 배너는 부를 때마다 뜬다("오늘 그만 보기"·"일주일간 열지 않기"로만 멈춘다)
- 시트 뒤 배경을 검정 70%로 고정(전에는 Flutter 기본 54%, 앱 테마에 따라 달라질 수 있었음)
- 고침: 배너 바깥의 어두운 영역을 눌러도 닫히지 않던 문제

## 0.2.0

- promo.json 형식 2판: 배너 목록(`banners`)과 앱별 배치(`placements`)를 나눔. 한 앱에는 배너 하나만, 표에 없는 앱은 기본값(`*`)
- 1판의 `apps`·`excludeApps`·`priority`·`maxPerDay`·`maxTotal`·`minIntervalHours` 없앰. 한 배너는 한 기기에 하루 1번
- `promotes` 앱 자신에게는 띄우지 않음
- `dismissButton`(`none`·`today`·`week`): 시트 아래 "오늘 그만 보기"·"일주일간 열지 않기" 버튼, 숨긴 배너는 기한까지 건너뜀
- 시트 디자인: 손잡이 없앰, 이미지가 시트 폭을 꽉 채움(위 모서리만 둥글게), 버튼 줄은 이미지 아래
- `PromoOutcome.dismissed`, 이벤트 `dismissed_today`·`dismissed_week`
- 예제: 초안(draft.json) 받아 보기

## 0.1.1

- `enabled: false` 캠페인은 건너뛴다(관리 페이지의 켜기/끄기)

## 0.1.0

- promo.json(형식 버전 1) 읽기, 배너 고르기(앱·기간·언어·플랫폼·하루/전체 횟수·간격·우선순위)
- 이미지를 미리 받은 뒤 하단 시트로 표시, 탭하면 외부 링크, 닫기 버튼
- 노출 기록 SharedPreferences 저장
