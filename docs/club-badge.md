# M23 / M23-1 / M23-2 동호회 배지 관리

2026-11-27 Figma `179:1423`, `179:1465`, `179:1506`과 FE API 연동 가이드 기준이다.
ClubBadgePage 한 화면이 등록 전 → 이미지 미리보기 → 등록 완료 상태로 전환한다.
회장용 동호회 상세(M14)의 **배지 이미지 관리**에서 진입하며, 모임 디자인 미리보기
카탈로그에도 세 상태를 추가했다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=BADGE_SCREEN_PREVIEW=M23
flutter run -t lib/main_preview.dart --dart-define=BADGE_SCREEN_PREVIEW=M23-1
flutter run -t lib/main_preview.dart --dart-define=BADGE_SCREEN_PREVIEW=M23-2
```

직접 미리보기는 로그인·서버 요청 없이 Figma 예시를 사용한다. 돌아가기는 동호회 상세로
이동한다. 미리보기 SVG를 PNG 업로드 데이터로 전송하지 않는다.

## 화면과 선택

- 화면 최대 400px, 좌우 24px. 등록 패널 352×200, 패널 배지 48px,
  명함 352×200과 배지 56px의 원본 자산을 사용한다. 작은 화면/큰 글꼴에서는 높이가 늘고 스크롤한다.
- PNG·JPG를 갤러리에서 선택해 패널과 소속 명함에 먼저 미리 본다. 등록 버튼 전에는
  동호회를 수정하지 않는다. 사진 선택을 취소하면 기존 상태를 유지한다.
- 기존 프로필 이미지 검증을 재사용해 이미지 내용·디코딩 여부와 클라이언트 한도
  (5MB, 1200만 화소)을 확인한다. 정사각형은 권장 사항이며 강제하지 않는다.
- 미등록은 등록 버튼 비활성, 이미지 선택 후 등록 가능, 저장 성공 후 안내와
  **동호회로 돌아가기**를 표시한다. 등록되지 않은 선택을 삭제하면 원래 배지로 돌아간다.
- 저장된 이미지 삭제는 확인 후 기본 아이콘으로 변경한다. 아직 등록하지 않은 선택을
  가진 채 나가면 확인한다. 저장/선택 처리 중 중복 동작을 막는다.
- 실제 API에는 원본 파일명이 없으므로 다시 진입한 기존 이미지는 **등록된 배지 이미지**로 표시한다.
  파일 선택 직후의 이름은 해당 화면에서 유지한다.

## API

1. GET /api/groups/{group_id}로 최신 my_membership_status와 배지 존재 여부를 확인한다.
2. owner만 선택·저장한다. 저장 전에도 소속 상태와 owner_id를 확인하며, 서버의 403이면
   관리 동작을 잠근다. 다른 모임장에게 전역 권한을 주지 않는다.
3. POST /api/group-badges에 multipart의 file을 올려 badge_id를 받는다.
4. PATCH /api/groups/{group_id}에 `{badge_id: 새 ID}`만 보낸다. 그룹 수정 계약에는
   If-Match가 없으므로 임의 버전 헤더를 만들지 않는다. 삭제는 `{badge_id: null}`이다.
5. PATCH 성공 응답을 받은 뒤에만 완료로 표시하고 GET /api/groups/{group_id}/badge로
   인증된 JPEG를 다시 읽는다. 업로드만 성공한 것을 등록 완료로 처리하지 않는다.

동일 선택의 업로드 ID를 이미 받았다면 PATCH 재시도에 재사용한다. 제공 계약에 업로드용
Idempotency-Key는 없다. 응답 유실/서버 오류 등 결과가 불확실하면 자동 재업로드나 성공 추정을
하지 않고 **현재 배지 확인**을 제공한다. 현재 서버 배지를 읽을 때 선택 중인 초안 교체를 확인한다.
GroupResponse에는 badge_id/버전이 없어 동일 URL만으로 특정 업로드의 연결 성공을 추정하지 않는다.

### 2026-11-29 배지 삭제 검증 충돌

공개 백엔드 main의 `GroupPatch`는 `badge_id: UUID | None`을 선언하지만,
상속한 `app/core/schemas.py`의 `Patch.nonempty`가 명시적인 null을 모두 거절한다.
따라서 프론트의 `PATCH /api/groups/{id}` 본문 `{"badge_id": null}`이 저장 처리 전에 422로 거절된다.
프론트는 기존 배지를 유지하고 실패를 표시한다. 빈 UUID·빈 문자열·가짜 이미지로 우회하지 않는다.

백엔드에서는 `app/modules/groups/schemas.py`의 `GroupPatch`에 같은 이름의
`nonempty` 모델 검증을 재정의해 badge_id만 null을 허용해야 한다.
`from pydantic import ...`에 `model_validator`를 추가하고 다음 메서드를 GroupPatch 안에 둔다.

```python
@model_validator(mode="after")
def nonempty(self):
    if not self.model_fields_set or any(
        getattr(self, key) is None
        for key in self.model_fields_set - {"badge_id"}
    ):
        raise ValueError("Provide at least one field; only badge_id may be null")
    return self
```

공통 Patch를 느슨하게 바꾸면 다른 수정 API 계약에도 영향을 주므로 GroupPatch에서만 예외를 둔다.
검증 항목은 badge_id null 허용, 유효한 UUID 허용, 빈 본문·다른 필드의 null·잘못된 UUID 거절이다.
회장 인증, 실제 PATCH 후 badge_url null 응답 및 배지 조회 404도 백엔드 통합 테스트로 확인해야 한다.
위 제안은 백엔드 저장소에 적용·배포하지 않았다. 백엔드 수정 없이 앱만 바꿔서는 삭제할 수 없다.

확인한 소스: [공통 Patch 검증](https://github.com/CreatePath/siniear-service/blob/cc741ccd45744c6ff8a4e31fda4d48d5053f3ba0/app/core/schemas.py),
[GroupPatch](https://github.com/CreatePath/siniear-service/blob/cc741ccd45744c6ff8a4e31fda4d48d5053f3ba0/app/modules/groups/schemas.py),
[배지 연결 수정 처리](https://github.com/CreatePath/siniear-service/blob/cc741ccd45744c6ff8a4e31fda4d48d5053f3ba0/app/modules/groups/service.py).
같은 이름의 모델 검증을 재정의하면 상속 검증을 대체하는 동작은
[Pydantic 문서](https://pydantic.dev/docs/validation/latest/concepts/validators/#model-validators)를 따른다.

명함은 내 활성 membership의 card_id를 읽고 membership_id와 group_id가 일치하는 응답만 사용한다.
공개 fields만 미리 보며, 사진이 공개된 경우에만 내 프로필 사진 API로 이미지 바이트를 읽는다.
다른 회원 명함을 조회하거나 각 회원의 명함을 PATCH하지 않는다. 배지 반영은 서버 그룹 정보에 연결된다.

## 자산·검증

새 Figma 원본은 assets/icons/redesign/club_badge_48.svg,
assets/cards/group-badge-preview-48.svg, assets/cards/group-badge-default-m23.svg다.
56px 등록 배지와 48px 캐릭터는 기존 원본을 재사용했다. SiniearGroupCard에 기본 배지 슬롯만
선택적으로 추가하여 기존 N04/N08의 기본 표시를 유지했다.

test/club_badge_test.dart에서 세 상태의 실제 배치와 자산 크기, 미리보기/등록 구분,
삭제 확인, 권한, 업로드·연결 순서, 재시도, 응답 유실, 소속 명함 및 공개 사진 조회,
작은 화면을 검증한다. 실제 배포 서버 쓰기 요청은 실행하지 않았다.
