# 앱 실행과 개발용 미리보기

실제 앱은 `lib/main.dart`에서 서버 설정과 카카오 로그인을 초기화한다.
로그인 후에는 `lib/app.dart`의 `SiniearApp`을 열며 기본 홈은 N00이다.
신규 가입자는 N00-A에서 프로필을 작성한다.

```powershell
flutter run --dart-define-from-file=config/api.local.json
```

화면 검토용 진입점은 `lib/main_preview.dart`다. 화면 선택 옵션·예시 데이터·검토 경로는
`lib/dev/preview_app.dart`에 있으며 로그인과 서버 요청 없이 메모리 저장소로 실행한다.
실제 앱 진입점은 미리보기 옵션과 개발 화면을 불러오지 않는다.

```powershell
flutter run -t lib/main_preview.dart
flutter run -t lib/main_preview.dart --dart-define=HOME_PREVIEW=true
flutter run -t lib/main_preview.dart --dart-define=MEETINGS_PREVIEW=true
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N03-B
flutter run -t lib/main_preview.dart --dart-define=REDESIGN_PREVIEW=true
flutter run -t lib/main_preview.dart --dart-define=CORE_CONTROLS_PREVIEW=true
flutter run -t lib/main_preview.dart --dart-define=ENCOURAGEMENT_PREVIEW=true
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=R05
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=R07
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=R07-B
```

기본 미리보기는 N00이며 `HOME_PREVIEW=true`는 내일의 참가 일정 예시도 표시한다.
기존 화면 선택 옵션은 유지하되 `-t lib/main_preview.dart`를 함께 지정한다.
`USE_API=false` 옵션과 로그인 소개 문구를 길게 눌러 진입하던 동작은 제거했다.
미리보기에서 수정한 데이터는 앱을 재시작하면 초기화된다.

M01은 모임 미리보기 목록에서 선택한다. 이 검토 화면의 후기 버튼에는 서버 로그인 안내가 표시되며,
R02 작성은 `ENCOURAGEMENT_PREVIEW=true`로 별도 확인한다.

기본 테스트는 캡처 이미지를 저장하지 않는다. 필요한 화면의 캡처 옵션을 켠 경우 확인 후 생성된 PNG를 삭제한다.
테스트 로그·API 조사 JSON·일회성 다운로드 스크립트는 `build/`의 임시 작업 파일이다.
Flutter 빌드 캐시와 앱 리소스인 `assets/`는 이 작업 파일과 구분한다.

이전 홈(`HomePage`·`HomeData`·`ApiHomePage`)과 구형 홈·탐색·내 모임 내비게이션은 삭제했다.
공통 입력창·버튼 검토 화면은 `lib/dev/previews/core_controls_preview.dart`로 옮겨 유지한다.
회원 홈, 첫 방문 홈, 실제 API 연동 및 현재 화면의 기능은 유지한다.

`test/app_entrypoints_test.dart`는 실제 진입점의 개발 코드 참조 여부와 기본 홈·미리보기 진입을 검증한다.
