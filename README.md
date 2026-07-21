# 소담 AAC

**"소통을 담다"** — 자폐 스펙트럼 아동을 위한 무료 보완대체의사소통(AAC) 앱.

📖 **[사용 설명서](https://github.com/daeho4308/sodam-aac/wiki)** · ⬇️ **[앱 다운로드](https://github.com/daeho4308/sodam-aac/releases/latest)**

- 앱 이름: 소담 AAC / 패키지: `com.zelast.sodam` / Dart 패키지: `sodam`

- **완전 오프라인 동작** — 어휘판은 로컬 JSON, 음성은 기기 내장 TTS 엔진(한국어) 사용
- **태블릿 우선** UI (폰에서도 동작), Flutter로 Android/iOS/Windows 지원
  - Windows 빌드는 개발 확인용: `flutter run -d windows` 또는 `flutter build windows`
  - 데스크톱에서는 백업이 공유 시트 대신 "저장 대화상자"로 동작하고, 카메라 버튼은 숨겨짐
- **무료 배포** 전제 — 시작 어휘는 이모지 카드라서 이미지 라이선스 문제 없음

## 주요 기능 (MVP)

| 기능 | 설명 |
|---|---|
| 문장 스트립 | 누른 카드가 상단에 쌓이고, ▶ 버튼으로 문장 전체를 TTS로 말함 |
| 핵심낱말 열 | "네/아니요/주세요/더" 등 고빈도 낱말을 왼쪽에 **항상 같은 위치에** 고정 (설정에서 on/off) |
| 카테고리 격자 | 먹을 것/하고 싶어요/사람/기분/장소 등 폴더별 카드 격자 |
| 보호자 모드 | 구구단 게이트(또는 옵트인 4자리 PIN, 5회 실패 시 곱셈 폴백) 통과 후 진입. 통과 후 5분간 재확인 생략. 카드/카테고리 추가·수정·삭제, 갤러리/카메라 사진 추가 |
| 백업/복원 | 어휘판+사진 전체를 zip으로 — 공유(카카오톡 등)·스마트폰 저장(Documents/소담AAC)·Google Drive 업로드 / zip 선택 또는 Drive 목록에서 복원(삭제 가능) |
| 카드 색상 | Fitzgerald Key 색 체계 (사람=노랑, 행동=초록, 사물=주황, 기분=파랑, 사회적 표현=분홍, 장소=보라) |
| 녹음 음성 카드 | 보호자가 녹음한 목소리로 말하는 카드 (TTS 대신 재생, 백업 포함) |
| 자주 쓰는 문장 | 문장 스트립 ⭐ → 저장/바로 말하기 |
| 카드 숨기기 | 삭제 대신 임시 숨김 (편집 모드에서 흐리게 표시, 단계적 어휘 노출용) |
| '안 돼요' 표시 | PECS의 universal no — 카드 위에 🚫 오버레이. 카드는 보이지만 눌러도 문장에 안 들어감. "지금은 안 돼요"를 미리 알려주는 용도 |
| 화면 고정 | Android 앱 고정 — 홈/뒤로로 못 나감, 화면 자동 꺼짐 방지. 해제는 보호자 확인 문제 통과 후 설정에서 |

## 코드 구조

```
lib/
├── main.dart                    # 앱 진입점
├── models/models.dart           # CardItem, Category, AppSettings, BoardData (+JSON 직렬화)
├── data/default_board.dart      # 첫 실행 시 기본 어휘판 시드
├── services/
│   ├── board_store.dart         # board.json + images/ 로컬 저장
│   ├── tts_service.dart         # flutter_tts 래퍼 (ko-KR)
│   └── backup_service.dart      # zip 백업/복원
├── state/app_state.dart         # 전역 상태 (provider ChangeNotifier)
├── screens/
│   ├── home_screen.dart         # 메인 소통판 (스트립 + 핵심열 + 레일 + 격자)
│   ├── settings_screen.dart     # 보호자 설정 (TTS/화면/백업)
│   ├── card_edit_sheet.dart     # 카드 추가/수정 시트
│   └── category_edit_sheet.dart # 카테고리 추가/수정 시트
└── widgets/
    ├── card_tile.dart           # 카드 타일 (사진 > 이모지 > 텍스트)
    ├── sentence_strip.dart      # 문장 스트립
    └── parent_gate.dart         # 보호자 확인 게이트
```

## 데이터 저장 위치

- 어휘판: `<앱 문서 디렉터리>/board.json`
- 카드 사진: `<앱 문서 디렉터리>/images/`
- 백업 zip 구조: `board.json` + `images/*`

## 개발

```
flutter pub get
flutter analyze
flutter test
flutter run            # 연결된 기기/에뮬레이터에서 실행
flutter build apk --target-platform android-arm64   # 배포용 APK (CI와 동일)
flutter build apk --target-platform android-x64     # 에뮬레이터 테스트용
```

배포는 태그 푸시로 자동화되어 있다 (`git tag v0.1.2 && git push origin v0.1.2`).
CI가 arm64-v8a APK를 빌드·서명해 공개 저장소 Releases에 올린다.

Google Drive 백업은 Google Cloud Console의 OAuth Android 클라이언트
(`com.zelast.sodam` + 서명 키 SHA-1, 디버그/릴리스 각각)가 등록돼 있어야
동작한다. 스코프는 `drive.file`(non-sensitive, 심사 불필요)만 쓴다.
코드에 비밀 값은 없다 — 패키지명+SHA-1 검증 방식.

## 로드맵 (추후)

- [x] ARASAAC 상징 검색 — 카드 편집의 "이미지 찾기" 버튼. 한국어 검색 → 다운로드 후 로컬 저장(오프라인 사용·백업 포함). 출처 표기: 검색 다이얼로그 + 앱 정보 (CC BY-NC-SA)
- [x] 카드 드래그로 순서 바꾸기 (편집 모드에서 길게 눌러 끌기, 편집 시트의 ←/→ 버튼도 병행)
- [ ] 스캐닝(스위치 접근) 등 접근성 입력 — 뇌성마비 등 직접 터치가 어려운 사용자용. 최소 범위: 자동 스캐닝(카드 순차 강조) + 화면 전체 탭/스페이스·엔터 키로 선택 + 속도 설정. 이후 행-열 스캐닝, 2스위치 단계 스캐닝 확장
- [x] 문장 조사 자동 처리 — 설정의 "자연스러운 문장으로 말하기" 옵션. 쉼표 없이 잇고, "을/를"·"이/가" 등 조사 쌍 카드를 앞말 받침에 맞게 붙임
- [x] 사용 빈도 통계 — 설정 > 사용 통계. 로컬 SQLite(보관 1년), 자주 쓴 낱말/카테고리별/일별 추이/안 쓴 카드/평균 문장 길이, CSV 내보내기. 백업 시 포함 여부 선택, 복원은 자동
- [ ] iPad 배포 (Apple 개발자 계정 필요, 연 $99)
