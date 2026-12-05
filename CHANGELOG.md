## 0.2.0

- `dismissButton`(`none`·`today`·`week`): 시트 아래 "오늘 그만 보기"·"일주일간 열지 않기" 버튼, 숨긴 배너는 기록해 건너뜀
- 시트 디자인: 손잡이 없앰, 이미지가 시트 폭을 꽉 채움(위 모서리만 둥글게), 버튼 줄은 이미지 아래
- `PromoOutcome.dismissed`, 이벤트 `dismissed_today`·`dismissed_week`

## 0.1.1

- `enabled: false` 캠페인은 건너뛴다(관리 페이지의 켜기/끄기)

## 0.1.0

- promo.json(형식 버전 1) 읽기, 배너 고르기(앱·기간·언어·플랫폼·하루/전체 횟수·간격·우선순위)
- 이미지를 미리 받은 뒤 하단 시트로 표시, 탭하면 외부 링크, 닫기 버튼
- 노출 기록 SharedPreferences 저장
