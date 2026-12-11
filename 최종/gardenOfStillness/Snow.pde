// =====================================================
// Snow.pde — 오른손을 든 채 팔을 위로 쭉 뻗으면: 비바람 대신 눈 · 꽃이 시든다 (2026-12-11 추가)
//
// ① 팔 뻗기 감지 (updateReach)
//   처음에는 "손목 꺾기"(짧은 움직임)로 바꿨지만, 실제 시연에서 손을 얼굴 옆에 굽혀 든 채 꺾으면
//   움직임이 너무 작아 잘 잡히지 않았다. 그래서 크고 화면에서도 잘 보이는 "팔을 위로 쭉 뻗기"로 바꿨다.
//   - 굽혀 든 손은 얼굴 옆 칸(sideR)에 크게 걸린다(시연 기록 0.55~0.9). 팔을 위로 쭉 뻗으면 손이 그 칸을 떠나 sideR이 0 가까이로 떨어진다.
//     머리 위 칸(reachR)은 손이 화면 위 끝을 넘어가 0.13 넘게 오르지 않았다 → 주 신호는 sideR, reachR은 보조.
//   시연 기록 2번(2026-12-11)에서 본 값:
//              얼굴 옆 sideR   머리 옆 위 upR   머리 위 reachR
//     굽혀 듦     0.15~0.37        0.20~0.30        0.00~0.07
//     위로 뻗음   0.00~0.06        0.32~0.50        0.11~0.23
//     내리는 중   0.00~0.01        0.00~0.10        0
//   → 뻗음: sideR < REACH_SIDE_OUT 이고 (reachR > REACH_ON 또는 upR > REACH_UP) — 손을 내릴 때(옆 칸도 위 칸도 빔)와 구별
//   REACH_HOLD_MS 이어져야 눈으로 바뀐다. 한 번 눈이 오면 팔을 굽혀도 그대로 — 손을 내려야 그친다.
//   - 폭풍이 시작되고 REACH_ARM_DELAY_MS 안에는 받지 않는다 → 처음부터 쭉 뻗어 들어도 폭풍이 먼저 보인다
//   - 실제 몸으로 숫자를 맞춰야 한다 (TEST LOG의 reachR · reach 칸)
//
// ② 눈 (updateSnow · drawSnow)
//   한 번 뻗으면 손을 들고 있는 동안 계속 눈이 내린다(굽혀도 그대로). 손을 내리고 가만히 있으면 그치고 쌓인 눈이 녹는다.
//   하늘   — 옅은 잿빛으로, 해는 흐릿하게 (Scene.drawSky의 wintry)
//   눈송이 — noise로 하늘하늘 흔들리며 천천히 내린다, 크기·밝기로 원근
//   땅     — 눈이 올수록 하얗게 쌓인다(snowCover), 그치면 녹는다
//   정원   — 꽃이 초당 SNOW_WILT_PER_SEC송이씩 시든다(→ 씨앗), 추워서 새로 자라거나 싹트지 않는다
//
// 쓰는 기능: 파티클 배열 + noise 흔들림 (CH6, CH7) · lerpColor (CH3) · 시간 비교 조건 (CH5)
// =====================================================

// ---- ① 팔 뻗기 ----
final float REACH_SIDE_OUT = 0.08;    // 얼굴 옆 칸이 이만큼 아래면 손이 옆을 떠난 것
final float REACH_ON = 0.07;          // 뻗음: 머리 위 칸이 이만큼 넘게 바뀜
final float REACH_UP = 0.28;          // 또는 머리 옆 위 칸이 이만큼 넘게 바뀜 (굽혀 든 손은 0.30 아래)
final int REACH_HOLD_MS = 400;        // 뻗음 · 굽힘이 이만큼 이어져야 바뀐다 (잠깐 스치는 것 거르기)
final int REACH_ARM_DELAY_MS = 1200;  // 폭풍이 시작되고 이만큼 지나야 받는다
int stormSinceMs = -1;                // 폭풍(오른손 들기)이 적용된 시각
int reachChangeMs = -1;               // 뻗음/굽힘 후보가 시작된 시각
float reachR = 0;                     // 머리 위 오른쪽 칸이 기준과 다른 정도 0~1 (점검용)
int reachCount = 0;                   // 뻗어서 눈이 온 횟수

void updateReach() {
  if (!newCameraFrame) return;
  boolean storm = appliedPose.equals("오른손들기");
  if (!storm) stormSinceMs = -1;
  else if (stormSinceMs < 0) stormSinceMs = millis();
  reachR = 0;
  if (!storm || !hasBase || refPixels == null || !inputReady()) { reachChangeMs = -1; return; }
  float fx = regionFX, fy = regionFY, fw = regionFW;
  reachR = zoneChange(fx + 0.2 * fw, fy - 3 * fw, fx + 1.8 * fw, fy - 1.1 * fw);   // 머리 위 오른쪽 (오른손이 쭉 올라가는 자리)
  if (millis() - stormSinceMs < REACH_ARM_DELAY_MS) { reachChangeMs = -1; return; }
  // 지금 상태와 반대쪽으로 넘어가는 중인가
  if (sideR > 1 || upR > 1 || reachR > 1) { reachChangeMs = -1; return; }   // 비율이 1을 넘는 값은 계산이 흔들린 프레임 — 건너뛴다
  boolean extended = sideR < REACH_SIDE_OUT && (reachR > REACH_ON || upR > REACH_UP);
  if (snowMode || !extended || !pose.equals("오른손들기")) { reachChangeMs = -1; return; }
  if (reachChangeMs < 0) reachChangeMs = millis();
  if (millis() - reachChangeMs >= REACH_HOLD_MS) {
    reachChangeMs = -1;
    snowMode = true;              // 손을 내릴 때까지 계속 눈 (팔을 굽혀도 그대로)
    reachCount++;
    println("팔 뻗음 " + reachCount + " → 눈");
  }
}

// ---- ② 눈 ----
final int SNOW_FLAKES = 360;
final float SNOW_WILT_PER_SEC = 10;  // 눈 1일 때 초당 시드는 꽃 수
boolean snowMode = false;            // 팔을 위로 뻗으면 켜지고, 손을 내리면 꺼진다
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
