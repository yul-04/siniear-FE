# 카카오 로그인 연결

2026-11-25 FE 연동 문서 ZIP의 `index.html`, `account.html`, `openapi.json`을 기준으로 연결했다.
이 문서에는 운영 서버 주소와 카카오 앱 키가 포함되지 않아, 해당 두 값은 백엔드 담당자에게 확인해야 한다.
개인 카카오 계정의 아이디·비밀번호, REST API 키, 클라이언트 시크릿은 프론트 설정에 넣지 않는다.

## 먼저 화면만 보기

```powershell
flutter run -t lib/main_preview.dart
```

로그인 없는 화면 검토는 별도 개발 진입점 `lib/main_preview.dart`에서 실행한다.
실제 로그인 화면에는 미리보기로 이동하는 숨겨진 동작이 없다.
이 모드는 로컬 예시 데이터만 사용하고 서버 계정으로 로그인한 것으로 처리하지 않는다.
M01~M22 검토 목록은 다음 명령으로 확인한다(M17 제외).

```powershell
flutter run -t lib/main_preview.dart --dart-define=MEETINGS_PREVIEW=true
```

## Android 로그인 연결

1. 백엔드와 같은 Kakao Developers 앱의 **네이티브 앱 키**와 최신 공개 API 서버 주소를 받는다.
2. 해당 카카오 앱에서 카카오 로그인을 활성화하고 Android 플랫폼에 다음을 등록한다.
   - 패키지명: `com.example.siniear_fe`
   - 현재 실행에 사용한 서명 인증서의 키 해시(디버그와 배포 서명은 다름)
   - 개발 중 앱이라면 필요한 테스트 계정/팀 멤버 등록도 확인한다.
3. `config/api.local.example.json`을 `config/api.local.json`으로 복사한다. 기존 로컬 파일은 덮어쓰지 않는다.
4. `API_ORIGIN`과 `KAKAO_NATIVE_APP_KEY`의 예시 값을 실제 값으로 바꾸고 실행한다.

```powershell
flutter run --dart-define-from-file=config/api.local.json
```

Android의 `kakao<네이티브 앱 키>://oauth` 스킴은 동일한 Dart 설정에서 Gradle이 읽어 Manifest에 적용한다.
키나 플랫폼 설정이 바뀌면 Hot Reload 대신 앱을 종료하고 다시 `flutter run` 한다.
카카오톡이 설치되지 않은 에뮬레이터에서는 카카오계정 브라우저 로그인을 사용한다.
이때 비밀번호는 카카오 화면에 직접 입력하며 앱/백엔드에 전달하지 않는다.

설치된 Flutter 3.35.1과 호환되는 공식 SDK `kakao_flutter_sdk_user 1.9.7+3`을 사용한다.
Android 리다이렉트 Activity도 설치한 이 버전의 `com.kakao.sdk.flutter.AuthCodeCustomTabsActivity`에 맞췄다.
최신 SDK 2.x 문서의 Activity 이름을 혼용하면 안 된다.

## 로그인 이후 처리

- 홈의 설정 버튼은 로그아웃만 있는 설정 화면으로 이동한다. 로그아웃은
  `POST /api/auth/logout`에 서비스 Bearer 토큰과 `refresh_token` 본문을 보내고,
  기기의 서비스 세션을 삭제해 로그인 화면으로 돌아간다. 서버 통신 실패 시에도
  기기 세션을 삭제한다. 카카오 연결 해제나 회원 탈퇴를 요청하지 않는다.
  로그인하지 않은 독립 디자인 미리보기에서는 로그아웃이 비활성화된다.

- SDK의 카카오 액세스 토큰 → `POST /api/auth/kakao`의 `access_token`.
- 이후 API에는 서버가 반환한 서비스 액세스 토큰을 Bearer 헤더로 사용한다.
- 서비스 액세스/리프레시 토큰은 `flutter_secure_storage`에 한 묶음으로 저장한다. 카카오 토큰을 서비스 토큰으로 저장하지 않는다.
- `GET /api/users/me`의 `senior_id`가 없으면 L03에서 이름을 입력하고 L04에서 지역을 확정한 뒤 `POST /api/seniors`로 프로필을 등록한다. 화면의 이름은 현재 API의 표시 이름 필드인 `nickname`으로 저장한다.
- 지역 선택은 현재 서울특별시 25개 자치구를 제공한다. 지역 목록 API는 문서에 없으며, 다른 시·도는 목록 확장이 필요하다.
- 프로필이 있으면 `GET /api/seniors/{senior_id}`에서 활동 지역을 읽고 기존 앱으로 이동한다.
- 서비스 API의 401은 한 번 갱신하고 원래 요청을 한 번 재시도한다. 동시 요청은 하나의 갱신을 공유하며 작업 헤더·본문을 유지한다.
- 갱신이 401이거나 갱신 후에도 원래 요청이 401이면 저장 세션을 지우고 로그인 화면으로 돌아간다.
- 네트워크 오류는 저장된 세션을 보존하고 재연결을 제공한다.

## iOS

macOS에서 `ios/Flutter/Kakao.local.xcconfig` 파일을 만들고 다음을 지정한다(파일은 Git 제외).

```text
KAKAO_NATIVE_APP_KEY=실제_네이티브_앱_키
```

Dart 설정의 키와 같아야 한다. 해당 카카오 앱에 실제 iOS Bundle ID도 등록한다.
`Info.plist`의 URL scheme과 카카오톡 조회 스킴은 추가했다. iOS 빌드는 Windows에서 검증하지 않았다.

## 개발용 토큰

백엔드가 개발 인증을 허용한 경우에만 다음으로 기존 fixture 계정을 사용한다.
정식 카카오 로그인을 테스트할 때는 `DEV_AUTH`와 `API_TOKEN` 설정을 제거한다.

```powershell
flutter run --dart-define=DEV_AUTH=true --dart-define=DEV_ACCOUNT=member --dart-define=API_ORIGIN=https://실제서버
```

실제 카카오 계정의 동의·로그인 및 운영 서버 토큰 교환은 앱 키·서버 주소를 적용한 뒤 단말에서 확인해야 한다.

참고: [카카오 Flutter 로그인](https://developers.kakao.com/docs/ko/kakaologin/flutter),
[공식 SDK 1.9.7+3 패키지](https://pub.dev/packages/kakao_flutter_sdk_user/versions/1.9.7%2B3).

## L02 로그인 디자인

로그인 전 화면은 Figma L02(187:1523)를 사용한다. 실제 카카오 계정 입력·동의는 버튼을 누른 뒤 SDK에서 진행한다.
소개 카드, 12% 불투명도 선형 로고, 공식 20px 카카오 심볼, Noto Sans KR 서체를 반영했다.
로고와 심볼은 Figma 내보내기 SVG 원본을 로컬에서 사용한다.
처음 이용 안내 문구는 Figma와 같으며, 현재 API의 첫 진입은 닉네임·활동 지역 프로필 등록이다.
별도의 실명 인증 동작을 추가하지 않았다.

이미 저장된 로그인 상태와 무관하게 L02 디자인만 보려면 다음을 사용한다. 미리보기의 로그인 버튼은 비활성이다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=LOGIN_PREVIEW=true
```

## L03·L04 첫 가입 화면

- L03: 카카오 계정 연결 안내, 이름 입력, 활동 지역 진입. 공백 이름을 검사하고 입력한 이름은 화면 이동 후에도 유지한다.
- L04: 시/도·시/군/구 선택 시트를 열고 선택 지역을 미리 보여준다. 뒤로 돌아가도 지역을 유지한다.
- 마지막 **이 지역으로 시작하기**에서만 프로필을 생성한다. 저장 중 중복 입력을 막고, 오류가 나면 이름·지역을 유지한 채 같은 화면에서 재시도할 수 있다.
- 저장 성공 후 서버의 `users/me`와 프로필을 다시 읽고 기존 앱으로 진입한다. 실제 계정에 대한 신규 가입 검증은 단말 로그인이 필요하며, 자동 테스트는 HTTP mock을 사용한다.
- 첫 가입 화면의 이름 입력은 기존 생성 계약대로 `nickname`으로 보낸다. 이후 프로필 수정에서는 변경된 이름을 `name`으로 PATCH할 수 있다. 별도의 실명 인증 성공 상태를 만들어내지 않는다.
- 서울 자치구 코드는 [서울 열린데이터광장의 시군구 코드 기준](https://data.seoul.go.kr/dataList/OA-15379/S/1/datasetView.do)을 사용한다. 전국 지역 데이터나 지역 조회 API를 연결할 때 `ActivityRegion` 목록을 확장한다.

로그인 없이 각 화면을 검토하려면 다음으로 실행한다. 이 모드는 서버에 저장하지 않는다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=ONBOARDING_PREVIEW=3
flutter run -t lib/main_preview.dart --dart-define=ONBOARDING_PREVIEW=4
```

## N00-A 첫 방문 홈

신규 프로필 저장에 성공한 로그인 세션에서는 N00-A로 진입한다. 서버에서 읽은 `nickname`과 선택 지역을 표시한다.
프로필 필드가 비었다는 이유로 기존 회원을 신규 회원으로 추측하지 않는다. 기존 계정의 로그인·세션 복원은 기존 홈으로 진입한다.
가입 성공 여부는 현재 로그인 세션에서만 관리하며 로그아웃 시 초기화한다.

첫 명함 안내 카드·우리 동네 모임 카드·홈 하단 메뉴를 구현했다. 모임 둘러보기와 하단 모임은 기존 M01로 이동한다.
직접 작성은 N02-A, AI 프로필 작성은 대화 화면으로 연결된다.
명함첩·내 프로필은 각 화면으로 이동하고, 설정 화면에서 로그아웃할 수 있다.
로그인 없이 보는 L03·L04 미리보기에서도 완료하면 입력한 이름·지역으로 로컬 N00-A를 표시하며 서버에는 저장하지 않는다.

N00-A만 바로 확인하려면 다음으로 실행한다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=FIRST_VISIT_PREVIEW=true
```
