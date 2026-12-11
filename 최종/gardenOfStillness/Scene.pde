// =====================================================
// Scene.pde — 환경 값과 정원의 규칙 (담당 B) — 3D
// 관객의 행동은 환경 값의 "목표"만 옮긴다. 화면의 변화는 모두 아래 규칙의 결과다 (06-1 §4-4).
//
// ★ 성장 계수 growthFactor() = calm × light  (06-1 §4-4 "자라기": growSpeed × calm × light)
//   가만히 서 있음(차렷, 햇빛 0.5)  ×1 — 멈춰 있는 동안 시간이 지나면 핀다
//   두 손 들고 멈춤(햇빛 1)         ×2 — 빠르게
//   왼손만 들고 멈춤 — 피어 있는 꽃의 시듦을 시작
//   오른손 든 채 팔 위로 쭉 뻗기    눈 — 꽃이 시들고 자라지 않는다 (Snow.pde, 2026-12-11)
//   오른손 들고 멈춤                폭풍 — 번개·비·돌풍, 꽃이 전부 흩날린다, 씨앗 싹틈 +RAIN_SEED_BOOST (Rain.pde, 2026-12-11)
//   걷다가 멈춤                     발밑에서 꽃 물결이 원을 그리며 퍼진다 (Spot.pde, 2026-12-11)
//   움직임                          ×0 — 고요함이 0 → 자라지 않는다 (게다가 흩날린다)
//   웅크리고 멈춤(햇빛 0)           ×0 — 해가 져서 멈춘다 (반딧불이)
//   아무도 없음                     ×0 — 자라지 않고 늙기만 한다 → 시들고 씨앗을 남긴다
// =====================================================

// ---- 환경 값 (모두 0~1) ----
float calm = 0;            // 고요함
float light = 0.5;         // 햇빛
float lightTarget = 0.5;   // 햇빛이 따라가는 목표 — 자세가 2초 유지되면 바뀐다
float wind = 0;            // 바람 세기 — 움직이면 돌풍 (오른쪽으로)
float breeze = 0;          // 산들바람 -1~1 — 몸을 기울인 쪽으로 분다 (B4-5, lean을 따라간다)
// 거름(soil)은 Soil.pde (B4-1)

// 실제로 옆으로 미는 바람 (+ 오른쪽, - 왼쪽) — 꽃·씨앗·꽃잎·잔디가 이 값을 쓴다
float windX() {
  return wind + breeze + storm;   // storm: 오른손 들기 폭풍 (Rain.pde)
}

// ---- 안내 문구 (B4-4) ----
int stillZeroSinceMs = -1;   // 사람이 있는데 고요함이 0인 상태가 시작된 시각 (-1이면 아님)
float hintAlpha = 0;

// ---- 2초 유지 판단 ----
String heldPose = "없음";
String appliedPose = "차렷";
int recoverySeedMs = -10000;
int scatteredFlowers = 0;
int lastScatteredMs = -10000;

// ---- 왼손 들기: 꽃 시들기 ----
final int LEFT_WILT_HOLD_MS = 1200;
int leftWiltSince = -1;
boolean leftWiltTriggered = false;
int poseStartMs = 0;

// ---- 정원에 사는 것들 ----
final int MAX_FLOWERS = 500;   // 2026-12-11: 300 → 500 (500송이에서도 32fps 이상)
final int MAX_SEEDS = 100;
final int START_SEEDS = 70;      // 처음 평원에 있는 씨앗 수 — 06-1 §3-1 "앞사람이 남긴 씨앗" 자리
ArrayList<Flower> flowers = new ArrayList<Flower>();
ArrayList<Seed> seeds = new ArrayList<Seed>();
ArrayList<Petal> petals = new ArrayList<Petal>();
ArrayList<Firefly> fireflies = new ArrayList<Firefly>();
ArrayList<Sparkle> sparkles = new ArrayList<Sparkle>();
ArrayList<Butterfly> butterflies = new ArrayList<Butterfly>();
ArrayList<Vine> vines = new ArrayList<Vine>();
color[] palette;

// 새 꽃(싹)을 정원에 넣는 곳은 모두 여기를 거친다 — 상한 확인 + "똑" 소리 (B3-3)
boolean addFlower(Flower f) {
  if (flowers.size() >= MAX_FLOWERS) return false;
  flowers.add(f);
  playSprout();
  return true;
}

void initScene() {
  palette = new color[] {
    color(255, 140, 170),  // 분홍
    color(255, 200, 90),   // 노랑
    color(190, 150, 255),  // 보라
    color(255, 248, 235),  // 흰색
    color(120, 190, 255),  // 하늘
    color(255, 120, 100)   // 다홍
  };
  sowMeadow();
}

// 평원 여기저기에 씨앗을 뿌린다 — 처음에는 잔디만 보이고, 관객이 멈춰 있으면 여기서 꽃이 난다
void sowMeadow() {
  for (int i = 0; i < START_SEEDS; i++) {
    PVector p = randomMeadowPoint(40, -900);
    seeds.add(new Seed(p.x, p.y, p.z, palette[int(random(palette.length))]));
  }
}

// ★ 성장 계수 (위 설명 참고)
float growthFactor() {
  if (!inputReady() || light < 0.03) return 0;
  return calm * light * (1 - snow);   // 눈: 추워서 자라지 않는다 (Snow.pde)
}

// 차렷으로 가만히 서 있을 때(calm 1 × light 0.5) 대비 몇 배인가 — 화면 표시용
float growthRelative() {
  return growthFactor() / 0.5;
}

// 왼손만 든 상태에서 가만히 유지하면, 손을 내릴 때까지 한 번만 실행한다.
void updateLeftHandWilt() {
  if (!inputReady()) {
    leftWiltSince = -1;
    return;
  }
  if (upL < 0.12 && !pose.equals("왼손들기")) leftWiltTriggered = false;
  boolean holding = pose.equals("왼손들기") && rawPose.equals("왼손들기")
    && upR < 0.12 && bodyStill() && !waveCandidate && !waving;
  if (!holding) {
    leftWiltSince = -1;
    return;
  }
  if (leftWiltTriggered) return;
  if (leftWiltSince < 0) leftWiltSince = millis();
  if (millis() - leftWiltSince < LEFT_WILT_HOLD_MS) return;

  leftWiltTriggered = true;
  for (Flower flower : flowers) {
    if (flower.stage == 2 && !flower.dead) {
      flower.age = max(flower.age, flower.lifespan);
      flower.stage = 3;
      flower.wiltByHand = true;
    }
  }
}

// ---------- 환경 값 갱신 ----------
float activePoseHold() { return demoMode ? min(poseHold, 1.2) : poseHold; }
float smoothRate(float k) { return 1 - pow(1-k, frameStep); }

// 고요함 목표 (2026-12-11): 멈춘 칸 비율로 계산한다.
// stillRatioMin(90%) 이상 멈춤 = 1, 거기서 20%p 더 움직이면(70%) = 0.
final float CALM_BAND = 0.2;
float stillCalmTarget() { return constrain((stillRatio - (stillRatioMin - CALM_BAND)) / CALM_BAND, 0, 1); }
int lastQuietMs = -100000;

void updateEnvironment() {
  float target = inputReady() ? stillCalmTarget() : 0;
  calm = lerp(calm, target, smoothRate(demoMode ? 0.04 : 0.02));
  if (!pose.equals(heldPose)) { heldPose = pose; poseStartMs = millis(); }
  // 자세 적용 조건 "멈춤"도 같은 비율로 보고, STILL_GRACE_MS 이내의 짧은 끊김은 허용한다.
  if (inputReady() && bodyStill() && !waveCandidate && !waving) lastQuietMs = millis();
  boolean settled = hasBase && millis() - lastQuietMs < STILL_GRACE_MS;
  if (!settled) poseStartMs = millis();
  float heldSec = (millis()-poseStartMs)/1000.0;
  if (settled && heldSec >= activePoseHold() && calm > 0.6) {
    appliedPose = pose;
    if (pose.equals("두손들기")) lightTarget = 1;
    else if (pose.equals("웅크리기")) lightTarget = 0;
    else lightTarget = 0.5;  // 왼손/팔벌리기도 밤에서 확실히 복귀
  }
  updateLeftHandWilt();
  light = lerp(light, lightTarget, smoothRate(demoMode ? 0.025 : 0.01));
  // 바람도 멈춘 칸 비율로: 기준(90%) 이상 멈춤 = 0, 거기서 30%p 더 움직이면(60%) = 최대.
  // (움직임 합으로 계산하면 가만히 있어도 잡음 때문에 바람이 0.8까지 올랐다)
  float windNow = inputReady() ? constrain((stillRatioMin - stillRatio) / 0.3, 0, 1) : 0;
  wind = max(wind * pow(0.96, frameStep), windNow);
  breeze = lerp(breeze, inputReady() ? lean*0.5 : 0, smoothRate(0.03));
  updateSoil();
  updateRain();   // 오른손 들기 → 폭풍 (Rain.pde)
  updateSnow();   // 오른손 든 채 팔 위로 뻗기 → 눈 (Snow.pde)
}

// ---------- 매 프레임 규칙 ----------
void updateGarden() {
  // 다음 관객도 멈춤을 경험할 수 있도록 소량의 휴면 씨앗을 유지한다.
  if (inputReady() && calm > 0.6 && light > 0.1 && flowers.size() < 12 && seeds.size() < 6 && millis()-recoverySeedMs > 4000) {
    for (int k=0; k<6; k++) {
      PVector p = randomMeadowPoint(20, -500);
      seeds.add(new Seed(p.x, p.y, p.z, palette[int(random(palette.length))]));
    }
    recoverySeedMs = millis();
  }
  // ※ 2026-11-11: "몸(실루엣 가장자리)에서 싹 트기"를 뺐다 — 꽃이 사람 몸에 붙어 보이고,
  //    사람이 움직이면 허공에 남았다. 꽃은 땅(씨앗)에서만 자란다 (06-1 §4-4 수정)

  updateSpot();   // 걷다가 멈춘 자리 (Spot.pde)

  // ① 씨앗: 떨어지고, 내려앉고, 고요한 시간을 누적해 싹튼다 (색은 부모 색 + 조금의 변화)
  for (int i = seeds.size() - 1; i >= 0; i--) {
    Seed s = seeds.get(i);
    s.update();
    // 비 맞은 땅이면 더 빨리 싹튼다 (Seed.readyToSprout의 기본 누적에 더한다 — 조건도 같다)
    if (rain > 0 && s.landed && inputReady() && calm > 0.6 && light > 0.1) {
      s.sproutProgress += frameStep * calm * RAIN_SEED_BOOST * rain * (demoMode ? 3 : 1);
    }
    if (s.readyToSprout() && flowers.size() < MAX_FLOWERS) {
      addFlower(new Flower(s.x, s.y, s.z, mutate(s.c)));
      seeds.remove(i);
    } else if (s.offScreen()) {
      seeds.remove(i);
    }
  }

  // 한 번의 큰 쓸기로 정원 전체가 사라지지 않도록 220ms당 최대 3송이만 흩날린다.
  if (scatterPulse && inputReady()) scatterNearHand();
  // ② 꽃
  for (int i = flowers.size() - 1; i >= 0; i--) {
    Flower f = flowers.get(i);
    f.update();

    if (f.dead) {
      if (f.bloomed) dropSeeds(f);
      flowers.remove(i);
    }
  }

  // ③ 꽃잎
  for (int i = petals.size() - 1; i >= 0; i--) {
    Petal p = petals.get(i);
    p.update();
    if (p.done) petals.remove(i);
  }

  // ④ 덩굴 (B4-3) · 나비 (B4-2)
  updateVines();
  updateButterflies();

  // ⑤ 반딧불이 · 반짝이 · 안내 문구
  updateFireflies();
  updateSparkles();
  updateHint();
}

void scatter(Flower f) {
  for (int k = 0; k < f.petalCount; k++) {
    petals.add(new Petal(f.headX(), f.headY(), f.z, f.currentColor()));
  }
}

// 시든 꽃 → 씨앗 1~3개. 씨앗은 꽃보다 조금 뒤(평원 쪽)로 날아가 떨어진다
// 나비가 다른 꽃의 꽃가루를 옮겨 준 꽃이면 씨앗 색 = 두 색의 중간 (B4-2)
void dropSeeds(Flower f) {
  color seedColor = f.petalColor;
  if (f.pollinated) seedColor = lerpColor(f.petalColor, f.pollenColor, 0.5);
  int n = int(random(1, 4));
  for (int k = 0; k < n; k++) {
    float sz = min(f.z - random(0, 150), 40);
    seeds.add(new Seed(f.headX(), f.headY(), sz, seedColor));
    if (seeds.size() > MAX_SEEDS) seeds.remove(0);
  }
}

color mutate(color c) {
  float r = constrain(red(c) + random(-25, 25), 40, 255);
  float g = constrain(green(c) + random(-25, 25), 40, 255);
  float b = constrain(blue(c) + random(-25, 25), 40, 255);
  return color(r, g, b);
}

// 아래쪽 손은 화면 아래의 정원을 쓸어 준다. 웹캠 y와 원근 투영된 꽃머리 y는 같지 않다.
// 실제 손이 지나간 가로 칸(최근 0.25초 + 양옆 한 칸 여유) 안에서만 고른다.
// 해당 위치에 꽃이 없으면 다른 위치의 꽃으로 대체하지 않는다.
boolean sweepHitsScreenX(float sx) {
  for (int cx=0; cx<COLS; cx++) {
    if (millis()-sweepColumnSeen[cx] <= 250 && abs(sx-(cx*CELL+CELL/2)) <= CELL*1.5) return true;
  }
  return false;
}
void scatterNearHand() {
  float targetX = constrain(scatterX, 0, W);
  for (int n=0; n<3; n++) {
    Flower best = null; float bestDistance = Float.MAX_VALUE;
    for (Flower f : flowers) {
      if (f.stage < 1 || f.dead) continue;
      float sx = webcamViewX(f.headX(), f.z), sy = webcamViewY(f.headY(), f.z);
      if (sx < 0 || sx > W || sy < 0 || sy > H || !sweepHitsScreenX(sx)) continue;
      float d = abs(sx-targetX);
      if (d < bestDistance) { bestDistance = d; best = f; }
    }
    if (best == null) break;
    scatter(best); flowers.remove(best); scatteredFlowers++; lastScatteredMs = millis();
  }
}

// 조절판의 resetGarden 버튼
void resetGarden() {
  flowers.clear();
  seeds.clear();
  petals.clear();
  sparkles.clear();
  butterflies.clear();
  vines.clear();
  leftVine = null;
  rightVine = null;
  fireflies.clear();
  calm = wind = breeze = 0; light = lightTarget = 0.5;
  leftWiltSince = -1; leftWiltTriggered = false;
  heldPose = "없음"; appliedPose = "차렷"; poseStartMs = millis();
  bloomRung = false; bloomShownMs = -100000; stillZeroSinceMs = -1; hintAlpha = 0;
  lastWavingMs = -100000; lastButterflyMs = -100000; recoverySeedMs = millis();
  resetGestures(); lastScatterMs = -10000; scatteredFlowers = 0; lastScatteredMs = -10000;
  clearSoil();
  sowMeadow();     // 처음처럼 잔디 평원 + 땅속 씨앗
}

// ---------- 그리기 ----------

// 하늘·해·먼 언덕 — 화면에 붙은 2D 배경 (깊이 검사를 끄고 그려서 3D 물체 뒤에 깔린다)
void drawSky() {
  background(0);   // P3D에서는 background()가 깊이 기록도 지운다 — 빼면 전 프레임의 흔적이 남는다
  hint(DISABLE_DEPTH_TEST);
  color top, horizon;
  if (light < 0.5) {
    float t = light / 0.5;
    top = lerpColor(color(12, 16, 40), color(60, 125, 205), t);
    horizon = lerpColor(color(40, 42, 80), color(205, 222, 236), t);
  } else {
    float t = (light - 0.5) / 0.5;
    top = lerpColor(color(60, 125, 205), color(28, 108, 220), t);       // 맑은 날: 위는 진한 파랑
    horizon = lerpColor(color(205, 222, 236), color(208, 230, 248), t); // 지평선 쪽은 옅은 하늘색
  }
  // 비 (Rain.pde): 하늘이 잿빛으로 흐려진다
  top = overcast(top, color(62, 70, 84));
  horizon = overcast(horizon, color(118, 126, 136));
  // 눈 (Snow.pde): 옅은 잿빛 겨울 하늘
  top = wintry(top, color(168, 176, 190));
  horizon = wintry(horizon, color(214, 219, 228));
  noStroke();
  beginShape(QUADS);                 // 꼭짓점 색이 다른 사각형 = 그러데이션
  fill(top);
  vertex(0, 0);
  vertex(W, 0);
  fill(horizon);
  vertex(W, skyHorizon + 20);
  vertex(0, skyHorizon + 20);
  endShape();
  rect(0, skyHorizon + 20, W, H);   // 지평선 아래는 땅이 덮지만 혹시 빈 곳이 보일 때를 대비

  // 시점이 옆으로 움직이면 먼 것일수록 조금만 움직인다 (시차 — 입체감)
  float shift = -(eyeX - W / 2.0);


  // 뭉게구름 — 천천히 오른쪽으로 흘러간다
  drawClouds(shift);

  // 해: light가 클수록 높이 뜬다
  float sunY = map(light, 0, 1, skyHorizon + 30, 60);
  float sunX = 530 + shift * 0.03;
  float sunA = (1 - rain * 0.9) * (1 - snow * 0.7);   // 비가 오면 먹구름 뒤로, 눈이 오면 흐릿하게
  fill(255, 230, 150, 60 * sunA);
  ellipse(sunX, sunY, 110, 110);
  fill(255, 236, 170, 255 * sunA);
  ellipse(sunX, sunY, 56, 56);

  // 먼 언덕: 지평선 위로 아주 낮고 완만하게 (먼 것일수록 하늘색에 묻힌다)
  color farHill = lerpColor(horizon, color(70, 95, 105), 0.35);
  color nearHill = lerpColor(horizon, color(70, 120, 60), 0.55);
  fill(farHill);
  ellipse(500 + shift * 0.05, skyHorizon + 4, 420, 14);          // 멀리 푸르스름한 능선
  ellipse(60 + shift * 0.05, skyHorizon + 4, 260, 10);
  fill(nearHill);
  ellipse(180 + shift * 0.08, skyHorizon + 6, 300, 26);          // 가까운 낮은 둔덕
  ellipse(420 + shift * 0.08, skyHorizon + 7, 520, 12);
  hint(ENABLE_DEPTH_TEST);
}

// ---------- 뭉게구름 ----------
// 구름 하나 = 동그라미 여러 개. 아래는 평평하고 위는 몽글몽글하게, 밑면은 살짝 회색.
// 지평선에 가까울수록 작고 납작하다 (멀리 있는 구름).
final int CLOUD_COUNT = 11;
float[] cloudX, cloudY, cloudS, cloudSpeed;
float[][] puffDX, puffDY, puffR;

void initClouds() {
  cloudX = new float[CLOUD_COUNT];
  cloudY = new float[CLOUD_COUNT];
  cloudS = new float[CLOUD_COUNT];
  cloudSpeed = new float[CLOUD_COUNT];
  puffDX = new float[CLOUD_COUNT][];
  puffDY = new float[CLOUD_COUNT][];
  puffR = new float[CLOUD_COUNT][];
  for (int i = 0; i < CLOUD_COUNT; i++) {
    float depth = random(1);                          // 0 = 높고 가까운 구름 · 1 = 지평선 가까이 먼 구름
    cloudY[i] = lerp(30, skyHorizon - 18, depth * depth * 0.4 + depth * 0.6);
    cloudS[i] = lerp(0.8, 0.32, depth);
    cloudX[i] = -80 + (i + random(0.15, 0.85)) * (W + 160) / CLOUD_COUNT;   // 가로로 고르게 흩어 놓는다
    cloudSpeed[i] = lerp(0.06, 0.015, depth);
    int n = int(random(6, 11));
    puffDX[i] = new float[n];
    puffDY[i] = new float[n];
    puffR[i] = new float[n];
    for (int k = 0; k < n; k++) {
      float u = (k + 0.5) / n;                        // 구름 가로 위치 0~1
      puffDX[i][k] = (u - 0.5) * 120 + random(-8, 8);
      puffR[i][k] = (22 + 26 * sin(u * PI)) * random(0.8, 1.15);   // 가운데가 크고 높다
      puffDY[i][k] = -puffR[i][k] * 0.35 + random(-4, 4);
    }
  }
}

void drawClouds(float shift) {
  if (cloudX == null) initClouds();
  float day = constrain(light * 2.2, 0, 1);           // 밤에는 어두운 회색 구름
  color body = lerpColor(color(55, 60, 85), color(255), day);
  color under = lerpColor(color(40, 44, 66), color(222, 230, 240), day);
  body = overcast(body, color(92, 98, 110));     // 비: 먹구름
  under = overcast(under, color(64, 70, 82));
  body = wintry(body, color(206, 210, 218));     // 눈: 희뿌연 구름
  under = wintry(under, color(172, 177, 186));
  noStroke();
  for (int i = 0; i < CLOUD_COUNT; i++) {
    cloudX[i] += cloudSpeed[i] + windX() * 0.05;
    if (cloudX[i] > W + 120) cloudX[i] = -120;        // 오른쪽으로 나가면 왼쪽에서 다시
    if (cloudX[i] < -120) cloudX[i] = W + 120;
    float cx = cloudX[i] + shift * 0.02;
    float s = cloudS[i];
    float sy = cloudY[i];
    // 밑면 그늘 (납작한 타원)
    fill(under);
    ellipse(cx, sy + 4 * s, 130 * s, 22 * s);
    // 몽글몽글한 윗부분
    fill(body);
    for (int k = 0; k < puffDX[i].length; k++) {
      float r = puffR[i][k] * s;
      ellipse(cx + puffDX[i][k] * s, sy + puffDY[i][k] * s, r * 2, r * 1.7);
    }
  }
}

void drawGarden() {
  for (Seed s : seeds) s.display();
  for (Vine v : vines) v.display();
  for (Flower f : flowers) f.display();
  for (Petal p : petals) p.display();
  for (Butterfly b : butterflies) b.display();
}

// ---------- 안내 문구 (B4-4): 사람이 있는데 고요함이 10초 넘게 0이면 "잠시 멈춰 보세요" ----------
void updateHint() {
  boolean zero = personCount >= 500 && calm < 0.05;
  if (zero && stillZeroSinceMs < 0) stillZeroSinceMs = millis();
  if (!zero) stillZeroSinceMs = -1;
  boolean show = stillZeroSinceMs >= 0 && millis() - stillZeroSinceMs > 10000;
  hintAlpha = ease(hintAlpha, show ? 255 : 0, 0.05);
}

void drawStillHint() {
  if (hintAlpha < 2) return;
  String msg = "잠시 멈춰 보세요";
  textFont(bannerFont, 28);
  textAlign(CENTER, CENTER);
  float pulse = 0.75 + 0.25 * sin(millis() * 0.003);   // 천천히 숨 쉬듯
  fill(0, hintAlpha * 0.35);
  text(msg, W / 2 + 2, 402);              // 아래 가운데 — 점검 정보·조절판과 겹치지 않게
  fill(255, 250, 235, hintAlpha * pulse);
  text(msg, W / 2, 400);
  textFont(font, 13);
  textAlign(LEFT, BASELINE);
}

// 밤: 화면 전체에 어두운 막을 덮는다 (햇빛 0.5 이상이면 없음)
void drawNightShade() {
  float dark = constrain(1 - light * 2, 0, 1);
  if (dark <= 0) return;
  hint(DISABLE_DEPTH_TEST);
  noStroke();
  fill(8, 12, 35, dark * 150);
  rect(0, 0, W, H);
  hint(ENABLE_DEPTH_TEST);
}

void drawCalmGauge() {
  noStroke();
  fill(0, 90);
  rect(60, 466, 520, 8, 4);
  fill(170, 240, 190);
  rect(60, 466, 520 * calm, 8, 4);
  fill(255);
  textAlign(RIGHT, CENTER);
  text("고요함", 54, 469);
  textAlign(LEFT, BASELINE);
}

// 지금 정원이 얼마나 빨리 자라는지, 왜 그런지 — 환경 값으로만 판단한다 (자세 이름을 보지 않는다)
void drawGrowthStatus() {
  float rel = growthRelative();
  pushStyle(); textFont(font, 11); textAlign(CENTER, CENTER);
  String status = interactionStatus();
  noStroke(); fill(0, 170); rect(W/2-textWidth(status)/2-10, 411, textWidth(status)+20, 21, 8);
  fill(255); text(status, W/2, 421); popStyle();
  String why;
  color col;
  if (!inputReady()) {
    why = "입력 대기";
    col = color(200, 200, 200);
  } else if (light < 0.15) {
    why = "밤 — 성장이 멈췄다";
    col = color(150, 160, 220);
  } else if (calm < 0.3) {
    why = "움직임 — 성장 느려짐";
    col = color(230, 150, 130);
  } else if (snow > 0.4) {
    why = "눈 — 추위에 꽃이 시든다";
    col = color(220, 232, 250);
  } else if (rain > 0.5) {
    why = "폭풍 — 꽃이 모두 흩날린다 · 젖은 땅에서 씨앗이 싹튼다";
    col = color(170, 200, 235);
  } else if (rippleGlow > 0.3) {
    why = "멈춘 자리 — 꽃 물결이 퍼진다";
    col = color(255, 235, 170);
  } else if (pose.equals("왼손들기") && leftWiltTriggered) {
    why = "왼손 — 꽃 시들기";
    col = color(150, 255, 170);
  } else if (light > 0.75) {
    why = "햇빛 + 고요함 — 빠르게";
    col = color(255, 220, 110);
  } else {
    why = "고요함 — 자라는 중";
    col = color(170, 240, 190);
  }
  String label = (demoMode ? "[시연 속도] " : "") + "성장 ×" + nf(rel, 1, 1) + "   " + why;
  textAlign(RIGHT, CENTER);
  float tw = textWidth(label);
  noStroke();
  fill(0, 170);
  rect(W - tw - 20, 438, tw + 14, 22, 11);
  fill(col);
  text(label, W - 13, 448);
  textAlign(LEFT, BASELINE);
}

void drawDebug() {
  float heldSec = (millis() - poseStartMs) / 1000.0;
  String[] lines = {
    "인식 " + pose + " / 적용 " + appliedPose + " (" + nf(heldSec, 1, 1) + "초)",
    "정지 비율 " + nf(stillRatio*100, 1, 0) + "% (기준 " + nf(stillRatioMin*100, 1, 0) + "%)   totalMotion  " + nf(totalMotion, 1, 1) + "   personCount  " + personCount,
    "calm  " + nf(calm, 1, 2) + "   light  " + nf(light, 1, 2) + " → " + nf(lightTarget, 1, 2) + "   wind  " + nf(wind, 1, 2),
    "꽃 " + flowers.size() + "  씨앗 " + seeds.size() + "  꽃잎 " + petals.size() + "  반딧불이 " + fireflies.size()
      + "  나비 " + butterflies.size() + "  덩굴 " + vines.size(),
    "lean " + nf(lean, 1, 2) + "   산들바람 " + nf(breeze, 1, 2) + "   거름 합 " + nf(totalSoil(), 1, 1)
      + (waving ? "   손 흔드는 중" : ""),
    (useCamera ? "웹캠 (얼굴 " + (faceNow ? "보임" : faceHeld ? "유지 — 멈춰 있음" : "안 보임") + ", 폭 " + nf(faceW, 1, 0) + ")" : "웹캠 없음")
      + "   threshold " + nf(threshold, 1, 0) + "   고요함 기준 " + nf(calmSensitivity, 1, 0),
    useCamera
      ? (hasBase
          ? "판정  위 " + nf(upL, 1, 2) + "/" + nf(upR, 1, 2) + "  옆 " + nf(sideL, 1, 2) + "/" + nf(sideR, 1, 2)
            + "  내려감 " + nf(dropRatio, 1, 2) + "  움직인 칸 " + movingCells
          : "기준 잡는 중 " + round(calibrationProgress()*100) + "% — 손을 내리고 1초 가만히   손 자리 움직인 칸 " + handZoneMovingCells() + "/" + HAND_ZONE_ALLOWANCE)
      : "",
    "fps  " + nf(frameRate, 1, 0) + "   " + walkInputLabel()
      + "   위치 x " + nf(playerX, 1, 0) + " z " + nf(playerZ, 1, 0)
  };
  noStroke();
  fill(0, 120);
  rect(6, 6, 520, lines.length * 17 + 8, 4);
  fill(255);
  for (int k = 0; k < lines.length; k++) {
    text(lines[k], 12, 22 + k * 17);
  }
}

// ---------- 반짝이: 빠르게 자라는 꽃에서 빛 알갱이가 올라온다 (성장 계수가 클수록 많이) ----------
void updateSparkles() {
  float rel = growthRelative();
  if (rel > 0.5 && flowers.size() > 0) {
    int tries = int(rel * 2);              // ×1 → 2개, ×2 → 4개쯤 시도
    for (int k = 0; k < tries; k++) {
      Flower f = flowers.get(int(random(flowers.size())));
      if (f.growing() && sparkles.size() < 300) {
        sparkles.add(new Sparkle(f.headX(), f.headY(), f.z));
      }
    }
  }
  for (int i = sparkles.size() - 1; i >= 0; i--) {
    Sparkle s = sparkles.get(i);
    s.update();
    if (s.life <= 0) sparkles.remove(i);
  }
}

void drawSparkles() {
  hint(DISABLE_DEPTH_MASK);   // 반투명한 빛이 뒤의 물체를 가리지 않게
  for (Sparkle s : sparkles) s.display();
  hint(ENABLE_DEPTH_MASK);
}

class Sparkle {
  float x, y, z, life = 1;
  Sparkle(float x, float y, float z) {
    this.x = x + random(-6, 6);
    this.y = y + random(-4, 4);
    this.z = z;
  }
  void update() {
    y -= 0.7;                              // 위로 떠오른다
    x += (noise(x * 0.05, frameCount * 0.05) - 0.5);
    life -= 0.02;
  }
  void display() {
    noStroke();
    pushMatrix();
    translate(x, y, z);
    fill(255, 245, 170, life * 90);
    ellipse(0, 0, 7, 7);
    fill(255, 255, 230, life * 255);
    ellipse(0, 0, 2.5, 2.5);
    popMatrix();
  }
}

// ---------- 반딧불이 ----------
void updateFireflies() {
  // 목표 수: 06-1은 (1 - light) × 최대 수. ※ 어두워질 때만 보이도록 2.2배로 당겼다 (light 0.45 이상이면 0마리)
  int want = round(constrain(1 - light * 2.2, 0, 1) * 50);
  int alive = 0;
  for (Firefly ff : fireflies) if (!ff.leaving) alive++;

  if (frameCount % 8 == 0) {
    if (alive < want) {
      fireflies.add(new Firefly());
    } else if (alive > want) {
      for (Firefly ff : fireflies) {
        if (!ff.leaving) { ff.leaving = true; break; }
      }
    }
  }
  for (int i = fireflies.size() - 1; i >= 0; i--) {
    Firefly ff = fireflies.get(i);
    ff.update();
    if (ff.leaving && ff.alpha < 3) fireflies.remove(i);
  }
}

void drawFireflies() {
  hint(DISABLE_DEPTH_MASK);
  for (Firefly ff : fireflies) ff.display();
  hint(ENABLE_DEPTH_MASK);
}

class Firefly {
  float x, y, z, t;
  float alpha = 0;
  boolean leaving = false;

  Firefly() {
    PVector p = randomMeadowPoint(40, -1000);   // 평원 위 아무 깊이
    x = p.x;
    z = p.z;
    y = GROUND_Y - random(10, 160);
    t = random(1000);
  }

  void update() {
    x += (noise(t, frameCount * 0.01) - 0.5) * 2.5;
    y += (noise(t + 500, frameCount * 0.01) - 0.5) * 2.0;
    z += (noise(t + 900, frameCount * 0.01) - 0.5) * 2.5;
    y = constrain(y, GROUND_Y - 220, GROUND_Y - 4);
    float target = leaving ? 0 : 255;
    alpha += (target - alpha) * 0.05;
  }

  void display() {
    float blink = 0.5 + 0.5 * sin(frameCount * 0.08 + t);
    noStroke();
    pushMatrix();
    translate(x, y, z);
    fill(220, 255, 120, alpha * 0.25 * blink);
    ellipse(0, 0, 14, 14);
    fill(245, 255, 170, alpha * blink);
    ellipse(0, 0, 4, 4);
    popMatrix();
  }
}
