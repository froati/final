// =====================================================
// Vision.pde — 입력 (담당 A)
// 2026-11-11부터: 배경 빼기 대신 "얼굴 찾기 + 움직임" (OpenCV for Processing)
//   웹캠 → (거울처럼 좌우 뒤집기) → 칸별 움직임(앞 프레임과의 차이)
//                                → 얼굴 찾기(OpenCV 얼굴 검출기) → 사람이 있는가 · 얼굴 위치·크기
//   자세·손 흔들기·기울기는 Pose.pde가 얼굴 둘레 영역을 보고 판정한다.
//   → 시작할 때 화면 밖으로 비킬 필요가 없다. 화면 앞에 앉기만 하면 된다.
// 웹캠을 열지 못하면 입력 없이 정원만 돈다 (사람 없음).
// 06-2 §2 약속 값의 이름·뜻은 그대로다 (personCount만 "사람 픽셀 수" → "사람이 있으면 큰 수"로 바뀜).
// =====================================================

import processing.video.*;
import gab.opencv.*;
import java.awt.Rectangle;

final int CELL = 20;   // 칸 한 변 (픽셀)
final int COLS = 32;   // 640 / 20
final int ROWS = 24;   // 480 / 20
// 최근 아래쪽 손 움직임의 가로 위치 (Pose가 갱신, Scene이 조회).
int[] sweepColumnSeen = new int[COLS];
float[] lowerColumnMotion = new float[COLS];

final float MOTION_NOISE = 4;   // 칸 움직임이 이보다 작으면 카메라 잡음으로 보고 전체 합에서 뺀다

// ---- 둘 사이 약속 값 (A가 채우고 B가 읽는다) — 이름·뜻을 바꾸려면 06-2 §2부터 고친다 ----
int personCount = 0;                                  // 사람이 있으면 큰 수(웹캠: 얼굴이 보이면 10000), 없으면 0
float[][] motion = new float[COLS][ROWS];             // 칸마다 움직임 양
float totalMotion = 0;                                // 전체 움직임 합 (잡음 뺀 값) — 바람 세기에 쓴다
// 정지 비율 (2026-12-11): 칸 움직임이 stillCell 미만인 칸의 비율 (0~1).
// 합계는 잡음이 칸 768개만큼 쌓여 "가만히 있음"을 판단하기 어려워서, 멈춤·고요함은 이 비율로 본다.
float stillRatio = 0;
String pose = "없음";                                 // 지금 프레임의 자세 이름
boolean waving = false;                               // 손만 흔드는 중인지
float waveX, waveY;                                   // 흔드는 위치
float lean = 0;                                       // 몸 기울기 (왼쪽 -1 ~ 오른쪽 1)
// ※ 위 값들은 모두 "웹캠 화면 좌표"다. 정원(B)이 화면·세계 위치와 비교할 때는
//    Character.pde의 camToScreen·screenToCam으로 바꾼다 (웹캠 속 얼굴 = 1인칭의 눈)

// ---- 웹캠 ----
Capture cam;
boolean newCameraFrame = false;
int cameraFrameCount = 0;
boolean motionPrimed = false;
float currentMeanBright = 0;
String cameraError = "";
int cameraLastFrameMs = -1;  // 점검 패널의 영상 수신 상태
boolean useCamera = false;     // 웹캠을 열었는가
PImage frame;                  // 거울처럼 뒤집은 이번 프레임 (640×480)
float[] prevBright = new float[640 * 480];   // 전 프레임 밝기 (움직임 계산용)

// ---- 얼굴 찾기 (OpenCV) ----
OpenCV opencv;
PImage small;                  // 얼굴 찾기용 작은 화면 (320×240 — 작을수록 빠르다)
float faceX = 320, faceY = 200, faceW = 100;   // 얼굴 가운데·폭 (웹캠 좌표, 부드럽게 따라간다)
int faceSeenMs = -100000;      // 마지막으로 얼굴을 본 시각
boolean faceNow = false;       // 이번 검사에서 얼굴을 찾았는가
final int FACE_GRACE_MS = 4000;   // 얼굴이 잠깐 안 보여도(고개 숙임·돌림) 이 시간 동안은 "사람 있음" (2026-12-11 둔감하게: 2500 → 4000)

// 얼굴 유지 (2026-12-11 추가): 몸이 멈춰 있는데 검출기만 얼굴을 놓친 경우.
// 시험 기록(53초)에서 정지 비율 99% 이상으로 가만히 있는데도 27%의 시간 동안 얼굴을 놓쳤다 (한 번에 최대 1.6초).
// 마지막으로 얼굴을 찾은 뒤 몸이 계속 멈춰 있으면 얼굴도 그 자리에 있다고 보고 FACE_HOLD_MS까지 이어 준다.
// 화면이 크게 흔들리면(정지 비율이 FACE_HOLD_STILL 아래) 끊기므로, 사람이 떠난 것을 오래 붙잡아 두지는 않는다.
// 2026-12-11 둔감하게: 손을 들거나 폭풍으로 화면이 어두워질 때 얼굴이 바로 끊겨 기준이 풀렸다(실제 검출 7%).
//   손을 드는 동안 정지 비율은 0.6~0.95였다 → 기준 0.97 → 0.6, 이어 주는 시간 3초 → 8초.
final int FACE_HOLD_MS = 8000;       // 실제로 찾은 뒤 이 시간까지만 이어 준다
final float FACE_HOLD_STILL = 0.6;   // 정지 비율이 이 이상일 때만 이어 준다
// 검출기 설정: 기본(이웃 3)보다 너그럽게 이웃 2로 찾고, 너무 작은 것(30px 미만, 작은 화면 기준)은 잡음으로 버린다.
// 후보가 여럿이면 직전 얼굴과 가까운 것을 고른다 → 너그러워진 만큼 늘어나는 엉뚱한 후보로 튀지 않게.
final double FACE_SCALE = 1.08;
final int FACE_NEIGHBORS = 2, FACE_MIN_PX = 30, FACE_MAX_PX = 220;
int faceDetectedMs = -100000;        // 검출기가 실제로 얼굴을 찾은 마지막 시각

// 얼굴 자리 고정 (2026-12-11): 처음 얼굴을 찾아 기준을 저장하면 그 자리를 "사람 자리"로 고정한다.
// 그 뒤로는 검출기가 얼굴을 못 찾아도(어두움 · 고개 돌림 · 손에 가림) 사람이 그 자리에 앉아 있는 동안 모든 기능이 그대로 돈다.
// 자리를 떠났는지는 기준 사진과 얼굴 자리를 비교해 본다: 얼굴 자리가 SEAT_EMPTY_CHANGE 넘게 바뀐 채 SEAT_EMPTY_MS 지나면 떠난 것.
// (손을 얼굴 앞에 잠깐 가리거나 폭풍으로 잠깐 어두워지는 것은 몇 초 안에 돌아오므로 떠난 것으로 보지 않는다)
final float SEAT_EMPTY_CHANGE = 0.75;
final int SEAT_EMPTY_MS = 6000;
int seatEmptySinceMs = -1;
float seatChange = 0;                // 얼굴 자리가 기준 사진과 다른 정도 0~1 (점검용)
boolean faceLocked() { return hasBase && refPixels != null && !(seatEmptySinceMs >= 0 && millis() - seatEmptySinceMs > SEAT_EMPTY_MS); }
boolean faceHeld = false;            // 지금 "찾지는 못했지만 멈춰 있어서 이어 주는 중"인가

void initInput() {
  frame = createImage(640, 480, RGB);
  small = createImage(320, 240, RGB);

  // ※ 3D(P3D) 모드에서는 Video 라이브러리가 카메라 영상을 그래픽카드로만 보내서 pixels[]가 전부 0(검정)이 된다.
  //    라이브러리 안의 설정(useGLBufferSink)을 꺼서 pixels[]에 영상이 들어오게 한다.
  //    공개된 설정이 아니라서 자바 리플렉션으로 바꾼다 (2026-11-10 이 노트북에서 확인: 끄기 전 밝기 0 → 끈 뒤 126)
  try {
    java.lang.reflect.Field f = Video.class.getDeclaredField("useGLBufferSink");
    f.setAccessible(true);
    f.set(null, false);
  } catch (Exception e) {
    println("useGLBufferSink를 끄지 못함 — 웹캠 영상이 검게 나올 수 있다: " + e);
  }

  try {
  String[] cams = Capture.list();
  printArray(cams);            // 연결된 카메라 목록 (CH14)
  if (cams.length > 0) {
    try {
      cam = new Capture(this, 640, 480, pickCamera(cams));
      cam.start();
      useCamera = true;
      opencv = new OpenCV(this, 320, 240);
      opencv.loadCascade(OpenCV.CASCADE_FRONTALFACE);   // 정면 얼굴 검출기 (라이브러리에 들어 있다)
    } catch (Exception e) {
      println("웹캠을 열 수 없다 — 정원만 돈다: " + e);
      useCamera = false;
      cameraError = e.toString();
      if (cam != null) { try { cam.stop(); } catch (Exception ignored) {} }
    }
  }
  } catch (Exception e) { useCamera = false; cameraError = e.toString(); println(cameraError); }
}

// 가상 카메라(Virtual)는 건너뛰고 진짜 카메라를 고른다
String pickCamera(String[] cams) {
  for (String c : cams) {
    if (!c.toLowerCase().contains("virtual")) return c;
  }
  return cams[0];
}

// 매 프레임 — 손 흔들기·기울기·자세는 Pose.pde가 판정한다
void updateInput() {
  newCameraFrame = false;
  if (useCamera) {
    try { updateCameraInput(); }
    catch (Exception e) { cameraError = e.toString(); println(cameraError); useCamera = false; }
  }
  if (!cameraFresh()) {
    personCount = 0;
    faceNow = false;
    motionPrimed = false;
    totalMotion = 0;
    stillRatio = 0;
    for (float[] column : motion) java.util.Arrays.fill(column, 0);
  } else personCount = millis() - faceSeenMs < FACE_GRACE_MS ? 10000 : 0;
}

boolean cameraFresh() { return useCamera && cameraLastFrameMs >= 0 && millis() - cameraLastFrameMs < 1000; }
boolean faceReliable() { return cameraFresh() && millis() - faceSeenMs < 450; }

// ================= 웹캠 =================
void updateCameraInput() {
  if (!cam.available()) return;      // 새 프레임이 없으면 지난 값 그대로
  cam.read();
  if (cam.width == 0) return;


  PImage src = cam;
  if (cam.width != 640 || cam.height != 480) {
    src = cam.get();
    src.resize(640, 480);            // 카메라가 다른 크기를 주면 맞춘다
  }
  src.loadPixels();
  frame.loadPixels();
  for (int y = 0; y < 480; y++) {
    for (int x = 0; x < 640; x++) {
      frame.pixels[x + y * 640] = src.pixels[(639 - x) + y * 640];   // 좌우 뒤집기 = 거울
    }
  }
  frame.updatePixels();
  cameraLastFrameMs = millis();
  cameraFrameCount++;
  newCameraFrame = true;

  findMotion();
  findFace();
}

// 밝기를 빠르게: (빨강 + 초록 + 파랑) / 3  (brightness()보다 훨씬 빠르다)
float fastBright(int c) {
  return (((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF)) / 3.0;
}

// ① 칸별 움직임: 칸마다 전 프레임과의 밝기 차이 평균 (06-1 §4-2, 칸 안에서 2픽셀씩 건너뛴다)
void findMotion() {
  // 화면 전체 밝기 변화의 중앙값을 빼서 자동 노출 변화를 손 움직임으로 덜 오인한다.
  float[] shifts = new float[COLS * ROWS];
  float meanSum = 0;
  for (int cx = 0; cx < COLS; cx++) for (int cy = 0; cy < ROWS; cy++) {
    float shift = 0;
    for (int y = cy * CELL; y < (cy + 1) * CELL; y += 2) for (int x = cx * CELL; x < (cx + 1) * CELL; x += 2) {
      int i = x + y * 640;
      float b = fastBright(frame.pixels[i]);
      meanSum += b;
      shift += b - prevBright[i];
    }
    shifts[cx * ROWS + cy] = shift / 100;
  }
  currentMeanBright = meanSum / (COLS * ROWS * 100);
  java.util.Arrays.sort(shifts);
  float exposure = constrain(shifts[shifts.length / 2], -25, 25);
  totalMotion = 0;
  int stillCells = 0;
  for (int cx = 0; cx < COLS; cx++) for (int cy = 0; cy < ROWS; cy++) {
    float sum = 0;
    for (int y = cy * CELL; y < (cy + 1) * CELL; y += 2) for (int x = cx * CELL; x < (cx + 1) * CELL; x += 2) {
      int i = x + y * 640;
      float b = fastBright(frame.pixels[i]);
      if (motionPrimed) sum += abs(b - prevBright[i] - exposure);
      prevBright[i] = b;
    }
    motion[cx][cy] = sum / 100;
    totalMotion += max(0, motion[cx][cy] - MOTION_NOISE);
    if (motion[cx][cy] < stillCell) stillCells++;
  }
  // 첫 프레임은 비교할 전 프레임이 없어 모두 0이므로 정지로 세지 않는다.
  stillRatio = motionPrimed ? stillCells / float(COLS * ROWS) : 0;
  motionPrimed = true;
}

// ② 얼굴 찾기: 2프레임에 한 번, 작은 화면에서 가장 큰 얼굴 하나
void findFace() {
  if (cameraFrameCount % 2 == 1) {
    small.copy(frame, 0, 0, 640, 480, 0, 0, 320, 240);
    opencv.loadImage(small);
    opencv.equalizeHistogram();   // 명암 고르기 (2026-12-11): 어둡거나 역광일 때도 얼굴 윤곽이 드러나게
    Rectangle[] faces = opencv.detect(FACE_SCALE, FACE_NEIGHBORS, 0, FACE_MIN_PX, FACE_MAX_PX);
    Rectangle best = null;
    boolean recent = millis() - faceSeenMs < FACE_GRACE_MS;
    float bestScore = Float.MAX_VALUE;
    for (Rectangle r : faces) {
      float cx = (r.x + r.width / 2.0) * 2, cy = (r.y + r.height / 2.0) * 2, w = r.width * 2;
      if (faceLocked() && dist(cx, cy, baseFX, baseFY) > baseFW * 1.2) continue;   // 고정된 자리에서 먼 후보는 다른 사람·물체
      float score;
      if (recent) {
        if (w < faceW * 0.5 || w > faceW * 2) continue;          // 크기가 확 바뀐 후보는 다른 물체로 본다
        score = dist(cx, cy, faceX, faceY);                      // 직전 얼굴과 가까울수록
      } else {
        score = -w;                                              // 처음 찾을 때는 가장 큰 얼굴
      }
      if (score < bestScore) { bestScore = score; best = r; }
    }
    faceNow = best != null;
    if (faceNow) {
      float nx = (best.x + best.width / 2.0) * 2;   // 작은 화면 → 640×480 좌표
      float ny = (best.y + best.height / 2.0) * 2;
      float nw = best.width * 2;
      boolean jump = millis() - faceSeenMs > FACE_GRACE_MS || dist(nx, ny, faceX, faceY) > faceW * 2;
      float k = jump ? 1 : 0.4;   // 처음 찾았거나 크게 뛰면 바로, 아니면 부드럽게
      faceX += (nx - faceX) * k;
      faceY += (ny - faceY) * k;
      faceW += (nw - faceW) * k;
      faceSeenMs = millis();
      faceDetectedMs = millis();
      faceHeld = false;
    } else if (faceLocked()) {
      // 기준을 저장한 뒤: 못 찾아도 고정된 자리에 있다고 본다 (얼굴 위치는 기준 자리로 천천히 돌아간다)
      faceX += (baseFX - faceX) * 0.2;
      faceY += (baseFY - faceY) * 0.2;
      faceW += (baseFW - faceW) * 0.2;
      faceSeenMs = millis();
      faceHeld = true;
    } else if (motionPrimed && stillRatio >= FACE_HOLD_STILL
               && millis() - faceDetectedMs < FACE_HOLD_MS
               && millis() - faceSeenMs < 450) {
      // 못 찾았지만 몸이 멈춰 있다 → 검출 실패로 보고 얼굴을 그 자리에 둔다 (끊기기 전에만 이어 준다)
      faceSeenMs = millis();
      faceHeld = true;
    } else {
      faceHeld = false;
    }
  }

  // 자리를 떠났는가: 기준 사진과 얼굴 자리 비교 (카메라 프레임마다)
  if (hasBase && refPixels != null) {
    seatChange = zoneChange(baseFX - 0.5 * baseFW, baseFY - 0.6 * baseFW, baseFX + 0.5 * baseFW, baseFY + 0.6 * baseFW);
    if (seatChange > SEAT_EMPTY_CHANGE) { if (seatEmptySinceMs < 0) seatEmptySinceMs = millis(); }
    else seatEmptySinceMs = -1;
  } else {
    seatEmptySinceMs = -1; seatChange = 0;
  }

  // 사람이 있는가: 얼굴을 최근 FACE_GRACE_MS 안에 봤으면 있음
  boolean present = millis() - faceSeenMs < FACE_GRACE_MS;
  personCount = present ? 10000 : 0;
}

// ================= 그리기 =================
// 화면에는 웹캠 속 사람을 그리지 않는다 — 1인칭 시점으로 정원만 보인다 (Character.pde, 2026-11-25).
// 웹캠 화면 점검은 조절판 showCamera → Character.pde의 drawCameraPreview()
