# 안드로이드 뷰어

아이폰 뷰어(`docs/iphone-viewer.md`)와 같은 앱을 안드로이드에서 쓴다. 집 맥과 홈랩의 **지금 상태**를 보는 화면이고, 제어 기능은 없다.

- 코드: `android/` (Kotlin + Jetpack Compose, 단일 모듈), 브랜치 `android-viewer`
- 지원: Android 7.0(API 24) 이상, 앱 안의 글자는 영어만
- 패키지: `ai.calidalab.siliconscope`

## 원칙

1. **디자인과 동작은 아이폰 앱을 그대로 따른다.** 아이폰이 바뀌면 여기도 바꾼다. 각 파일 머리말에 대응하는 Swift 파일 이름이 있다.
2. 다르게 하는 것은 안드로이드에서 꼭 필요한 것뿐이다.
   - 뒤로 가기: 기기 페이지 → Fleet, 스캔 → 입력 폼, 다 펼친 상세 시트 → 반 높이
   - 문구의 "this iPhone" → "this phone"
   - 글꼴은 SF 대신 Inter / Roboto Mono, 아이콘은 SF Symbols 대신 Material Symbols (SF는 애플 기기 밖에서 쓸 수 없다)
   - 메뉴의 흐림 효과는 Android 12부터. 그 아래에서는 거의 불투명한 판으로 그린다.
3. **Fleet 카드 순서 바꾸기**는 규칙이 아이폰과 같고 누르는 방식만 다르다. 카드를 길게 누른 채 끌면 옮겨지고, 끌지 않으면 평소처럼 메뉴가 나온다. iOS에서는 길게 누르면 집기만 하고, 메뉴는 기기 페이지의 ⋯에 있다(열린 메뉴 위의 손가락을 항목 선택으로 받아들이기 때문). 기기 페이지의 순서도 따라간다. 순서는 이 폰에만 저장되고 다른 기기에는 영향이 없다. 정한 적이 없으면 이름순, 나중에 추가한 기기는 맨 뒤.
4. **종일 켜두기**(메뉴의 Keep screen on)는 화면을 켜두고 아래 세 가지를 한다 (2027-01-02 Kennt 결정, `ui/AllDay.kt`). 아이폰도 같은 규칙과 숫자를 쓰므로(`AllDay.swift`) 바꿀 때는 같이 바꾼다. OLED 번인은 늦출 뿐 완전히 막지는 못한다.
   - 1분마다 화면 전체를 4dp 안에서 옮긴다.
   - 상태 표시줄과 내비게이션 바를 숨긴다. 앱이 옮길 수 없는 그림이라서다. 화면 끝을 쓸면 잠깐 나온다.
   - 3분 동안 만지지 않으면 화면 위에 검은 막(50%)을 씌워 어둡게 하고, 만지면 바로 돌아온다. 폰의 밝기 설정은 바꾸지 않는다.
5. 에이전트와 프로토콜은 바꾸지 않는다.

## 구조

| 위치 | 하는 일 |
|---|---|
| `fleet/` | 데이터와 통신. UI를 모른다. `SiliconScopeFleet`(Swift)의 대응물 |
| `ui/` | 화면. 토큰(`Design`, `Palette`) → 부품(`Atoms`, `BarChart`, `Menu`, `Sheets`) → 타일·카드 → 페이지 |
| `FleetModel` | 열려 있는 페이지·시트와 이 폰의 설정. 프로세스에 하나라 회전이나 화면 재생성에도 그래프가 남는다 |
| `MainActivity` | 화면에 보일 때만 조회한다 (`onStart`/`onStop`) |

## 보안

- TLS 인증서는 처음 본 것을 기억한다(SHA-256 pin). 바뀌면 연결하지 않는다.
- 토큰은 Android Keystore의 키로 암호화해 저장한다. 백업과 기기 간 이전에서 뺐다. 키가 폰 밖으로 나가지 못해 복원해도 읽을 수 없기 때문이다.
- `sscope://pair` 링크를 **열면** 폼만 채운다. 웹 페이지도 링크를 열 수 있어서다. QR을 **스캔하면** 바로 추가한다.

## 권한

| 권한 | 언제 묻나 |
|---|---|
| `ACCESS_LOCAL_NETWORK` | Android 17부터, 첫 실행 때. 거부하면 Fleet 위에 안내가 나온다 |
| `CAMERA` | Scan QR code를 눌렀을 때만 |

## 의존성

AndroidX(Compose, Activity, CameraX)와 kotlinx 외에는 ZXing core 하나다.

**ZXing core 3.5.4 감사 (2027-01-01)**

| 항목 | 결과 |
|---|---|
| 부르는 코드 | `QRCodeReader`, `HybridBinarizer`, `PlanarYUVLuminanceSource`: 실제 구현, 무시되는 인자 없음 |
| 테스트 | QR 단위 테스트 18개 파일, 실사진 세트 6개. 우리 쪽은 Core Image가 만든 코드(맥 앱과 같은 인코더)를 네 방향으로 읽는 테스트 |
| 하드코딩 키, 네트워크, 파일 접근 | 없음 |
| 상태 | 판독마다 새 인스턴스, 전역 상태 없음 |
| 유지보수 | ★34k, fork 9.4k(비율 0.27), 열린 이슈 3, 새 이슈는 대체로 당일 닫힘 |
| 딸려 오는 의존성 | 없음 |

3.6.0(2026-12-19)은 QR 판독부를 크게 바꾼 직후라 쓰지 않았다. `camera-view`는 appcompat·fragment·video를 끌고 와서 `camera-compose`를 쓴다.

## 빌드와 확인

```bash
cd android
./gradlew :app:testDebugUnitTest :app:lintDebug
./gradlew :app:assembleRelease    # app/build/outputs/apk/release/app-release.apk
adb install -r app/build/outputs/apk/release/app-release.apk

scripts/build-android.sh          # 배포용: 테스트 + 빌드 + 서명 확인 → dist/SiliconScope-Android-<버전>.apk
```

배포용 키는 저장소 밖 `~/.siliconscope-keys/`에 있다 (2027-01-02 생성). 안드로이드는 같은 키로 서명한 것만 업데이트로 받아들이므로, **이 키를 잃어버리면 이미 깔린 앱을 더는 업데이트할 수 없다.** 키가 없는 컴퓨터에서는 debug 키로 서명되고, 그 APK는 `build-android.sh`가 거부한다.

**개발자 확인 제도** (2027-01-02, developer.android.com/developer-verification 확인): 웹에서 직접 받는 APK에는 아직 적용되지 않는다. 2027년 전 세계로 넓어지면 패키지 이름과 키를 Android Developer Console에 등록해야 할 수 있다($25, 신분증). 등록하지 않은 앱은 사용자가 개발자 옵션에서 허용하고 하루를 기다려야 설치된다.
