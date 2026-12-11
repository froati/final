// =====================================================
// Snow.pde — 오른손을 든 채 손목을 꺾으면: 비바람 대신 눈 · 꽃이 시든다 (2026-12-11 추가)
//
// ① 손목 꺾기 감지 (updateFlick)
//   관절 추적이 아니라 칸별 움직임(Vision)으로 본다: 오른손을 든 채 "팔은 멈추고 손 부분만 짧게 한 번" 움직였다가 다시 멈춤.
//   - 폭풍이 이미 적용된 뒤(appliedPose = 오른손들기)에만 받는다 → 손을 드는 동작을 꺾기로 오인하지 않는다
//   - 오른손 자리(얼굴 오른쪽 위)에서 FLICK_MIN_CELLS칸 이상 움직임이 시작돼 FLICK_MAX_MS 안에 FLICK_QUIET_CELLS칸 이하로 잦아들면 1번
//   - 여러 번 오가는 손 흔들기(나비)·몸통 움직임은 빼고, 한 번 꺾은 뒤 FLICK_COOLDOWN_MS 동안은 다시 받지 않는다
//   - 실제 몸으로 숫자를 맞춰야 한다 (TEST LOG의 handR · flick 칸)
//
// ② 눈 (updateSnow · drawSnow)
//   한 번 꺾으면 손을 들고 있는 동안 계속 눈이 내린다(다시 꺾어도 그대로).
//   손을 내리고 가만히 있어 다른 자세가 적용되면 눈이 그치고, 쌓인 눈이 녹아 원래 정원으로 돌아간다.
//   하늘   — 옅은 잿빛으로, 해는 흐릿하게 (Scene.drawSky의 wintry)
//   눈송이 — noise로 하늘하늘 흔들리며 천천히 내린다, 크기·밝기로 원근
//   땅     — 눈이 올수록 하얗게 쌓인다(snowCover), 그치면 녹는다
//   정원   — 꽃이 초당 SNOW_WILT_PER_SEC송이씩 시든다(→ 씨앗), 추워서 새로 자라거나 싹트지 않는다
//
// 쓰는 기능: 파티클 배열 + noise 흔들림 (CH6, CH7) · lerpColor (CH3) · 시간 비교 조건 (CH5)
// =====================================================

// ---- ① 손목 꺾기 ----
final int FLICK_MIN_CELLS = 3;       // 이만큼 이상 움직이면 꺾기 시작으로 본다
final int FLICK_QUIET_CELLS = 1;     // 이만큼 이하로 잦아들면 꺾기 끝
final int FLICK_MAX_MS = 450;        // 시작부터 끝까지 이 안이어야 "짧게 한 번"
final int FLICK_COOLDOWN_MS = 1500;  // 한 번 꺾은 뒤 다시 받지 않는 시간
int flickStartMs = -1;
int lastFlickMs = -100000;
int flickCount = 0;

void updateFlick() {
  if (!newCameraFrame) return;
  boolean armed = !snowMode && appliedPose.equals("오른손들기") && pose.equals("오른손들기") && inputReady()
                  && !waving && waveTracker.reversals < 2 && millis() - lastFlickMs > FLICK_COOLDOWN_MS;
  if (!armed) { flickStartMs = -1; return; }
  int now = millis();
  if (flickStartMs < 0) {
    if (handCellsR >= FLICK_MIN_CELLS && handCellsL <= 1) flickStartMs = now;   // 오른손만 움직이기 시작
  } else if (now - flickStartMs > FLICK_MAX_MS) {
    flickStartMs = -1;                                                         // 너무 길다 → 꺾기가 아니라 큰 동작
  } else if (handCellsR <= FLICK_QUIET_CELLS) {
    flickStartMs = -1;                                                         // 짧게 움직였다가 멈춤 = 꺾기
    lastFlickMs = now;
    flickCount++;
    snowMode = true;                                                           // 손을 들고 있는 동안 계속 눈
    println("손목 꺾기 " + flickCount + " → 눈");
  }
}

// ---- ② 눈 ----
final int SNOW_FLAKES = 360;
final float SNOW_WILT_PER_SEC = 10;  // 눈 1일 때 초당 시드는 꽃 수
boolean snowMode = false;            // 손목을 꺾으면 켜지고, 손을 내리면 꺼진다
float snow = 0;                      // 눈 세기 0~1
float snowCover = 0;                 // 땅에 쌓인 눈 0~1
float snowWilt = 0;                  // 시들 꽃 수 누적
float[] flakeX = new float[SNOW_FLAKES], flakeY = new float[SNOW_FLAKES];
float[] flakeV = new float[SNOW_FLAKES], flakeS = new float[SNOW_FLAKES], flakeT = new float[SNOW_FLAKES];

void initSnow() {
  for (int i = 0; i < SNOW_FLAKES; i++) resetFlake(i, true);
}

void resetFlake(int i, boolean anywhere) {
  flakeX[i] = random(-40, W + 40);
  flakeY[i] = anywhere ? random(-H, H) : random(-40, -5);
  flakeS[i] = random(1.5, 5);                 // 클수록 가까운 눈송이
  flakeV[i] = map(flakeS[i], 1.5, 5, 0.5, 1.6);
  flakeT[i] = random(1000);
}

// 환경 값 갱신 (Scene.updateEnvironment — updateRain 다음)
void updateSnow() {
  boolean weather = appliedPose.equals("오른손들기");
  if (!weather) snowMode = false;             // 손을 내리면 눈 끝 → 다음에는 다시 폭풍부터
  boolean on = weather && snowMode;
  snow = lerp(snow, on ? 1 : 0, smoothRate(on ? 0.04 : 0.03));
  if (snow < 0.002) snow = 0;
  // 쌓이기: 눈이 오면 약 8초에 걸쳐 하얗게, 그치면 약 5초에 걸쳐 녹아 원래 땅으로
  snowCover = constrain(snowCover + (snow > 0.3 ? 0.002 * snow : -0.0035) * frameStep, 0, 1);

  int active = int(SNOW_FLAKES * snow);
  for (int i = 0; i < active; i++) {
    flakeY[i] += flakeV[i] * frameStep;
    flakeX[i] += ((noise(flakeT[i], frameCount * 0.01) - 0.5) * 1.6 + windX() * 1.5) * frameStep;   // 하늘하늘
    if (flakeY[i] > H + 10 || flakeX[i] < -60 || flakeX[i] > W + 60) resetFlake(i, false);
  }

  // 추위에 꽃이 시든다 (꽃까지 피었던 꽃은 다 시들면 씨앗을 남긴다 — Scene.updateGarden)
  if (snow > 0.4 && !flowers.isEmpty()) {
    snowWilt += SNOW_WILT_PER_SEC * snow * frameStep / 60.0;
    while (snowWilt >= 1) {
      snowWilt -= 1;
      Flower pick = null;
      for (int tries = 0; tries < 12 && pick == null; tries++) {
        Flower f = flowers.get(int(random(flowers.size())));
        if (f.stage < 3 && !f.dead) pick = f;
      }
      if (pick == null) break;
      pick.stage = 3;
    }
  } else snowWilt = 0;
}

// 겨울 하늘 색: 지금 하늘 색을 옅은 잿빛 쪽으로 (Scene.drawSky)
color wintry(color c, color pale) { return lerpColor(c, pale, snow * 0.8); }

// 화면에 붙는 2D: 차가운 빛 + 쌓인 눈 + 눈송이 (draw()의 drawRain 다음)
void drawSnow() {
  if (snow <= 0 && snowCover <= 0) return;
  hint(DISABLE_DEPTH_TEST);
  noStroke();
  fill(225, 232, 245, snow * 55);             // 차갑고 하얀 빛
  rect(0, 0, W, H);
  if (snowCover > 0) {                        // 땅에 쌓인 눈: 지평선 쪽은 옅고 가까울수록 진하게
    beginShape(QUADS);
    fill(240, 244, 250, snowCover * 90);
    vertex(0, skyHorizon + 4);
    vertex(W, skyHorizon + 4);
    fill(245, 248, 252, snowCover * 185);
    vertex(W, H);
    vertex(0, H);
    endShape();
  }
  int active = int(SNOW_FLAKES * snow);
  for (int i = 0; i < active; i++) {
    float a = map(flakeS[i], 1.5, 5, 140, 240);
    fill(255, 255, 255, a);
    ellipse(flakeX[i], flakeY[i], flakeS[i], flakeS[i]);
  }
  hint(ENABLE_DEPTH_TEST);
}
