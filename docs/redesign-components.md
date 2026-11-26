# Figma 02 페이지 컴포넌트

기준: `04kcBVydKhMUh9O0s2cP7p` 파일의 `142:510` 페이지
(`02 · 새로운 신이어 — 프로필과 명함`), 명함은 2026-11-26 갱신.

## 확인 방법

```powershell
flutter run --dart-define=REDESIGN_PREVIEW=true --dart-define=USE_API=false
```

위 옵션은 앱 첫 화면을 컴포넌트 미리보기로 연다. 실제 서버에 요청하지 않는다.
옵션 없이 실행하면 기존 앱 화면을 사용한다. 앱 내부 경로는 `/design-system/new`다.
미리보기에서 색상·명함 스타일·공개 여부·즐겨찾기·칭호·댓글 펼치기·하단 탭을 눌러 확인할 수 있다.
명함 이름 입력은 미리보기 명함에도 반영된다. 상태는 메모리에만 보관한다.

## 가져오기

```dart
import 'package:siniear_fe/design_system/redesign/redesign.dart';
```

| Flutter 컴포넌트 | Figma 기준 |
| --- | --- |
| `SiniearSurface` | 테두리/강조 배경 공통 컨테이너 |
| `SiniearProfileAvatar` | `143:521`, 댓글 48/32 아바타 `163:1186`, `163:1188` |
| `SiniearProfileInfo` | `143:525` |
| `SiniearProfileField` | 단일 입력 `143:528`, 여러 줄 입력 `144:549` |
| `SiniearCardLink` | `143:532` |
| `SiniearAIProfileEntry`, `SiniearProfileChatBubble` | `192:1580`, `192:1632` |
| `SiniearPersonalCardFront` | 기본형 `227:1675`, 패턴형 `245:1786`, 그라데이션형 `381:2639` |
| `SiniearPersonalCardBack` | 기본형 `144:693`, 패턴형 `245:1802`, 그라데이션형 `154:697` |
| `SiniearGroupCard`, `SiniearGroupCardBack` | `143:555`, `422:2705` |
| `SiniearVisibilityToggle` | `143:563` |
| `SiniearActivityTitleOption`, `SiniearActivityTitleSelector` | `193:1636` |
| `SiniearCardColorSelector` | `253:1714` |
| `SiniearFavoriteButton` | `169:1348`, 받은 명함 `169:1364` |
| `SiniearNextMeetingCard` | `175:1507` |
| `SiniearCommentEntry`, `SiniearCommentItem`, `SiniearReplyToggle`, `SiniearCommentMenu` | `163:1212` |
| `SiniearProfileNavigation` | `144:532`: 홈 / 모임 / 명함첩 / 내 프로필 |
| `SiniearRedesignSvg` | Figma 원본 SVG: 사람·화살표·내비게이션·배지·별·라디오·답글·메뉴·연결·스캔 안내·저장 완료 |

입력창은 기존 `SiniearTextField`를 감싸 규격만 맞췄다. 버튼·선택 버튼·가로 스크롤 필터는
기존 컴포넌트를 재사용한다. 공개/비공개 버튼의 모서리 8px만 기존 `SiniearButton`의 선택적
`borderRadius` 인자로 확장했다. 기존 호출부의 기본 모서리 16px는 유지된다.

명함의 이전 연결/단정/새출발 배치는 교체했다. `SiniearPersonalCardStyle`은
`basic` / `pattern` / `gradient`이며 앞뒷면에 같은 스타일과 색상을 전달한다.
이름 16px·본문 12px, 행간 20px다. 기본형과 패턴형·모임 명함에는 로컬 IBM Plex Sans KR,
그라데이션형에는 로컬 NanumGothic을 사용한다. 라이선스도 함께 포함했다.
로고 워터마크·사선 프레임·기본 캐릭터 원본은 `assets/cards/`에 저장했다.
기본형은 하단 8px 띠, 패턴형은 사선 테두리와 가운데 정렬, 그라데이션형은
어두운 배경과 두 개의 타원형 그라데이션을 앞뒷면에 적용한다.
모임 명함 뒷면은 제목·항목 라벨을 없애고 역할과 소개 내용만 표시한다.
각 전체 화면의 서버 저장·QR 연결은 해당 화면 구현 범위다.

## 기존 파일은 무엇을 삭제하나?

이전 명함 구현은 `card_components.dart`에서 제거하고 현재 디자인으로 교체했다.
명함 이외의 기존 화면·공통 입력창·API 코드는 사용처가 있어 유지한다.

| 현재 코드 | 처리 기준 |
| --- | --- |
| `tokens.dart`, `theme.dart`, 폰트 | 색상·글꼴·간격·기본 버튼 규격이 같아 유지 |
| `siniear_button.dart`, `siniear_text_field.dart`, `siniear_choice_button.dart`, `siniear_filter_row.dart` | 새 컴포넌트에서도 재사용 |
| `siniear_bottom_navigation.dart` | 홈·탐색·전화·상세 화면에서 사용 중. 해당 화면의 새 탭 구조 전환 후 사용처가 없어지면 삭제 |
| `siniear_page_header.dart` | 기존 화면에서 사용 중. 새 화면 제목으로 전환 후 사용처가 없어지면 삭제 |
| `siniear_meeting_card.dart` | 홈·탐색·API 목록에서 사용 중. 목록 화면을 새 디자인으로 교체한 뒤 판단 |
| `siniear_call_history_card.dart`, `features/calls/` | 새 화면에서 전화 기능의 진입점/범위를 확정한 후 판단 |
| 기존 `preview_page.dart` | 기존 컴포넌트 비교용으로 유지. 이전 디자인을 모두 걷어낸 뒤 삭제 가능 |
| `lib/api/`, `MeetingController`, repository, 참가·취소 처리, 작성 검증 | 유지. 새 화면에서 기존 로직에 연결 |
| 기존 아이콘 | 기존 화면에서 참조 중. 새 아이콘으로 전환 후 참조가 없어진 파일만 삭제 |

삭제 전에는 `rg`로 클래스명과 에셋 경로의 사용처를 확인하고 관련 테스트를 실행한다.
화면 전환과 함께 그 화면의 테스트를 새 UI에 맞춘다. 과거 테스트를 먼저 삭제하지 않는다.

## 상태와 접근성

컴포넌트는 값과 콜백을 받는다. 서버 접근, 계정 판단, API 응답 형식은 포함하지 않는다.
댓글 수정/삭제 메뉴는 화면에서 권한을 확인한 뒤 `onAction`을 전달했을 때만 나타난다.
사진/배지는 `ImageProvider`로 주입한다. 명함의 기본 사진은 Figma 원본 캐릭터이며,
미등록 모임 배지는 Figma 원본 아이콘을 사용한다.
QR 스캔 안내는 시각 컴포넌트이며 실제 카메라/QR 생성 기능은 포함하지 않는다.

명함은 352×200 인쇄물 비율로 내용과 원본 이미지를 함께 축소한다. 명함 안의 글자 배율은
고정하며 긴 내용은 표시 영역에서 말줄임한다. 입력/내비게이션은 시스템 글자 크기를 따른다.
색상 선택과 스타일 선택은 가로 스크롤을 지원한다. 색상 원은 Figma에서 읽은 타원 색상과
36px/48px 규격으로 그려 선택 상태를 동적으로 표시한다.

## 검증

```powershell
flutter test --dart-define=CAPTURE_DESIGN_PREVIEW=true test/redesign_components_test.dart
```

테스트 미리보기는 `build/redesign_profile.png`, `build/redesign_cards.png`,
`build/redesign_community.png`에 생성된다. 320px 화면과 글자 배율 2배에서도 선택과 메뉴 동작을 확인한다.
