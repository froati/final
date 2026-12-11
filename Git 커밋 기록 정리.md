# 멈춤의 정원 — Git 커밋 기록 정리

- 저장소: `froati/final` (main 브랜치)
- 정리 기준: 2026-12-11 `git pull` 후 커밋 11개 (최신 커밋 `5289522`)

## 작업자 요약

| 작업자 | 커밋 수 | 기간 | 작업 방식 |
|---|---|---|---|
| **froati** | 6 | 2026-11-11 ~ 11-25 | 로컬에서 커밋 (4개는 Claude와 공동 작성) |
| **JungHyun-kim1** | 5 | 2026-12-01 ~ 12-11 | GitHub 웹 업로드("Add files via upload")와 웹에서 삭제 |

## 전체 커밋 목록 (오래된 순서)

| # | 날짜 | 커밋 | 작업자 | 내용 | 변경 규모 |
|---|---|---|---|---|---|
| 1 | 11-11 11:55 | `7f72c88` | froati | Initial commit | 파일 25개, +3081 |
| 2 | 11-11 12:21 | `a2000dd` | froati | 초안 (README 작성) | +71 / −1 |
| 3 | 11-12 17:07 | `5e522b0` | froati (+Claude) | 얼굴 검출 입력으로 전환, 캐릭터 추가 | 파일 14개, +729 / −284 |
| 4 | 11-16 11:38 | `64b2984` | froati (+Claude) | 구현 계획: 새 라이브러리 제약 삭제 | +1 / −1 |
| 5 | 11-25 13:09 | `c535bd7` | froati (+Claude) | 웹캠 영상·키·마우스판 제거, OpenCV 입력만 남김 | 파일 13개, +67 / −571 |
| 6 | 11-25 13:47 | `d6f2b05` | froati (+Claude) | 1인칭 시점, 맑은 하늘·구름, 왼손 들기 성장 가속 | 파일 10개, +162 / −255 |
| 7 | 12-01 22:39 | `e7a45d0` | JungHyun-kim1 | `final-main/` 폴더 통째로 업로드 | 파일 28개, +3583 |
| 8 | 12-01 22:40 | `4a8c7fe` | JungHyun-kim1 | `gardenOfStillness/` 파일 12개 업로드(덮어쓰기) | +2070 / −1752 |
| 9 | 12-01 22:47 | `f0aa148` | JungHyun-kim1 | `final-main/` 폴더 삭제 | −3583 |
| 10 | 12-11 02:22 | `e12a7bc` | JungHyun-kim1 | `InteractionRules.pde` 업로드, Pose·Scene 수정 | +83 / −7 |
| 11 | 12-11 02:23 | `5289522` | JungHyun-kim1 | `InteractionRules.java` 삭제 | −79 |

---

## 단계별 내용

### 1단계 — 프로젝트 시작 (froati, 11-11)

**`7f72c88` Initial commit**
- Processing 스케치 `gardenOfStillness/` 기본 구조를 만들었다.
  - 3D 잔디 평원(Meadow), 꽃(Flower)·꽃잎(Petal)·씨앗(Seed)·거름(Soil)·덩굴(Vine)·나비(Butterfly)
  - 장면 규칙(Scene), 입력(Vision·Pose), 조절판(Gui, ControlP5), 소리(Sound, Minim), 로그(Log)
  - 효과음 `data/*.wav` 5개(bell, bgm, birds, crickets, sprout)
- 웹캠 판정을 따로 시험하는 `visionTest/` 스케치를 넣었다.
- 기획·구현 계획 문서(md)를 넣었다.

**`a2000dd` 초안**
- README에 프로젝트 설명을 작성했다.

### 2단계 — 입력 방식 정리 (froati + Claude, 11-12 ~ 11-25)

**`5e522b0` 얼굴 검출 입력으로 전환, 캐릭터 추가**
- Vision: 배경 빼기 대신 **OpenCV 얼굴 찾기와 움직임**으로 사람을 감지한다.
- Pose: 얼굴 주변 영역으로 자세·손 흔들기·기울기를 자동 판정한다.
- Character: 웹캠 동작을 따라 하는 정원 캐릭터를 추가했다.

**`64b2984` 구현 계획: 새 라이브러리 제약 삭제**
- 구현 계획 문서에서 "새 라이브러리 사용 제약" 문구를 지웠다.

**`c535bd7` 웹캠 영상·키·마우스판 제거**
- 화면에 웹캠 영상을 띄우던 부분, 키보드·마우스 입력, `Log.pde`, `visionTest/`를 지웠다.
- 입력은 **OpenCV 웹캠 입력만** 남겼다.

**`d6f2b05` 1인칭 시점, 하늘·구름, 왼손 들기**
- 1인칭 시점: 화면에 사람이나 캐릭터 몸을 그리지 않고 정원만 보인다.
- 맑은 하늘과 흘러가는 뭉게구름을 추가했다.
- **왼손 들기** 자세를 추가했다. 왼손을 든 채 멈추면 꽃이 빨리 자란다.

### 3단계 — 동작 판정 고도화 (JungHyun-kim1, 12-01)

**`e7a45d0` → `f0aa148` final-main 폴더 업로드 후 삭제**
- 저장소 전체를 `final-main/` 하위 폴더로 한 번 더 올렸다가 7분 뒤 삭제했다. 결과적으로 남은 변경은 없다.
- 이때 함께 올라왔던 `tests/` 폴더(GestureIntegrationTests, StabilityTests, run-tests.ps1)도 같이 지워져서 **현재 저장소에는 테스트 파일이 없다.**

**`4a8c7fe` gardenOfStillness 파일 12개 업로드**

앉아서 하는 시연에 맞게 동작 판정을 다시 만들었다.

- **동작 분리**: 자세 유지, 작은 손목 왕복(나비 부르기), 아래쪽 큰 쓸기(꽃잎 흩날리기)를 서로 다른 동작으로 구분한다.
- **판정 안정화** (`InteractionRules.java` 신규)
  - `PoseLatch`: 자세가 일정 시간(차렷 0.5초, 그 밖 0.25초) 유지되어야 바뀐다.
  - `WaveTracker`: 같은 손으로 좌우 방향 전환을 2번 해야 나비가 온다.
  - `ScatterGate`: 아래쪽에서 가로로 충분히 쓸어야 꽃잎이 흩날린다. 손을 위로 올리다 지나가는 움직임은 무시한다.
- **진단 기능** (`Diagnostics.pde` 신규)
  - 지금 판정 상태를 알려 주는 안내 문구. 예: "얼굴을 찾는 중", "자세 전환 확인 중", "방향 전환 1/2"
  - TEST LOG 토글을 켜면 `test-logs/`에 판정 수치를 CSV로 기록한다. 얼굴 영상은 저장하지 않는다.
- **프레임 속도 보정**: `frameStep`을 써서 FPS가 달라져도 성장·이동 속도가 일정하다.
- **흩날림 제한**: 손이 실제로 지나간 가로 범위의 꽃만, 220ms마다 최대 3송이까지 흩날린다. 쓸기 한 번에 정원 전체가 사라지지 않는다.
- **점검 창**: 웹캠 미리보기를 정원 화면과 분리된 Swing 창에 띄운다.
- 그 밖에 Butterfly, Character, Flower, Gui, Pose, Scene, Seed, Vine, Vision, 메인 스케치를 수정했다.

### 4단계 — 마무리 수정 (JungHyun-kim1, 12-11)

**`e12a7bc` + `5289522` InteractionRules를 .java에서 .pde로 변경**
- `InteractionRules.java`를 지우고 같은 내용의 `InteractionRules.pde`를 새로 넣었다. 클래스를 감싸는 껍데기 없이 Processing 함수·클래스로 바꾼 것이다.
  - 그래서 코드에서 `InteractionRules.PoseLatch` 대신 `PoseLatch`처럼 바로 부른다(Pose.pde, Scene.pde 수정).
- **웅크리기 판정 제거** (Pose.pde): 앉아서 시연하면 상체를 낮춰도 웅크리기로 판정하지 않는다. 현재 판정하는 자세는 두손들기, 왼손들기, 팔벌리기, 차렷이다.
  - 참고: `Diagnostics.pde`에는 "상체 낮추기 적용 — 밤으로 전환" 문구가 그대로 남아 있다. 이제는 이 자세로 판정되지 않으므로 표시되지 않는 문구다.

---

## 현재 상태 (2026-12-11 기준)

- 로컬과 origin/main이 같다 (`5289522`).
- 스케치 파일: Butterfly, Character, Diagnostics, Flower, Gui, InteractionRules, Meadow, Petal, Pose, Scene, Seed, Soil, Sound, Vine, Vision, gardenOfStillness (`.pde` 16개)
- 확인이 필요한 점
  1. 테스트 파일(`tests/`)이 저장소에 없다. 필요하면 JungHyun-kim1에게 원본을 받아야 한다.
  2. 웅크리기 판정을 뺀 뒤에도 Scene의 성장 규칙 주석과 Diagnostics 안내 문구에 웅크리기·밤 전환 내용이 남아 있다.
