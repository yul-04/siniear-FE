# Q01~Q05 토큰 기반 명함 교환

2026-11-27 연동 가이드와 Figma Q01~Q04 기준이다. QR에는 서버에서 발급받은 **교환 토큰**을 담는다.
명함 ID는 내 공유 명함 선택과 서버 요청에 사용하며 QR 문자열에 직접 넣지 않는다.
서비스 로그인 토큰과 교환 토큰은 별개다.

```powershell
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=Q01
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=Q02
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=Q03
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=Q04
flutter run -t lib/main_preview.dart --dart-define=PROFILE_SCREEN_PREVIEW=Q05
```

미리보기는 명시적인 LocalCardExchangeRepository를 사용하며 서버 교환을 생성하지 않는다.
실제 로그인 실행은 ApiCardExchangeRepository를 사용한다. 실패 시 합성 데이터로 대체하지 않는다.

## API 흐름

1. Q01: POST /api/exchange-offers, `{card_id: 선택한 내 명함 ID}`.
   응답 offer_id/token/expires_at을 검증한 뒤 token만 QR로 표시한다.
   개인·모임 명함을 바꾸면 이전 QR을 즉시 제거하고 새 제안을 발급한다.
   만료 시 QR을 제거하고 새로 만들기를 안내한다. 발급 실패 시 오래된 QR을 복원하지 않는다.
2. Q02: 카메라에서 읽은 교환 토큰을 Q03으로 전달한다. URL이나 JSON을 실행하지 않는다.
   토큰의 진위·권한·유효기간은 서버가 검증한다. 토큰 문자열을 로그·환경 설정에 저장하지 않는다.
3. Q03: POST /api/exchange-offers/preview, `{token}`.
   공개 card와 expires_at을 읽는다. 공개 fields만 표시하며 소유자 프로필로 보충하지 않는다.
   교환 전 GET /cards/{peer_id}를 시도하지 않는다.
4. 저장: POST /api/exchanges, `{token, card_id: 내 명함 ID, exchange_method: "qr"}`,
   필수 Idempotency-Key 헤더. Q01에서 선택한 내 명함 ID를 이어서 사용한다.
   Q02에서 직접 시작한 경우 저장된 개인 명함을 사용한다. 개인 명함도 없으면
   내 QR에서 공유할 모임 명함을 선택하거나 개인 명함을 만들도록 안내한다.
5. 서버 ExchangeView의 peer_card/my_card_id/exchange_method를 확인한 후 Q04를 표시한다.
   명함첩으로 돌아가면 서버 목록을 다시 읽는다. 서버의 저장 날짜와 공개 명함이 기준이다.

동일 계정·토큰·내 명함의 저장 작업은 동시에 한 요청만 보낸다. 응답 불확실·실패 후 재시도는
동일 본문과 Idempotency-Key를 유지한다. 성공 응답을 받은 작업을 화면에서 중복 제출하지 않는다.
저장 결과가 예상 상대/내 명함과 다르면 성공으로 표시하지 않고 동일 키로 재확인할 수 있다.
토큰이 만료됐더라도 불확실한 저장의 재시도는 서버의 멱등 응답을 확인할 수 있도록 허용한다.
조회 실패·권한 상실·만료 시 저장 완료로 넘어가지 않는다. 계정이 바뀐 뒤의 늦은 응답은 폐기한다.

## 사진과 명함첩

Q03은 공개된 명함 앞뒷면을 재사용한다. 교환 전 공개 사진은 문서상
GET /api/exchange-offers/{offer_id}/photo + X-Exchange-Token을 요구하지만 Preview 응답에는
상대 offer_id가 정의되어 있지 않다. 토큰을 임의로 해석하거나 권한 없는 사진 API를 호출하지 않고
현재 Q03은 사진을 일반 아바타로 표시한다. 이 사진 미리보기에는 백엔드의 offer_id 제공 계약이 필요하다.
교환 성공 후 Q04/N06/N07은 기존 /cards/{card_id}/photo 및 명함첩 API를 사용한다.

서버 응답에 중복 교환 여부 플래그가 없으므로 API의 200 응답만 보고 최초/재교환을 추정하지 않는다.
로컬 미리보기의 중복 저장은 기존 즐겨찾기와 첫 교환 날짜를 보존한다. 로컬 데이터는 메모리 기반이다.

## 카메라와 화면

Q05(`205:2105`)는 Q01의 명함 선택 버튼에서 여는 전체 화면이다. 기존 하단 시트를 대체하며
공유할 수 있는 저장된 개인 명함과 현재 소속 모임 명함을 다시 조회해 표시한다.
기존 SiniearCardLink와 24px 화살표를 재사용한다. 목록이 많으면 본문이 스크롤되고 선택 취소는
하단에 유지된다. 조회 실패/빈 목록/계정 변경을 구분하며 샘플 명함을 대신 표시하지 않는다.

행을 누르면 선택한 명함으로 Q01에 돌아간다. 다른 명함을 고르거나 QR이 만료된 경우에만
새 교환 토큰을 발급한다. 동일 명함 선택·선택 취소·뒤로가기는 유효한 기존 토큰을 유지한다.
Q05 자체는 명함 생성/수정/토큰 발급을 하지 않는다. 두 번 탭해 화면이 여러 번 닫히지 않도록 막는다.
직접 Q05 미리보기를 실행한 경우 선택·취소는 Q01 미리보기로 이어진다.

Figma Q01: 205:1910/1942/1976, Q02: 205:2009, Q03: 205:2033, Q04: 205:2072.
기존 명함·아이콘·글꼴을 재사용한다. Q03·Q04 개인 명함 앞면에는 지역/관심사 소제목을 표시하지 않는다.
스캔 가이드는 Figma 원본 288×288이며 카메라 영역은 352×352다.

mobile_scanner 7.5.0의 후면 카메라를 사용한다. Android CAMERA 권한과 iOS 카메라 사용 설명을 추가했다.
권한 거부·카메라 없음·시작 실패를 구분하고 다시 시도를 제공한다. Windows 데스크톱은 미지원 안내다.
웹 카메라는 HTTPS/localhost와 브라우저 권한이 필요하다. 네이티브 플러그인 추가 후에는 앱을 종료하고
다시 flutter run 한다. 실제 권한·초점·광학 인식은 스마트폰에서 확인해야 한다.

카메라의 자체 컨트롤러가 앱 비활성 시 중지하고 복귀 시 재시작하며 위젯 제거 시 해제된다.
처리 중 카메라 위젯을 제거하고 중복 인식을 막는다. Q03에서 다시 스캔하면 재시작한다.
Q01로 돌아오면 선택한 내 명함을 유지한다. 이미지는 서버로 전송하지 않는다.

## 검증과 제한

test/token_exchange_api_test.dart: 발급/미리보기/수락의 본문과 인증 헤더, 동일 키 재시도,
동시 저장, 개인 명함 기본 선택, 만료 및 다른 상대 반환 오류.
기존 card_qr_test/card_scan_test/card_exchange_test: 원본 배치, 만료 QR 제거·재발급 실패,
검색/명함첩 갱신, 카메라 중복·비활성 차단, 권한 오류, 320px/큰 글씨.
test/share_card_selection_test.dart: Q05 원본 배치, 취소·같은 선택 시 토큰 보존,
다른 선택 시 한 번의 발급, 조회 재시도·빈 목록·계정 변경, 많은 소속과 큰 글씨 스크롤.

이번 변경은 모의 API로 검증했으며 실제 계정의 제안 발급·교환 저장을 실행하지 않았다.
기존 서버 /api/health는 정상이며 문서 공개 경로는 nginx 404여서 전달받은 OpenAPI 계약으로 연결했다.
