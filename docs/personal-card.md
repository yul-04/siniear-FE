# N03-A~C 개인 명함

2026-11-27 Figma `144:675`, `154:659`, `154:681` 기준이다.
세 화면은 같은 `PersonalCardPage`에서 기본형·패턴형·그라데이션형을 선택한다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N03-A
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N03-B
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N03-C
```

위 옵션은 로그인·서버 요청 없이 예시 프로필과 메모리 명함 저장소를 사용한다.
일반 실행은 기존 API 설정을 사용한다. N01의 나의 두 번째 명함 또는 N00의 명함을 눌러 진입한다.

- 앞뒷면에 같은 스타일·색상을 적용한다. 기존 명함 컴포넌트, 로컬 글꼴,
  워터마크·캐릭터·사선 프레임 원본을 재사용한다.
- 정보 수정은 N02를 사용한다. 저장 후 이름·소개 등은 다시 읽고 디자인 선택을 유지한다.
  읽는 동안 명함 버전이 달라졌으면 자동으로 덮어쓰지 않고 최신 명함 확인을 요청한다.
- 디자인을 바꾸고 나가면 미저장 확인을 표시한다. 저장 중 중복 요청을 막는다.
- 공개 설정은 N05로 연결한다. 저장 후 공개 항목을 반영하고 미저장 디자인은 유지한다.
  QR 공유는 저장된 명함 ID를 선택한 Q01로 연결한다. 미저장 변경은 저장한 뒤 공유한다.

## 저장 API

전달받은 2026-11-25 OpenAPI 및 Markdown 문서의 개인 명함 계약을 사용한다.

- `GET /api/me/cards`를 페이지 끝까지 읽어 `kind=personal`을 찾고
  `GET /api/cards/{card_id}`로 현재 버전을 읽는다.
- 명함이 없으면 저장 버튼에서만 `POST /api/me/cards`로 한 장을 생성한다.
  최초 공개 항목은 화면에서 확인하는 소개·연령대·아바타/사진·직무·활동 목표·관심사다.
- 있으면 `PATCH /api/cards/{card_id}`에 `If-Match: "version"`과 디자인을 전송한다.
  기존 공개 항목을 보존하며, 명세의 색상 기본값 때문에 선택한 색상을 명시적으로 보낸다.
  바뀐 설정이 없으면 PATCH를 보내지 않는다.
- 409(CARD_EXISTS/CARD_CHANGED 등)는 성공으로 처리하거나 자동 재요청하지 않는다.
  선택을 유지하고, 사용자 확인 후 최신 명함을 읽는다.
- 사진은 Bearer 인증으로 `GET /api/cards/{card_id}/photo`를 사용한다.
- 저장된 명함은 응답의 `name`, `fields`, `visible_fields`를 사용한다.
  공개되지 않은 값은 비공개 프로필에서 채우지 않으며 아바타와 빈 뒷면 항목도 숨긴다.
- 홈도 같은 저장소를 사용해 명함에서 돌아오면 저장된 스타일·색상·공개 정보를 갱신한다.

| 화면 | 서버 template_key |
| --- | --- |
| 기본형 | `default` |
| 패턴형 | `classic` |
| 그라데이션형 | `fresh_start` |

| 색상 | 현재 Figma 표시 | 서버 color_code |
| --- | --- | --- |
| 빨강 | `#9F3038` | `#F02820` |
| 파랑 | `#24558A` | `#2062D1` |
| 초록 | `#166534` | `#1D961B` |
| 보라 | `#6B428F` | `#8D49CF` |
| 핑크 | `#A13F6D` | `#E64C94` |

백엔드 enum과 최신 디자인 색상을 별도로 대응한다. 이미지 파일 다운로드 기능은 포함하지 않는다.
자동 테스트는 API mock 및 로컬 저장소로 생성·버전 수정·충돌·공개 필드 보존·홈 갱신과
세 화면의 실제 렌더링을 확인한다. 운영 계정에 대한 저장은 직접 실행 검증이 필요하다.
