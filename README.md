# 신이어 Flutter

Figma 디자인의 공통 테마와 위젯을 적용한 Flutter 프로젝트입니다.
현재 앱 시작 화면은 Figma의 `01 · 메인 홈`입니다.
공통 디자인 미리보기는 `/design-system` 경로로 유지합니다.

## 메인 홈

[Figma 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=4-340)

인사말·설정, 오늘의 약속, 모임 찾기·안부전화 빠른 메뉴,
추천 모임 카드와 하단 내비게이션을 구현했습니다.
`lib/features/home/home_data.dart`의 `HomeData.sample`은 Figma 예시 데이터입니다.
실제 사용자·날짜·모임 API 연동은 아직 없으며 `HomePage(data: ...)`로 데이터를 교체할 수 있습니다.

내 일정 확인하기와 내 모임 탭은 오늘의 약속 요약을,
추천 모임 카드는 03 모임 상세 및 참가 화면으로 이동합니다.
모임 찾기·더보기·하단 모임 탐색 메뉴는 `/explore` 화면으로 이동합니다.
홈 빠른 메뉴와 각 화면 하단의 안부전화 메뉴는 `/calls`로 이동합니다.
설정은 준비 중 안내를 표시합니다.

휴대폰의 시간·배터리 표시는 운영체제 상태 표시줄을 사용하며,
Figma의 고정된 `9:41` 문구를 앱 안에 복제하지 않습니다.
하단 안전 영역, 작은 화면의 스크롤, 큰 글씨의 세로 카드 배치를 지원합니다.

## 모임 탐색

[Figma 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=4-405)

`02 · 모임 탐색`의 번개모임 탭, 검색창, 전체·산책·취미·운동 필터,
지역 선택, 모임 목록과 만들기 버튼을 구현했습니다.
검색어는 제목·관심사·일시·장소·지역에서 찾으며, 여러 검색 단어는 모두 일치해야 합니다.
관심사·지역 조건도 함께 적용하고, 결과가 없으면 조건 초기화 버튼을 표시합니다.
번개모임 카드를 누르면 해당 모임의 03 상세 및 참가 화면으로 이동합니다.
하단 홈 메뉴와 시스템 뒤로가기는 기존 홈 화면으로 돌아갑니다.

`ExploreData.sample`에는 Figma의 예시 카드 2개와 요약 수치 12개가 있습니다.
기본 상태는 디자인의 12개를 표시하며, 검색·관심사·지역 변경 후에는
로컬 예시 데이터에서 일치하는 카드 수를 표시합니다.
API 연동 시 `meetings`와 `reportedTotal`을 함께 교체해야 합니다.
지역 예시는 동작구·관악구·영등포구이며, 카드 데이터는 동작구에만 있습니다.
동호회 탭은 12번 가입 동호회 모임 화면으로 전환합니다.
번개모임 만들기는 06 작성 화면을 엽니다. 설정·내 모임 등 미구현 화면은 준비 중 안내를 표시합니다.
서버 검색·페이지 추가 로딩과 실제 참가 신청 API는 아직 연결하지 않았습니다.

## 가입 동호회 모임

[Figma 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=53-235)

`12 · 모임 탐색 · 가입 동호회 모임`은 모임 탐색의 동호회 탭에서 열립니다.
`/clubs` 경로에서도 동호회 탭을 바로 열 수 있습니다.
번개모임 검색·관심사·지역과 동호회 필터 상태는 탭을 왕복해도 유지합니다.

전체·걷기 동호회·그림 동호회 필터와 회원 전용 모임 카드 2개를 구현했습니다.
본문은 Noto Sans KR, 카드 최소 높이는 168px이며 일반 회원 화면에 만들기 버튼은 표시하지 않습니다.
모임 카드는 소속 동호회·일정·장소·참여 인원을 포함한 요약 시트를 엽니다.
다른 동호회 검색은 후속 18번 화면의 준비 중 안내로 연결합니다.

`ClubMeetingsData.sample`은 Figma 예시 데이터입니다.
승인된 가입 정보가 있는 동호회의 모임만 목록에 포함하며,
승인 대기·미가입 동호회 모임은 필터와 목록에 표시하지 않습니다.
가입 동호회가 없거나 선택한 동호회의 모임이 없는 상태도 안내합니다.
실제 가입 상태 조회·접근 권한 검증과 모임 API, 전체 상세·참가 신청은 후속 작업입니다.

## 모임장 계정 (12-1)

[Figma 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=76-514)

동호회 가입 정보의 `ClubRole.leader`와 승인 상태로 모임장 화면을 결정합니다.
운영 중인 승인된 동호회가 있으면 16px 구역 간격과 함께
`모임장 계정 · 일정 작성 가능`, `＋ 동호회 모임 만들기`를 표시합니다.
일반 회원과 승인 대기 모임장에게는 작성 버튼을 표시하지 않습니다.

만들기 버튼은 운영 중인 동호회만 대상으로 합니다.
운영 동호회가 하나여도 선택 화면을 거치며, 현재 필터가 운영 동호회면 기본 선택합니다.
여러 운영 동호회 중에서도 선택을 바꿀 수 있습니다.
일반 회원으로 가입한 다른 동호회를 선택해도 해당 동호회의 작성 권한을 부여하지 않습니다.
만들기 버튼은 16번 운영 동호회 선택 → 17번 동호회 모임 작성으로 연결됩니다.
실제 계정 인증과 권한 검증은 서버 연결 시 적용해야 합니다.

모임장 예시 계정으로 실행하려면 아래 명령을 사용한 뒤 홈에서 모임 찾기 → 동호회로 이동합니다.

```sh
flutter run --dart-define=DEMO_CLUB_LEADER=true
```

이 옵션은 `ClubMeetingsData.leaderSample`을 넣는 개발용 미리보기입니다.
실제 계정 데이터는 `SiniearApp(clubData: ...)`로 전달합니다.
기본 실행은 일반 회원 예시를 사용합니다.

## 안부전화 일정 및 기록 (05)

[Figma 05 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=4-598)

다음 전화 일정, 통화 기록, 전체·통화 완료·미응답·통화 실패 상태 필터,
일정 추가 버튼과 기록 없음 상태를 구현했습니다.
통화 요약의 완료·처리 중·실패·없음 상태를 데이터로 구분합니다.
홈과 모임 탐색의 안부전화 메뉴에서 열 수 있으며, 모임 탐색으로 복귀하면 기존 검색 상태를 유지합니다.

전화 일정 관리·반복 일정은 [05-1 반복 전화 일정](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=71-568)을 엽니다.
등록·수정·삭제와 켜기·끄기는 앱 공통 메모리 데이터에 반영되고,
사용 중인 예시 일정 중 가장 빠른 `nextAt`을 다음 전화로 표시합니다.
활성 일정이 없거나 등록 일정이 없을 때도 안내합니다.
다른 화면으로 나갔다 돌아와도 일정 변경이 유지되며 앱을 재시작하면 초기화됩니다.

`CallsData.sample`의 날짜·기록은 Figma에 지정된 고정 예시입니다.
신규·수정 일정은 한국 시간 기준으로 다음 발생 시각을 계산합니다.
실제 발신·예약과 서버 저장은 아직 연결하지 않았으며, 통화 기록은 예시 데이터로 유지됩니다.

## 안부전화 후속 화면 (05-1, 05-2, 05-3, 05-4)

- [05-1 반복 전화 일정](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=71-568): 목록, 사용 여부 변경, 등록·수정·삭제 연결.
- [05-2 전화 일정 설정](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=71-605): 반복 요일 다중 선택, 오전/오후와 시각, 회원정보의 마스킹된 번호, 수신 동의, 일정 사용 여부.
- [05-3 통화 상세 및 요약](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=71-666): 선택한 기록의 날짜·상태·통화 시간과 요약 완료/처리 중/실패/없음 표시.
- [05-4 삭제 확인](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=71-693): 유지하기는 변경 없이 닫고, 삭제는 선택한 일정만 제거하며 통화 기록을 보존.

05의 `전화 일정 관리` 또는 `반복 일정`에서 05-1을 열고, `수정`이나 `＋ 전화 일정 등록`에서 05-2로 이동합니다.
05의 `＋ 전화 일정 추가`에서도 설정 폼을 열 수 있습니다. 통화 기록 카드를 누르면 05-3을 엽니다.
신규 일정의 수신 동의는 기본 해제 상태이며 직접 선택해야 저장됩니다.
요일 없음·미확인 전화번호·동의 누락을 검증하고, 저장 중 중복 요청 및 이탈을 막습니다.
실패 시 설정을 유지하고 재시도할 수 있으며, 수정 후 뒤로가면 취소를 확인합니다.

`CallsController`와 `CallsScope`가 앱 실행 중 상태를 공유합니다.
`CallsData`의 전화번호 확인 값은 회원정보 API를 위한 예시이며, 실제 번호 확인과 수신 동의 검증은 서버 연동이 필요합니다.
실제 전화 발신이나 진행 중 통화 종료는 수행하지 않습니다.

미리보기: `build/call_schedules_preview.png`, `build/call_schedule_form_preview.png`,
`build/call_detail_preview.png`, `build/call_delete_confirmation_preview.png`.

## 모임 상세 및 참가 (03, 03-1, 03-2, 03-3)

[Figma 03 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=4-465)

홈 추천 모임과 번개모임 카드에서 상세 화면을 엽니다.
모임 소개·일정·장소·정원·작성자·댓글과 참가 신청 상태를 한 화면에 구성했습니다.
동호회 전용 모임은 별도 19번 화면의 후속 구현 대상으로 기존 요약 시트를 유지합니다.

신청 전 → 처리 중 → 신청 완료(03-1), 취소 확인(03-3) → 취소 처리 중 → 취소됨(03-2),
다시 신청 흐름을 구현했습니다. 신청 유지·확인 창 닫기는 신청 상태를 바꾸지 않습니다.
저장소 요청 성공 결과로만 상태·참가 인원을 변경하며, 고정 타이머로 성공 처리하지 않습니다.
요청 중 중복 제출을 막고, 실패 시 이전 상태와 입력 내용을 유지합니다.
정원이 찼거나 `isStarted`가 참이면 신청을 막고, 모임 시작 후에는 취소할 수 없습니다.

댓글·답글 등록, 본인 댓글 수정·삭제, 수정됨 표시를 지원합니다.
빈 내용·5000자 초과를 검증하고 타인 댓글 수정·삭제는 예시 저장소에서도 거부합니다.
삭제된 댓글에 답글이 있으면 삭제 안내와 답글을 유지합니다.

현재는 `InMemoryMeetingRepository`가 예시 데이터를 저장합니다.
같은 앱 실행 중 화면을 다시 열어도 모임 ID별 신청·댓글 상태를 유지하며 앱 재실행 시 초기화됩니다.
`SiniearApp(meetingRepository: ...)`에 `MeetingRepository` 구현을 전달해 실제 API로 교체할 수 있습니다.
실제 HTTP·인증·서버 저장은 아직 연결하지 않았으므로 실제 참가 신청이나 댓글 게시가 수행되지는 않습니다.
API 연결 시 등록 성공(POST 200/201), 취소 성공(DELETE 204) 결과를 반영해야 합니다.
고정된 Figma 날짜는 미리보기이며 실제 시작 여부는 API의 참가 가능 상태를 사용해야 합니다.
`/meeting` 경로는 기본 산책 모임의 상세 미리보기를 엽니다.

## 번개모임 작성 (06)

[Figma 06 원본](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=22-167)

번개모임 탐색의 만들기 버튼과 `/meetings/create` 경로에서 작성 화면을 엽니다.
이름·관심사·시작/종료/신청 마감 일시·장소·모집 인원·소개를 입력합니다.
한국어 날짜·시간 선택창을 사용하고, 모집 인원 선택지는 현재 예시로 1~30명을 제공합니다.
모임 지역은 작성 화면을 연 탐색 화면의 선택 지역을 사용합니다.

필수값, 시작이 현재 이후인지, 종료가 시작 이후인지,
마감이 현재 이후이면서 시작을 넘지 않는지, 양수 인원을 검증합니다.
소개는 사용자에게 보이는 글자 단위로 5,000자까지 입력하며 현재 글자 수를 표시합니다.
수정 후 뒤로가기는 작성 취소를 확인하고, 게시 중에는 중복 제출과 이탈을 막습니다.
실패 시 입력을 유지하며, 저장소 성공 결과를 받은 뒤에만 새 모임 상세 화면을 엽니다.

`MeetingRepository.create`와 `createdMeetings`를 통해 기존 예시 저장소에 저장합니다.
게시 후 탐색 목록에도 카드를 추가하고 검색·관심사 필터를 초기화합니다.
동일 앱 실행 중 생성한 모임은 다시 열어도 유지되며 앱 재실행 시 초기화됩니다.
시작·종료·마감 시각과 소개를 보존하고, 생성 시 참가자는 0명이며 작성자를 자동 신청하지 않습니다.
생성된 모임의 마감 이후에는 예시 저장소에서도 참가 신청을 거부합니다.
실제 서버 게시·로그인·좌표 검색 API와 시간대 직렬화는 아직 연결하지 않았습니다.
입력 시각은 한국 표준시 기준으로 취급하며 서버 어댑터 연결 시 명시적 변환이 필요합니다.

## 실행 및 검증

```sh
flutter pub get
flutter run
flutter analyze
flutter test
```

미리보기 PNG를 생성하려면 다음 명령을 사용합니다.

```sh
flutter test --dart-define=CAPTURE_DESIGN_PREVIEW=true
```

출력: `build/home_preview.png`, `build/explore_preview.png`,
`build/club_meetings_preview.png`, `build/club_leader_preview.png`,
`build/calls_preview.png`, `build/call_schedules_preview.png`,
`build/meeting_detail_preview.png`, `build/meeting_confirmed_preview.png`,
`build/meeting_canceled_preview.png`, `build/meeting_cancel_confirmation.png`,
`build/meeting_create_preview.png`,
`build/design_system_preview.png`

## 공통 디자인 사용

```dart
import 'package:siniear_fe/design_system/design_system.dart';

SiniearButton(label: '확인', onPressed: save);
SiniearButton(
  label: '취소',
  variant: SiniearButtonVariant.secondary,
  onPressed: cancel,
);
SiniearTextField(
  label: '모임 이름',
  hintText: '모임 이름을 입력하세요',
  controller: controller,
  validator: validateName,
);
SiniearBottomNavigation(
  selectedDestination: SiniearDestination.home,
  onDestinationSelected: selectDestination,
);
```

`SiniearTheme.light`를 MaterialApp에 지정합니다. 공통 입력창은 Form 검증,
오류/도움말, 비밀번호, 키보드 종류, 여러 줄 입력, 글자 수 제한을 지원합니다.
버튼은 `onPressed: null`로 비활성화하며, `isLoading: true` 동안 중복 입력을 막습니다.
작성 폼 버튼은 `formTypography: true`로 Noto Sans KR를 사용합니다.
내비게이션의 선택 상태와 화면 전환은 호출 화면에서 관리합니다.
미리보기에서는 선택 상태만 변경하며 실제 기능 화면은 후속 구현 대상입니다.

## Figma 기준

[신이어 디자인](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=89-582)

| 항목 | 기준 |
| --- | --- |
| 주 색상 | #1D961B |
| 배경 / 본문 | #FFFFFF / #000000 |
| 강조 배경 / 보조 배경 | #EFF8EE / #F7F8F6 |
| 테두리 / 비선택 메뉴 | #DDE4DC / #818181 |
| 기본 글꼴 | Pretendard Regular 16/24, Medium 24/32, Bold 32/48 |
| 작성 폼 글꼴 | Noto Sans KR Regular 16/24, Medium 24/32, Bold 32/48 |
| 버튼 | 최소 높이 56, 모서리 16 |
| 입력창 | 한 줄 최소 높이 56, 여러 줄 최소 높이 120, 모서리 8 |
| 하단 내비게이션 | 기본 높이 88 + 기기 하단 안전 영역, 아이콘 24 |
| 간격 | 8, 16, 24 |

Figma 노드: 버튼 `3:31`, `3:33`, 입력창 `22:158`,
내비게이션 `4:345`, 타이포그래피 `4:364`.
원본 SVG 14개와 글꼴을 로컬 에셋으로 포함하여 실행 중 다운로드가 필요 없습니다.
기본 크기는 Figma 기준이며, 시스템 글자 확대 시 컨트롤 높이와 줄바꿈이 늘어납니다.
포커스·오류·비활성·로딩 상태는 Figma에 없는 동작을 공통 색상으로 보완한 구현입니다.

글꼴 라이선스: `assets/fonts/Pretendard-LICENSE.txt`, `assets/fonts/NotoSansKR-OFL.txt`.


## 운영 동호회 선택·모임 작성 (16, 16-1, 17)

[Figma 16](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=53-368),
[Figma 17](https://www.figma.com/design/04kcBVydKhMUh9O0s2cP7p/?node-id=53-395).

모임장 계정의 동호회 탭에서 `＋ 동호회 모임 만들기`를 눌러 실행합니다.
`flutter run --dart-define=DEMO_CLUB_LEADER=true`로 모임장 예시를 볼 수 있습니다.
`/clubs/select`는 승인된 운영 동호회만 표시하며, 운영하는 동호회가 없으면
16-1 안내에서 번개모임을 만들 수 있습니다. 동호회 찾아보기(18)는 준비 안내로 연결합니다.
`/clubs/create`는 arguments에 동호회 ID를 받습니다.

17은 06과 입력·검증·날짜/시간 선택·취소 확인·실패 재시도를 공유합니다.
선택한 동호회 안내, 회원 전용 문구, 소개 높이 88, 게시 버튼은 17 원본을 따릅니다.
모임장 권한은 현재 계정 범위와 예시 저장소에서 다시 확인합니다.
게시 성공 시 선택한 동호회의 목록으로 돌아가고, 번개모임 목록에는 표시하지 않습니다.

현재 계정과 게시 결과는 메모리의 예시 데이터이며 재시작하면 초기화됩니다.
실제 인증·권한 확인·서버 저장은 API 연동 시 서버에서도 구현해야 합니다.
동호회 모임 상세(19)는 후속 화면이며 지금은 기존 요약 보기를 사용합니다.
미리보기: `build/club_selection_preview.png`, `build/club_selection_empty_preview.png`,
`build/club_create_preview.png`.
