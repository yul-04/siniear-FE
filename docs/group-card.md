# N04 / N08 모임 소속 명함

2026-11-27 Figma `144:710`, `179:1547` 기준이다. 두 화면은 `GroupCardPage` 하나로 구현하며
선택한 동호회의 등록 배지 유무에 따라 기본 배지 또는 등록 이미지를 표시한다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N04
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N08
```

미리보기는 로그인·서버 요청 없이 공작소(배지 없음)와 걷기 동호회(배지 있음) 예시를 사용한다.
일반 실행은 API 저장소를 사용한다. N01의 **모임 소속 명함**에서 들어가며,
선택 버튼으로 소속 동호회를 바꾸고 **개인 명함 보기**로 N03을 열 수 있다.
상단·하단 **내 프로필로 돌아가기**는 기존 N01로 돌아가며,
명함을 바로 연 미리보기처럼 N01이 아래에 없으면 홈 위에 N01을 연다.

- `GET /api/me/memberships`의 전체 페이지를 읽어 현재 가입 기간의 `card_id`를 구한다.
  각각 `GET /api/cards/{card_id}`를 읽고 membership_id와 group_id가 맞는지 검사한다.
- 동호회 이름·가입일·배지 여부는 명함의 group, 표시 이름과 공개 정보는 명함 응답에서 읽는다.
  비공개 role/group_intro/사진·칭호를 프로필이나 편집용 필드로 채우지 않는다.
- 배지는 `GET /api/groups/{group_id}/badge`, 프로필 사진은 `GET /api/cards/{card_id}/photo`를
  Bearer 인증으로 읽는다. 응답의 임의 URL로 직접 접근하지 않는다.
- `GET /api/me/memberships/{membership_id}/titles`에서 해당 가입 기간의 받은 활동 칭호를 읽는다.
  N04/N08 앞면은 selected_title_id와 받은 칭호 목록을 연결해 이름과 등급을 표시한다.
  명함의 fields.title이 비어 있어도 선택한 칭호가 목록에 있으면 표시한다. 조회만으로 서버 설정을 바꾸지는 않는다.
  선택한 칭호와 표시할 칭호가 모두 없으면 앞면의 칭호 칸에 회원을 표시한다.
- 화면의 칭호 목록은 조회용이다. **모임 명함 꾸미기**로 N10/N12 공통 편집 화면을 연다.
  QR 공유는 선택한 모임 명함 ID로 Q01을 연다. 배지 업로드·모임 수정·명함 생성은 이 화면에서 하지 않는다.
- 모임 선택 시 이미지와 칭호를 초기화하고 요청 번호를 확인해 이전 모임의 늦은 응답을 무시한다.
  아래로 당겨 새로고침하면 현재 선택이 남아 있는 경우 같은 동호회를 유지한다.
- 소속 없음과 조회 실패를 구분하며, 배지·사진·칭호의 개별 조회 오류도 재시도할 수 있다.
  가입일은 한국 시각으로 표시하고 가입 연차를 계산한다.

기존 SiniearGroupCard 앞뒷면과 버튼·표면 컴포넌트를 재사용한다. 등록 배지는 56px 흰색 바탕과
테두리, 프로필 사진은 48px다. N08 예시 배지 원본은 `assets/cards/group-badge-preview.svg`에 있다.
실제 배지는 서버 이미지로 대체된다. 최대 너비 400px, 좌우 24px이며 작은 화면은 스크롤한다.

`test/group_card_test.dart`에서 두 화면의 배치와 원본 배지 크기, 화면 이동, 늦은 응답 무시,
빈 목록·오류 구분, 320px/2배 글꼴, 인증 API 조회와 숨긴 필드 보존을 검증한다.
운영 계정의 실제 조회는 별도 실행 확인이 필요하다.


## N10 / N12 모임 명함 꾸미기

Figma `193:1745`, `197:1793`을 `GroupCardEditPage` 하나로 구현한다. N04/N08에서 선택한
동호회를 그대로 편집한다. 기본 배지와 등록 배지 이외의 화면 구조는 동일하다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N10
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N12
```

- 가입일과 가입 연차는 읽기 전용이며, 해당 membership의 받은 칭호에서 대표 칭호 하나를 선택한다.
- 하는 일(최대 100자), 소개 문장(최대 500자)은 소유자 응답의 role/group_intro에서 읽는다.
  비어 있으면 null로 저장한다. 받은 칭호 선택 시 미리보기의 회원 칸에 해당 칭호를 표시한다.
- `PATCH /api/cards/{card_id}`에 수정한 필드, 기존 color_code와 `If-Match: "version"`을 보낸다.
  칭호를 선택해 저장할 때 visible_fields에 title이 없으면 추가하고, 나머지 항목과 template_key는 유지한다.
  칭호 비공개 설정은 제공하지 않는다. 다른 소속의 명함은 수정하지 않는다. 저장 응답과 새 version을
  부모 화면에 전달하여 앞뒷면과 선택된 칭호 표시를 갱신한다.
- 칭호가 없어도 소개를 저장할 수 있다. 칭호 조회 실패와 빈 결과는 구분한다.
- 칭호 목록과 명함 앞면은 `칭호 이름 | 등급`으로 표시한다(예: `프로참석러 | 실버`).
  서버가 등급을 주지 않은 기존 데이터는 칭호 이름만 표시하며, 등급을 임의로 만들지 않는다.
- 저장 중 중복 요청을 막는다. 409이면 초안을 유지하고 자동 덮어쓰기를 막으며,
  사용자가 확인한 뒤 최신 명함을 다시 읽을 수 있다. 수정 후 나가기에는 확인을 표시한다.
- 실제 API 호출은 모의 서버로 검증했다. 운영 계정 저장은 별도 실행 확인이 필요하다.

## N11 사진·캐릭터 선택

Figma `192:1664`를 `ProfileAppearancePage`로 구현했다. N02 프로필 수정의
**캐릭터·사진 선택**을 누르면 열린다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=N11
```

기본 캐릭터 또는 갤러리 사진을 선택해 **이 모습 사용하기**를 누르면 프로필 초안에 반영한다.
실제 저장은 돌아온 화면의 **프로필 저장**으로 수행한다. 뒤로 나가거나 사진 선택을 취소하면
원래 모습을 유지한다. 기존 새싹 캐릭터는 변경하기 전까지 보존한다. 기본 캐릭터를 고르면
이전 photo_id와 업로드 대기 사진을 비운다. 사진은 기존 JPG/PNG·5MB·1200만 화소 검증과
인증 업로드를 재사용하며 프로필 API가 개인 명함·모임 명함에 공통 반영한다.
새 플러그인이나 별도의 명함별 사진 저장 API는 추가하지 않았다.

`test/group_card_test.dart`, `test/manual_profile_test.dart`에서 배지별 미리보기, 소속별 저장,
비공개 필드 보존, 버전 충돌, 사진 적용·취소, 작은 화면과 글꼴 확대를 검증한다.
