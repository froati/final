// =====================================================
// Rain.pde — 오른손 들기: 비 (2026-12-11 추가)
//
// 오른손을 들고 poseHold초 멈추면 appliedPose = "오른손들기" → 비 목표 1.
// 다른 자세(손 내리고 차렷 등)가 적용되면 비가 그친다.
// 시작하는 순간 번개가 번쩍이고(두 번 깜빡) 천둥이 울린 뒤 1초 안에 어두워진다 — 손을 든 순간과 딱 맞물리게.
// 그칠 때는 몇 초에 걸쳐 천천히 갠다.
//
//   하늘   — 잿빛으로 흐려지고, 구름이 어두워지고, 해가 가려진다 (Scene.drawSky · drawClouds)
//   화면   — 전체가 어둑해지고(먹구름 막) 빗줄기가 바람 방향으로 비스듬히 내린다, 땅에 닿으면 물방울이 튄다
//   정원   — 비를 맞은 씨앗은 빨리 싹튼다 (Scene.updateGarden, 젖은 땅)
//   소리   — 빗소리가 커지고 새소리는 줄어든다 · 시작할 때 천둥(thunder.wav)
//   번개   — 화면이 하얗게 번쩍이고, 먹구름에서 지평선까지 갈라지는 번개 줄기
//            오른손을 계속 들고 있으면 STRIKE_MIN_MS~STRIKE_MAX_MS마다 번개·천둥이 다시 친다
//   폭풍   — 돌풍(storm)이 windX()에 더해져 꽃·잔디·구름·빗줄기·꽃잎이 크게 기운다 (noise로 세기가 출렁인다)
//            꽃이 모두 꽃잎으로 흩날린다(→ 거름): 초당 남은 꽃의 STORM_SHARE_PER_SEC만큼(최소 STORM_FLOWERS_PER_SEC송이)
//            → 비가 다 오면 몇 초 만에 정원의 꽃이 전부 날아간다. 싹은 남는다
//            → 폭풍이 지나가면 싹·씨앗·거름 덕에 다시 피어난다
//
// 햇빛(light)은 바꾸지 않는다: 밤(웅크리기)과 다른 "흐린 낮"이다. 꽃은 그대로 자란다.
//
// 쓰는 기능: 파티클 배열 + 중력 가속 (CH7, CH14 떨어지는 파티클) · lerpColor (CH3) · Minim loop (CH15)
// =====================================================

float rain = 0;                     // 비 세기 0~1
final float RAIN_SEED_BOOST = 2;    // 비 1이면 씨앗 싹트는 속도 +2배 (거름과 더해진다)
final int RAIN_DROPS = 420;         // 빗줄기 최대 개수 (rain에 비례해 그린다)
final float STORM_WIND = 0.9;       // 폭풍 바람 최대 (windX에 더한다 — 움직일 때 바람 최대가 1)
final float STORM_FLOWERS_PER_SEC = 8;  // 비 1일 때 초당 흩날리는 꽃 수 (최소)
final float STORM_SHARE_PER_SEC = 0.35; // 비 1일 때 초당 남은 꽃 중 흩날리는 비율 — 꽃이 많아도 몇 초 안에 다 날아간다
final int STRIKE_MIN_MS = 2500, STRIKE_MAX_MS = 4500;   // 오른손을 계속 들고 있을 때 번개 간격
float storm = 0;                    // 지금 폭풍 바람 (0 ~ STORM_WIND)
float stormFall = 0;                // 지울 꽃 수 누적 (소수점 아래를 다음 프레임으로 넘긴다)
int nextStrikeMs = -1;

float[] dropX = new float[RAIN_DROPS], dropY = new float[RAIN_DROPS];
float[] dropV = new float[RAIN_DROPS], dropLen = new float[RAIN_DROPS], dropEnd = new float[RAIN_DROPS];
ArrayList<PVector> splashes = new ArrayList<PVector>();   // x, y, 나이(0~1)
AudioPlayer rainSnd;
float rainVol = 0;

// 번개 · 천둥 (비가 시작되는 순간 한 번)
boolean rainWasOn = false;
int lightningMs = -100000;          // 번개 친 시각
int thunderAtMs = -1;               // 천둥이 울릴 시각 (빛보다 소리가 늦다)
float flash = 0;                    // 화면 번쩍임 0~1
float[] boltX, boltY;               // 번개 줄기 꺾임점
float[] branchX, branchY;           // 곁가지
AudioSample thunderSnd;

void initRain() {
  for (int i = 0; i < RAIN_DROPS; i++) resetDrop(i, true);
  rainSnd = loadLoop("rain.wav");   // Sound.pde: 반복 재생, 처음엔 소리 0
  thunderSnd = loadShort("thunder.wav");
}

void resetDrop(int i, boolean anywhere) {
  dropX[i] = random(-60, W + 60);
  dropY[i] = anywhere ? random(-H, H) : random(-80, -10);
  dropV[i] = random(7, 11);
  dropLen[i] = random(10, 22);
  // 땅에 닿는 높이: 지평선 아래 어딘가 (멀리 떨어지는 빗방울은 화면 위쪽에서 끝난다)
  dropEnd[i] = random(skyHorizon + 10, H + 20);
}

// 환경 값 갱신 (Scene.updateEnvironment 끝에서 부른다)
void updateRain() {
  boolean on = appliedPose.equals("오른손들기") && !snowMode;   // 팔을 위로 뻗어 눈으로 바뀌면 비바람은 그친다 (Snow.pde)
  if (on && !rainWasOn) {
    strikeLightning();                      // 비가 시작되는 순간
    nextStrikeMs = millis() + int(random(STRIKE_MIN_MS, STRIKE_MAX_MS));
    rain = max(rain, 0.55);                 // 번쩍과 함께 하늘이 바로 어두워진다 (번개 줄기가 잘 보이게)
  }
  rainWasOn = on;
  // 올 때는 빠르게(약 1초), 갤 때는 천천히
  rain = lerp(rain, on ? 1 : 0, smoothRate(on ? 0.07 : 0.012));
  if (rain < 0.002) rain = 0;

  // 오른손을 계속 들고 있으면 번개·천둥이 다시 친다 (손을 내리면 비만 남는다)
  if (on && pose.equals("오른손들기") && nextStrikeMs >= 0 && millis() >= nextStrikeMs) {
    strikeLightning();
    nextStrikeMs = millis() + int(random(STRIKE_MIN_MS, STRIKE_MAX_MS));
  }

  // 폭풍 바람: 비만큼 세지고 noise로 돌풍처럼 출렁인다
  storm = rain * STORM_WIND * (0.55 + 0.45 * noise(millis() * 0.0006));
  updateStormFlowers();

  // 번쩍임: 빠르게 사라지고, 0.15초 뒤 한 번 더 깜빡인다
  int since = millis() - lightningMs;
  if (since > 150 && since < 190) flash = max(flash, 0.75);
  flash *= pow(0.86, frameStep);
  if (thunderAtMs >= 0 && millis() >= thunderAtMs) {
    if (thunderSnd != null) thunderSnd.trigger();
    thunderAtMs = -1;
  }

  int active = int(RAIN_DROPS * rain);
  float slant = windX() * 6 + 1.5;    // 바람 방향으로 비스듬히
  for (int i = 0; i < active; i++) {
    dropV[i] += 0.35 * frameStep;     // 중력 가속 (CH7)
    dropY[i] += dropV[i] * frameStep;
    dropX[i] += slant * frameStep * 0.5;
    if (dropY[i] >= dropEnd[i]) {
      if (dropEnd[i] < H && splashes.size() < 160) splashes.add(new PVector(dropX[i], dropEnd[i], 0));
      resetDrop(i, false);
    }
  }
  for (int i = splashes.size() - 1; i >= 0; i--) {
    PVector s = splashes.get(i);
    s.z += 0.08 * frameStep;
    if (s.z >= 1) splashes.remove(i);
  }
}

// 폭풍에 꽃이 진다: 핀 꽃(봉오리 이상)을 골라 절반은 꽃잎으로 흩날리고(→ 땅에 닿아 거름),
// 절반은 그 자리에서 시든다(→ 꽃까지 피었던 꽃은 씨앗을 남긴다)
void updateStormFlowers() {
  if (rain < 0.3 || flowers.isEmpty()) { stormFall = 0; return; }
  float perSec = max(STORM_FLOWERS_PER_SEC, flowers.size() * STORM_SHARE_PER_SEC);
  stormFall += perSec * rain * frameStep / 60.0;
  while (stormFall >= 1) {
    stormFall -= 1;
    Flower pick = null;
    for (int tries = 0; tries < 12 && pick == null; tries++) {
      Flower f = flowers.get(int(random(flowers.size())));
      if (f.stage >= 1 && !f.dead) pick = f;          // 봉오리 · 꽃 · 시드는 꽃 (싹은 남긴다)
    }
    if (pick == null) {                                // 무작위로 못 찾으면 처음부터 훑는다 → 남김없이
      for (Flower f : flowers) if (f.stage >= 1 && !f.dead) { pick = f; break; }
    }
    if (pick == null) return;
    scatter(pick);                  // 꽃잎이 바람에 날린다 (Petal은 windX를 따른다)
    flowers.remove(pick);
  }
}

// 번개: 먹구름 아래에서 지평선까지 지그재그로 갈라지는 줄기를 만든다
void strikeLightning() {
  lightningMs = millis();
  thunderAtMs = millis() + 350;
  flash = 1;
  int n = 9;
  boltX = new float[n];
  boltY = new float[n];
  float x = random(W * 0.25, W * 0.75);
  for (int k = 0; k < n; k++) {
    boltY[k] = lerp(40, skyHorizon + 6, k / float(n - 1));
    boltX[k] = x;
    x += random(-28, 28);
  }
  // 곁가지: 줄기 중간에서 비스듬히 갈라진다
  int from = int(random(2, 5));
  branchX = new float[4];
  branchY = new float[4];
  float bx = boltX[from], by = boltY[from], dir = random(1) < 0.5 ? -1 : 1;
  for (int k = 0; k < 4; k++) {
    branchX[k] = bx;
    branchY[k] = by;
    bx += dir * random(14, 30);
    by += random(14, 26);
  }
}

// 소리 (updateSound 다음에 부른다 — 새소리 크기를 비만큼 줄여서 덮어쓴다)
void updateRainSound() {
  rainVol = ease(rainVol, rain, 0.04);
  setVolume(rainSnd, rainVol * 0.9);
  setVolume(birds, birdsVol * 0.8 * (1 - rain) * (1 - snow));
}

// 흐린 하늘 색: 맑은 하늘 색을 잿빛 쪽으로 (Scene.drawSky)
color overcast(color c, color grey) { return lerpColor(c, grey, rain * 0.85); }

// 화면에 붙는 2D: 먹구름 막 + 빗줄기 + 물방울 (draw()의 drawNightShade 다음)
void drawRain() {
  if (rain <= 0 && flash < 0.01) return;
  hint(DISABLE_DEPTH_TEST);
  noStroke();
  fill(28, 34, 46, rain * 105);           // 어두운 날씨: 화면 전체를 잿빛으로 누른다
  rect(0, 0, W, H);

  int active = int(RAIN_DROPS * rain);
  float slant = windX() * 6 + 1.5;
  strokeWeight(1);
  for (int i = 0; i < active; i++) {
    float near = map(dropEnd[i], skyHorizon, H, 0.4, 1);   // 가까운(화면 아래에서 끝나는) 빗줄기일수록 진하고 길다
    stroke(200, 212, 228, 140 * near);
    float len = dropLen[i] * near;
    line(dropX[i], dropY[i], dropX[i] - slant * len * 0.12, dropY[i] - len);
  }
  noFill();
  for (PVector s : splashes) {
    float near = map(s.y, skyHorizon, H, 0.4, 1);
    stroke(210, 222, 235, 150 * (1 - s.z) * rain);
    ellipse(s.x, s.y, (4 + s.z * 12) * near, (1.5 + s.z * 3) * near);   // 납작한 물방울 고리가 퍼진다
  }
  // 번개: 화면 전체 번쩍임 → 그 위에 줄기(처음 0.35초)
  noStroke();
  if (flash > 0.01) {
    fill(235, 240, 255, flash * 170);
    rect(0, 0, W, H);
  }
  if (boltX != null && millis() - lightningMs < 350) {
    float a = 1 - (millis() - lightningMs) / 350.0;   // 번쩍임과 따로 0.35초에 걸쳐 사라진다
    for (int pass = 0; pass < 3; pass++) {   // 넓은 번짐 → 좁은 번짐 → 밝은 심
      if (pass == 0) { stroke(150, 175, 255, 70 * a); strokeWeight(14); }
      else if (pass == 1) { stroke(190, 210, 255, 170 * a); strokeWeight(6); }
      else { stroke(255, 255, 255, 255 * a); strokeWeight(3); }
      for (int k = 0; k < boltX.length - 1; k++) line(boltX[k], boltY[k], boltX[k + 1], boltY[k + 1]);
      strokeWeight(pass == 2 ? 1.5 : 3);
      for (int k = 0; k < branchX.length - 1; k++) line(branchX[k], branchY[k], branchX[k + 1], branchY[k + 1]);
    }
    strokeWeight(1);
  }
  noStroke();
  hint(ENABLE_DEPTH_TEST);
}

void closeRain() {
  if (rainSnd != null) { rainSnd.close(); rainSnd = null; }
  if (thunderSnd != null) { thunderSnd.close(); thunderSnd = null; }
}
