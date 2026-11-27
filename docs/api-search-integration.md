# 2026-11-27 검색·칭호 계약 반영

제공받은 `신이어_FE_API_연동가이드_2026-11-27.zip`의 README.md, SEARCH.md, API.md,
openapi.json을 기준으로 한다. 서버 배포나 가상 데이터 변경은 하지 않는다.

## 검색

- 일반 실행의 번개모임 탐색과 동호회 검색은 `GET /api/search/meetings`,
  `GET /api/search/groups`를 사용한다. 로컬 디자인 미리보기는 기존 샘플 화면을 유지한다.
- GET 본문 없이 서비스 Bearer 토큰, keyword/category/limit/cursor를 보낸다.
  전체 분류와 빈 키워드는 생략하며 `walk`, `hobby`, `exercise`를 사용한다.
  URL 인코딩은 ApiClient의 URI 빌더에서 한 번만 수행한다.
- 지역·관심사의 실제 검색 규칙은 서버에 맡긴다. 프로필 관심사를 자동 추가하거나
  내려받은 목록을 클라이언트에서 다시 필터링하지 않는다.
- `regions[0].name`을 기준 지역으로, `total_count`를 결과 수로 표시한다.
  카드의 실제 지역은 region_code 앞 5자리를 regions에서 찾는다.
- 300ms 입력 지연 후 요청하며 검색어·분류·탭이 바뀌면 목록·커서·지역 메타데이터를
  초기화한다. 요청 세대와 계정 식별자로 이전 요청과 이전 로그인 응답을 버린다.
- 더 보기는 현재 조건의 next_cursor를 그대로 사용한다. ID 중복과 커서 순환을 방지한다.
  페이지 실패는 기존 결과를 유지하고 재시도할 수 있다.
- INVALID_CURSOR는 같은 조건의 첫 페이지를 다시 요청한다. AMBIGUOUS_REGION은
  구체적인 지역명 입력을, SEARCH_REGION_REQUIRED는 검색창에 시군구 입력을 안내한다.
  오류를 검색 결과 없음으로 표시하지 않는다.
- 동호회 카드는 상세 GET으로 최신 my_membership_status를 확인한다. member/owner일 때만
  해당 group_id의 일정을 조회한다. 목록과 상세는 기존 실제 ID를 사용한다.
- 가입 동호회 일정·모임 작성 경로는 **가입 동호회 모임 보기**로 유지한다.
  가입·승인·탈퇴 API의 새 구현은 이번 변경에 포함하지 않는다.

## 칭호

`TitleTier`는 silver/gold/diamond를 실버/골드/다이아몬드로 읽는다. 받은 칭호 목록과
대표 칭호 선택에는 등급을 함께 표시한다. 명함·O01의 칭호 이름은 기존 label을 유지한다.
selected_title_tier를 읽고 로컬 저장도 선택한 칭호의 등급을 반영한다.
서버 PATCH에는 등급을 보내지 않고 selected_title_id만 보낸다. 과거 응답이나 로컬
미리보기에 tier가 없으면 기존 이름만 표시한다. 알 수 없는 등급은 응답 오류로 처리한다.

## 제외한 추가 작업

기기 푸시 SDK·서비스 설정·토큰 발급/등록·실제 푸시 수신과 O01 자동 표시는 제외한다.
최신 계약의 PUT/DELETE /api/me/push-token 및 type=title_awarded,
membership_id는 확인했으나 실제 수신 연결은 하지 않는다. 기존 명함 생성/수정,
로그인/토큰 갱신 구조와 O01 미리보기는 유지한다.

실제 배포 서버를 변경하거나 운영 계정으로 쓰기 요청을 보내지 않았다.
모의 API와 Flutter 테스트로 요청·응답·검색 상태 및 기존 화면 흐름을 검증한다.
