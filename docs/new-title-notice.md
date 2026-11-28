# O01 새 칭호 알림 팝업

Figma `356:2359` 기준이며 `NewTitleDialog`로 구현한다. 기본 크기는 352×480px,
모서리 24px, 내부 여백 24px다. 기존 Noto Sans KR 작성 폼 글꼴·색상·버튼을 재사용한다.
정적 이미지나 새 의존성은 필요하지 않다. 작은 화면과 글꼴 확대에서는 내용이 스크롤된다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=O01
```

`001`도 같은 미리보기로 인식한다. 로그인·서버 호출 없이 걷기 동호회의 `프로참석러` 예시를
표시한다. `나중에`는 팝업만 닫고, `받은 칭호 보기`는 해당 소속 명함의 받은 활동 칭호 목록으로
이동한다. 시스템 뒤로 가기도 팝업만 닫는다. 바깥 터치로는 닫히지 않는다.
대표 칭호 선택이나 명함 저장은 자동으로 실행하지 않는다.

`showNewTitleDialog(context, groupName: ..., title: ...)`는 재사용 가능한 표시 함수이며
`NewTitleAction.viewTitles` / `later` 또는 뒤로 가기 시 null을 반환한다.
`GroupCardPage.newTitleNotice`에는 membershipId와 titleId를 전달한다. 소속 명함과 실제
받은 칭호 목록의 ID가 일치할 때만 팝업을 표시하고 같은 화면 인스턴스에서는 반복하지 않는다.
칭호 조회 실패 후 다시 불러오기에도 검증을 거쳐 표시할 수 있다.

2026-11-27 가이드에 PUT/DELETE `/api/me/push-token` 및 푸시의
`type=title_awarded`, `membership_id`가 추가됐다. 기기 푸시 설정과 실제 수신은 후속 작업이며
O01 자동 표시는 아직 연결하지 않았다. title_id 포함 여부와 반복 수신/읽음 정책도 확정해야 한다.
일반 실행에서는 기존 칭호 목록을 새 수여 이벤트로 간주하지 않는다. 팝업을 닫는 동작은
서버 읽음 처리나 수여 변경 요청을 보내지 않는다.

`test/new_title_dialog_test.dart`에서 원본 배치, 동호회별 목록 이동, 대표 칭호 보존,
알림 없는 상태, 소속/칭호 불일치, 닫기 및 320px/2배 글꼴을 검증한다.
