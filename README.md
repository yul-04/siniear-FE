# 신이어 Flutter

Figma 디자인의 공통 테마와 위젯을 적용한 Flutter 프로젝트입니다.
로그인 후 홈은 Figma의 `N00 · 홈`입니다. [N00 구현 및 연결 범위](docs/member-home.md)를 참고하세요.
로그인 없이 N00을 보려면 `flutter run --dart-define=HOME_PREVIEW=true`로 실행합니다.
공통 디자인 미리보기는 `/design-system` 경로로 유지합니다.
내 프로필 N01과 수정 N02는 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=N01`로 확인할 수 있습니다.
[프로필 화면과 API 연결 범위](docs/profile-pages.md)를 참고하세요.
AI 대화는 `PROFILE_SCREEN_PREVIEW=N09-A`(시작), `N09`(정리 결과)로 확인합니다.
[대화 재개·인터뷰 API·저장 동작](docs/ai-profile.md)을 참고하세요.
개인 명함 N03-A~C는 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=N03-A`로 확인하며,
[명함 저장과 디자인 코드 대응](docs/personal-card.md)을 참고하세요.
명함 공개 정보 N05는 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=N05`로 확인할 수 있습니다.
[공개 항목과 저장 동작](docs/card-visibility.md)을 참고하세요.
모임 소속 명함은 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=N04`로 확인하며,
`N08`을 지정하면 등록 배지 예시로 열립니다. [모임 소속 명함 연결 범위](docs/group-card.md)를 참고하세요.
모임 명함 꾸미기는 `PROFILE_SCREEN_PREVIEW=N10`(기본 배지) 또는 `N12`(등록 배지),
사진·캐릭터 선택은 `N11`로 확인할 수 있습니다. N11 선택은 돌아온 프로필 수정 화면에서 저장합니다.
새 칭호 알림 팝업은 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=O01`로 확인합니다.
[새 칭호 알림의 연결 범위](docs/new-title-notice.md)를 참고하세요.
신규 가입은 L03 → L04 → N00-A 순서로 연결하며, 첫 방문 홈은 `flutter run --dart-define=FIRST_VISIT_PREVIEW=true`로 확인할 수 있습니다.

M23 배지 관리는 `flutter run --dart-define=BADGE_SCREEN_PREVIEW=M23`로 확인하며,
`M23-1`, `M23-2`는 선택한 이미지 미리보기와 등록 완료 상태입니다.
[배지 관리와 API 연결 범위](docs/club-badge.md)를 참고하세요.

내 QR은 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=Q01`로 확인할 수 있습니다.
카메라 스캔은 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=Q02`로 확인할 수 있습니다.
명함 확인·저장 완료는 `PROFILE_SCREEN_PREVIEW=Q03` / `Q04`로 미리 볼 수 있습니다.
공유할 명함 선택은 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=Q05`로 확인할 수 있습니다.
Q01~Q04는 기존 백엔드의 교환 제안 발급·미리보기·수락 API로 연결됩니다. 미리보기 실행은 로컬 검증용입니다.
QR에는 서버가 발급한 교환 토큰만 담습니다. 상세 계약은 [docs/card-qr.md](docs/card-qr.md)를 참고하세요.

명함첩은 `flutter run --dart-define=PROFILE_SCREEN_PREVIEW=N06`, 받은 명함 상세는
`N07`로 확인합니다. [명함첩·공개 정보·즐겨찾기 API 연결](docs/card-book.md)을 참고하세요.

## 실제 백엔드 연동

2026-11-27 가이드의 주변 검색 API와 칭호 등급을 반영했습니다.
[검색·칭호 연동 범위와 제외 항목](docs/api-search-integration.md)을 참고하세요.

기본 `flutter run`은 카카오 로그인부터 시작합니다. [로그인 연결 설정](docs/kakao-login.md)을 먼저 확인하세요.
디버그 로그인 화면의 상단 소개 문구를 길게 누르거나 `--dart-define=USE_API=false`로 로그인 없이 로컬 화면을 확인할 수 있습니다.
홈 프로필·다음 참가 일정, 번개모임 탐색·검색·상세·작성, 동호회 일정 탐색·승인된 회원 작성,
내 참가 일정·신청·개별 취소를 서버 데이터에 연결했습니다.
목록을 아래로 당겨 새로고침할 수 있습니다. 로딩·빈 목록·연결 오류를 구분하고,
실패했을 때 Figma 예시 데이터를 실제 결과처럼 표시하지 않습니다.

```powershell
flutter run
flutter run --dart-define=DEV_AUTH=true --dart-define=DEV_ACCOUNT=owner
flutter run --dart-define=DEV_AUTH=true --dart-define=DEV_ACCOUNT=other
flutter run --dart-define=DEV_AUTH=true --dart-define=DEV_ACCOUNT=unverified
```

`owner`는 본인이 개설한 그룹의 일정 작성 버튼을 확인하는 용도이며 전역 관리자가 아닙니다.
`member`는 산책 참가 신청 이력과 미신청 독립 모임 추천을 확인하는 용도입니다.
GCP 공동 계정은 기존 `seed_dev` 계정과 다릅니다. 인증에는 `user_id`, 본인 신청·추천 경로에는
`senior_id`를 사용하며 `owner_id`도 `senior_id`와 비교합니다.

주소·지역 표시를 바꾸려면 예시 설정을 복사해 사용합니다. 기존 설정 파일은 덮어쓰지 마세요.
`config/api.local.json`은 Git 추적에서 제외했습니다.

```powershell
Copy-Item config/api.local.example.json config/api.local.json
flutter run --dart-define-from-file=config/api.local.json
```

- `API_ORIGIN`: 공개 서버 origin. `/api`를 붙여도 중복하지 않지만 `/api/health` 전체 주소는 넣지 않습니다.
- `KAKAO_NATIVE_APP_KEY`: 신이어 서비스용 Kakao Developers 앱의 네이티브 앱 키.
- `DEV_AUTH=true`와 `DEV_ACCOUNT`: 개발 인증이 서버에서 활성화된 경우에만 디버그 계정을 선택합니다. 기본값은 비활성입니다.
- `API_REGION_CODE` / `API_REGION_LABEL`: 기본 `11110` / `테스트 지역`. 코드와 화면 표시 이름을 분리합니다.
- 별도 인증 연동 시 `API_TOKEN`, `API_SENIOR_ID`, 선택적으로 `API_USER_ID`를 지정합니다.
  release/profile 실행에는 개발 토큰을 주입하지 않습니다. 카카오 토큰 교환, 서버 토큰 보관·단일 갱신, 첫 프로필 등록을 지원합니다.

UI의 `참가 신청`·`게시하기`·`취소`를 누르면 공유 서버 데이터를 변경합니다.
GET은 커서를 따라 모든 페이지를 읽고, 시각은 UTC 응답을 한국 시간으로 표시하며 생성 시 `+09:00`을 보냅니다.
참가 신청 POST에는 본문 없이 `Idempotency-Key`를 보내며, 응답 유실 시 같은 작업 키로 재시도합니다.
취소 DELETE에는 조회한 version을 `If-Match: "1"` 형태로 보냅니다.
409이면 최신 상태를 읽어 보여주며 취소를 자동 재실행하지 않습니다.
게시 응답이 불확실하면 중복 작성을 막고 목록에서 결과를 확인하도록 안내합니다.

### 현재 API와 디자인의 차이

- 독립 모임에는 관심사 필드가 없어 API 모드의 작성 폼에서는 관심사를 숨깁니다.
  탐색 화면의 키워드는 Figma 배치대로 검색창 위에 표시하고, 누르면 준비 중 안내를 표시합니다.
- 동호회 가입·승인 목록 API는 없어 전체 그룹을 가입한 동호회로 간주하지 않습니다.
  API 모드 동호회 탭은 실제 그룹과 일정을 표시하고, 운영 권한은 그룹 `owner_id`로 확인합니다.
  키워드 아래의 동호회 검색은 준비 중 안내로 연결합니다.
- 댓글 API는 **그룹 게시글**에 대한 API입니다. 일정 상세의 예시 댓글을 여기에 임의 연결하지 않으며
  API 모드에서는 일정 댓글 입력을 숨깁니다. 게시판 화면 연동은 후속 작업입니다.
- 로그인 시 본인 프로필을 조회합니다. 홈 표시 이름 등 기존 화면의 프로필 데이터 바인딩은 별도 연동이 필요합니다.
- 안부전화는 예시 화면임을 표시하며 실제 예약·발신 API에 연결하지 않았습니다.

Figma 예시 데이터로 실행하려면 아래 옵션을 사용합니다. 아래 화면별 설명의 고정 예시 데이터는 이 모드 기준입니다.

```powershell
flutter run --dart-define=USE_API=false
flutter run --dart-define=USE_API=false --dart-define=DEMO_CLUB_LEADER=true
```

### 연동 검증

```powershell
flutter test --no-pub
flutter test --no-pub --dart-define=LIVE_API=true test/api_live_test.dart
```

기본 테스트는 실제 GCP GET 스냅샷과 HTTP mock으로 인증·오류·커서·신청 재시도·버전 취소·작성 필드를 검증합니다.
LIVE_API 테스트는 현재 서버의 GET만 실행하며 공유 데이터를 변경하지 않습니다.
서버 쓰기 동작의 실제 성공 여부는 별도 공유 데이터 테스트가 필요합니다.
브라우저 실행에는 서버 CORS 허용이 필요하며 Android 앱은 브라우저 CORS의 적용 대상이 아닙니다.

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

동호회 가입 승인된 회원은 역할과 관계없이 `＋ 동호회 모임 만들기`를 사용할 수 있습니다.
만들기 버튼은 승인된 가입 동호회 선택 → 동호회 모임 작성으로 연결됩니다.
일반 회원도 동호회 상세에서 바로 작성 화면으로 이동할 수 있습니다.
승인 대기·미가입 동호회는 선택할 수 없으며 예시 저장소에서도 게시 시 가입 승인을 다시 확인합니다.

API 요청에는 앱의 모임장 전용 검사를 적용하지 않고 서버가 최종 생성 권한을 검증합니다.
현재 API에는 일반 회원의 가입·승인 목록 조회가 없어 API 화면에서 확인 가능한 생성 대상은
본인 소유 그룹입니다. 일반 회원 가입 동호회를 API 화면에 표시하려면 해당 목록 계약 연동이 필요합니다.

모임장 예시 계정으로 실행하려면 아래 명령을 사용한 뒤 홈에서 모임 찾기 → 동호회로 이동합니다.

```sh
flutter run --dart-define=USE_API=false --dart-define=DEMO_CLUB_LEADER=true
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

번개모임은 모임 날짜를 한 번 선택하고 다음 줄에서 시작·종료 시간을 선택합니다.
두 시각은 선택한 같은 날짜로 전송하며, 종료 시간이 시작 시간보다 빠르거나 같으면 게시할 수 없습니다.
동호회 작성은 같은 공통 폼의 기존 시작·종료 날짜 선택을 사용합니다.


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

가입 승인된 회원의 동호회 탭에서 `＋ 동호회 모임 만들기`를 눌러 실행합니다.
`flutter run --dart-define=USE_API=false --dart-define=DEMO_CLUB_LEADER=true`로 모임장 예시를 볼 수 있습니다.
`/clubs/select`는 승인된 운영 동호회만 표시하며, 운영하는 동호회가 없으면
16-1 안내에서 번개모임을 만들 수 있습니다. 동호회 찾아보기(18)는 준비 안내로 연결합니다.
`/clubs/create`는 arguments에 동호회 ID를 받습니다.

17은 06과 입력·검증·날짜/시간 선택·취소 확인·실패 재시도를 공유합니다.
선택한 동호회 안내, 회원 전용 문구, 소개 높이 88, 게시 버튼은 17 원본을 따릅니다.
가입 승인 상태는 현재 계정 범위와 예시 저장소에서 다시 확인합니다.
게시 성공 시 선택한 동호회의 목록으로 돌아가고, 번개모임 목록에는 표시하지 않습니다.

현재 계정과 게시 결과는 메모리의 예시 데이터이며 재시작하면 초기화됩니다.
실제 인증·권한 확인·서버 저장은 API 연동 시 서버에서도 구현해야 합니다.
동호회 모임 상세(19)는 후속 화면이며 지금은 기존 요약 보기를 사용합니다.
미리보기: `build/club_selection_preview.png`, `build/club_selection_empty_preview.png`,
`build/club_create_preview.png`.

# 새 디자인 컴포넌트 (Figma 02 페이지)

프로필·명함·새 내비게이션 공통 부품은 [컴포넌트와 이전 코드 정리 기준](docs/redesign-components.md)을 참고한다.
미리보기는 `flutter run --dart-define=REDESIGN_PREVIEW=true --dart-define=USE_API=false`로 실행한다.

## 모임 화면 개편 (M01–M22, M17 제외)

[화면별 변경 및 API 연결 범위](docs/meeting-redesign.md)를 참고하세요.
`flutter run --dart-define=MEETINGS_PREVIEW=true --dart-define=USE_API=false`로 각 화면을 직접 확인할 수 있습니다.

## 첫 프로필 직접 작성

N00-A의 `직접 작성하기`에서 N02-A로 이동합니다. [저장 계약과 사진 선택 안내](docs/manual-profile.md)를 참고하세요.
`flutter run --dart-define=PROFILE_PREVIEW=true`로 로컬 미리보기를 실행할 수 있습니다.
