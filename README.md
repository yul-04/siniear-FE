# 신이어 Flutter

Figma의 **02 · 새로운 신이어 — 프로필과 명함** 디자인을 구현한 Flutter 앱입니다.
실제 앱은 카카오 로그인 후 N00 홈으로 진입합니다. 화면 검토용 예시 데이터는 별도 개발 진입점에서 사용합니다.

## 실제 앱 실행

처음 설정할 때만 예시 파일을 복사하고 서버 주소와 카카오 네이티브 앱 키를 입력합니다.
기존 로컬 설정은 덮어쓰지 않습니다.

```powershell
flutter pub get
if (!(Test-Path config/api.local.json)) {
  Copy-Item config/api.local.example.json config/api.local.json
}
flutter run --dart-define-from-file=config/api.local.json
```

- `API_ORIGIN`: 실제 API 서버의 origin. `/api/health` 전체 경로를 넣지 않습니다.
- `KAKAO_NATIVE_APP_KEY`: 서비스의 카카오 네이티브 앱 키.
- `API_REGION_CODE`, `API_REGION_LABEL`: 개발용 기본 지역 설정.
- `config/api.local.json`은 Git 추적에서 제외합니다.

로그인 토큰은 보안 저장소에 보관하고 갱신합니다. Android 카카오 앱 등록과 키 해시 등은
[카카오 로그인 설정](docs/kakao-login.md)을 참고하세요.
개발 계정 인증은 서버의 개발 인증이 활성화되어 있어야 하며, release/profile에서 사용하지 않습니다.

실제 앱에서 작성·참가·취소·저장 버튼을 누르면 서버 데이터가 변경됩니다.
조회 실패를 예시 데이터나 성공 상태로 대체하지 않습니다.

## 로그인 없이 화면 확인

실행 중인 앱을 종료한 뒤 아래 명령으로 다시 실행합니다. 실행 옵션 변경은 핫 리로드로 적용되지 않습니다.

```powershell
flutter run -t lib/main_preview.dart
```

| 확인할 화면 | 위 명령 뒤에 추가할 옵션 |
| --- | --- |
| N00 홈 | `--dart-define=HOME_PREVIEW=true` |
| 첫 방문 홈 | `--dart-define=FIRST_VISIT_PREVIEW=true` |
| M01–M36 모임 화면 목록 | `--dart-define=MEETINGS_PREVIEW=true` |
| N01 내 프로필 | `--dart-define=PROFILE_SCREEN_PREVIEW=N01` |
| N03-A 개인 명함 | `--dart-define=PROFILE_SCREEN_PREVIEW=N03-A` |
| N04 / N08 모임 소속 명함 | `--dart-define=PROFILE_SCREEN_PREVIEW=N04` / `N08` |
| N06 / N07 명함첩·상세 | `--dart-define=PROFILE_SCREEN_PREVIEW=N06` / `N07` |
| N09-A / N09 AI 대화 | `--dart-define=PROFILE_SCREEN_PREVIEW=N09-A` / `N09` |
| Q01–Q05 QR 교환 | `--dart-define=PROFILE_SCREEN_PREVIEW=Q01` 등 |
| R02 응원 후기 작성 | `--dart-define=ENCOURAGEMENT_PREVIEW=true` |
| R05 내 명함의 응원 | `--dart-define=PROFILE_SCREEN_PREVIEW=R05` |
| R07 / R07-B 다른 회원의 응원·빈 상태 | `--dart-define=PROFILE_SCREEN_PREVIEW=R07` / `R07-B` |
| M23 배지 관리 | `--dart-define=BADGE_SCREEN_PREVIEW=M23` |
| 공통 입력창·버튼 | `--dart-define=CORE_CONTROLS_PREVIEW=true` |
| 새 디자인 컴포넌트 | `--dart-define=REDESIGN_PREVIEW=true` |

M01은 모임 화면 목록에서 **M01 · 내 모임 · 메인**을 선택합니다.
M01 검토 화면에는 지난 일정의 미작성·작성 완료 버튼 예시가 있습니다.
R02 작성 흐름은 별도 미리보기로 확인합니다. M01 검토 화면의 버튼에서 R02 예시로 직접 이동하지는 않습니다.

미리보기는 로그인과 서버 쓰기 없이 합성 데이터를 사용하며, 수정 내용은 재실행하면 초기화됩니다.
실제 앱의 `lib/main.dart`와 개발용 `lib/main_preview.dart`는 분리되어 있습니다.
추가 옵션은 [개발 실행 안내](docs/development.md)를 참고하세요.

## 현재 연결된 기능

| 영역 | 동작 |
| --- | --- |
| 로그인·프로필 | 카카오 로그인, 서버 토큰 교환·갱신, 첫 프로필 등록, 프로필·사진 저장, 로그아웃 |
| AI 대화 | 질문·대화 재개, 프로필 정리·저장과 명함 반영, 저장 후 동호회 추천 |
| 명함 | 개인·소속 명함 조회·수정, 공개 항목·스타일 선택, 활동 칭호 선택 |
| 명함첩·QR | 검색·즐겨찾기, 공개 명함 상세, 교환 토큰 발급·스캔·미리보기·수락 |
| 모임 | 탐색·검색·상세·작성, 참가 신청·취소, 내 신청/지난 일정, 댓글·답글 |
| 동호회 | 가입 신청, 승인된 소속의 일정·모임 작성, 운영·회원 승인 관리, 배지 관리 |
| 응원 | R02 작성, R05 본인 수신함, 동호회 회원 선택을 통한 R07/R07-B 조회 |

홈 하단 **모임**은 M01로 진입하며, **모임 찾기**에서 탐색 화면으로 이동합니다.
동호회 모임은 가입 승인된 일반 회원도 작성할 수 있습니다.
설정 화면에는 로그아웃 버튼이 있습니다.

서버 요청의 시각은 시간대가 있는 형식으로 보내고 응답은 한국 시각으로 표시합니다.
참가·응원 작성 등 계약상 멱등키가 필요한 요청은 원래 키로 재시도하며,
참가 취소는 서버에서 받은 버전을 `If-Match`로 전송합니다.

### 응원 조회 범위

- R05: N04/N08의 **동호회에서 받은 응원**에서 이동합니다.
- R07/R07-B: **가입한 동호회 상세 → 회원이 받은 응원 → 회원 선택**에서 이동합니다.
- 전체 태그 합계와 횟수는 수신함의 `tag_counts`를 사용하며 페이지마다 합산하지 않습니다.
- 회원 목록의 `senior_id`로 조회합니다. 명함 ID를 회원 ID로 사용하거나 이름으로 연결하지 않습니다.
- 현재 계약에는 응원 작성자 이름과 받은 명함 ID ↔ 소유자 `senior_id` 연결 정보가 없습니다.
  다른 회원의 사진·칭호·가입일도 회원 목록 응답으로 추정하지 않습니다.
- 새 칭호·등급 상승 알림은 앱 실행·복귀와 사용 중 주기 조회로 표시합니다. 앱이 꺼진 상태의 기기 푸시는 추가 연결이 필요합니다.
  상세 제한과 알려진 서버 이슈는 각 기능 문서를 참고하세요.

## 기능별 문서

| 영역 | 문서 |
| --- | --- |
| 실행·로그인 | [개발 실행](docs/development.md), [카카오 로그인](docs/kakao-login.md) |
| 홈·프로필 | [N00 홈](docs/member-home.md), [프로필 화면](docs/profile-pages.md), [직접 작성](docs/manual-profile.md) |
| AI 대화 | [인터뷰·프로필 저장](docs/ai-profile.md) |
| 명함 | [개인 명함](docs/personal-card.md), [공개 항목](docs/card-visibility.md), [소속 명함·응원](docs/group-card.md) |
| 명함첩·QR | [명함첩](docs/card-book.md), [QR 교환](docs/card-qr.md) |
| 모임·검색 | [모임 화면](docs/meeting-redesign.md), [검색·API 계약](docs/api-search-integration.md) |
| 동호회 운영 | [회원·칭호 관리](docs/club-management.md), [배지 관리](docs/club-badge.md) |
| 디자인·알림 | [공통 컴포넌트](docs/redesign-components.md), [새 칭호 알림](docs/new-title-notice.md) |

## 검증과 리소스 관리

```powershell
flutter analyze
flutter test --no-pub
```

기본 테스트는 모의 API와 로컬 저장소로 동작을 검증하며 실제 계정 간 서버 쓰기를 수행하지 않습니다.
실서버 통합 검증은 테스트 계정과 서버 설정을 별도로 준비해야 합니다.

기본 테스트는 화면 캡처를 저장하지 않습니다. 시각 검증이 필요할 때만 해당 테스트의 캡처 옵션을 켜고,
확인 후 임시 이미지를 삭제합니다. 테스트 로그와 조사 파일은 Git에서 제외된 `build/`에 둡니다.
앱에서 사용하는 이미지·SVG·글꼴은 `assets/`에 있으며, 동적 경로와 미리보기·테스트의 참조까지 확인한 뒤 정리합니다.

공통 디자인은 `SiniearTheme.light`, `SiniearButton`, `SiniearTextField`,
`SiniearGroupCard`와 새 내비게이션을 재사용합니다.
현재 주 색상은 `#166534`, 강조 배경은 `#EFF7EF`이며
세부 토큰은 `lib/design_system/tokens.dart`에서 관리합니다.
