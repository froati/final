// =====================================================
// Spot.pde — 멈추면 발밑에서 꽃 물결이 퍼진다 (WASD·조이스틱 걷기와 연결, 2026-12-11)
//
// 걷다가 멈추고 RIPPLE_DELAY_MS 동안 가만히 있으면, 걸어온 방향 쪽 땅(발밑에서 RIPPLE_LEAD만큼)을 가운데로
// 물에 돌을 던진 듯 꽃이 안쪽에서 바깥쪽으로 원을 그리며 차례로 피어난다 (약 1.5초).
//   - 꽃이 하나 필 때마다 "똑"(addFlower), 물결이 끝나면 종소리 한 번
//   - 퍼지는 물결의 앞머리를 땅 위 빛 고리로 보여 준다
//   - 한 물결의 꽃은 비슷한 색 (근처 핀 꽃을 닮거나 기본 색 하나) → 멈춘 자리마다 다른 색의 꽃밭 섬
//   - 다시 걸으면 물결이 멈추고, 이미 핀 꽃은 남는다 → 걸어온 길에 "멈췄던 자리들"이 남는다
//   - 같은 자리에서는 다시 퍼지지 않는다 (RIPPLE_MIN_MOVE 이상 옮겨 가야 한다)
// 몸도 멈춰 있어야(고요함 > 0.6) 한다 — 다른 규칙과 같다.
//
// 쓰는 기능: cos/sin 원형 배치 (CH7) · 중첩 반복문 (CH4) · 시간차 등장 (millis) · rotateX 땅에 눕힌 원 (CH8)
// =====================================================

final float SPOT_AHEAD = 60;           // 발밑 기준점: 화면 바로 앞 땅 (z 방향)
final float RIPPLE_LEAD = 150;         // 기준점에서 걸어온 방향으로 이만큼 나간 곳이 물결 가운데 (2026-12-11: 천장 뷰에서 방향이 보이게)
final int RIPPLE_DELAY_MS = 800;       // 멈추고 이만큼 지나면 물결 시작
final int RIPPLE_RINGS = 4;            // 고리 수 (안쪽부터)
final float RIPPLE_GAP = 38;           // 고리 사이 간격 (세계 좌표)
final float RIPPLE_SPEED = 120;        // 물결이 퍼지는 빠르기 (초당 세계 좌표)
final float RIPPLE_MIN_MOVE = 110;     // 지난 물결 자리에서 이만큼 옮겨 가야 다시 퍼진다

float spotX = 320, spotZ = -SPOT_AHEAD;   // 지금 물결이 퍼질 땅 가운데
float walkDirX = 0, walkDirZ = -1;        // 마지막으로 걸은 방향 (단위 벡터, 처음은 앞쪽)
int stopSinceMs = -1;                     // 걷기를 멈춘 시각 (-1이면 걷는 중)
float lastRippleX = 320, lastRippleZ = -SPOT_AHEAD - RIPPLE_LEAD;   // 처음 자리(앞쪽)에서는 퍼지지 않는다 (걸어야 시작)

// 지금 퍼지는 물결
boolean rippleOn = false;
int rippleStartMs;
float rippleX, rippleZ;
color rippleColor;
ArrayList<PVector> ripplePlan = new ArrayList<PVector>();   // 피울 자리: (땅 x, 땅 z, 피는 시각 ms — 물결 시작 기준)
float rippleFront = 0;                                       // 물결 앞머리 반지름 (빛 고리)
float rippleGlow = 0;                                        // 빛 고리 밝기 0~1

boolean walkingNow() { return abs(walkVX) + abs(walkVZ) > 0.25; }

// 매 프레임 (Scene.updateGarden 처음에 부른다)
void updateSpot() {
  // 걷는 동안 방향을 기억한다 → 멈춘 뒤 그 방향 쪽 땅에 물결 (앞 · 옆 · 뒤 · 대각선)
  float sp = sqrt(walkVX * walkVX + walkVZ * walkVZ);
  if (sp > 0.25) { walkDirX = walkVX / sp; walkDirZ = walkVZ / sp; }
  spotX = W / 2.0 + playerX + walkDirX * RIPPLE_LEAD;
  spotZ = playerZ - SPOT_AHEAD + walkDirZ * RIPPLE_LEAD;

  if (walkingNow()) {
    stopSinceMs = -1;
    if (rippleOn) endRipple(false);   // 다시 걸으면 물결이 멈춘다 (핀 꽃은 남는다)
  } else if (stopSinceMs < 0) {
    stopSinceMs = millis();
  }

  boolean farEnough = dist(spotX, spotZ, lastRippleX, lastRippleZ) >= RIPPLE_MIN_MOVE;
  if (!rippleOn && stopSinceMs >= 0 && millis() - stopSinceMs >= RIPPLE_DELAY_MS
      && farEnough && inputReady() && calm > 0.6) startRipple();

  if (rippleOn) {
    float t = millis() - rippleStartMs;
    rippleFront = t / 1000.0 * RIPPLE_SPEED;
    // 시각이 된 자리부터 꽃을 피운다
    for (int i = ripplePlan.size() - 1; i >= 0; i--) {
      PVector p = ripplePlan.get(i);
      if (t >= p.z) {                   // p = (땅 x, 땅 z, 피는 시각)
        bloomAt(p.x, p.y);
        ripplePlan.remove(i);
      }
    }
    if (ripplePlan.isEmpty()) endRipple(true);
  }
  rippleGlow += ((rippleOn ? 1 : 0) - rippleGlow) * smoothRate(rippleOn ? 0.2 : 0.05);
}

// 피울 자리 계획: 고리 k에 5 + 5k송이, 고리 반지름은 안쪽부터. 피는 시각 = 반지름 / 빠르기
void startRipple() {
  rippleOn = true;
  rippleStartMs = millis();
  rippleX = spotX; rippleZ = spotZ;
  lastRippleX = spotX; lastRippleZ = spotZ;
  rippleColor = nearbyColor();
  makeRoomForRipple();
  ripplePlan.clear();
  for (int k = 0; k < RIPPLE_RINGS; k++) {           // 바깥 반복: 고리
    float r = 18 + k * RIPPLE_GAP;
    int n = 5 + 5 * k;
    float turn = random(TWO_PI);
    for (int j = 0; j < n; j++) {                     // 안쪽 반복: 고리 위 꽃 (원형 배치)
      float a = turn + TWO_PI * j / n + random(-0.15, 0.15);
      float rr = r + random(-8, 8);
      // PVector 하나에 (땅 x, 땅 z, 피는 시각 ms)를 담는다
      ripplePlan.add(new PVector(rippleX + cos(a) * rr, rippleZ + sin(a) * rr * 0.8, rr / RIPPLE_SPEED * 1000));
    }
  }
}

void bloomAt(float x, float z) {
  // 물결 꽃은 이미 봉오리가 터지는 단계로 나온다: 크기 70% · 꽃 단계 · 열림 0에서 시작해 1초쯤 걸려 벌어진다
  Flower f = new Flower(x, GROUND_Y, z, mutate(rippleColor));
  f.size = MAX_SIZE * random(0.66, 0.8);
  f.stage = 2;
  f.bloomed = true;
  if (addFlower(f)) {
    for (int k = 0; k < 3 && sparkles.size() < 300; k++) sparkles.add(new Sparkle(x, GROUND_Y - f.stemLength(), z));
  }
}

void endRipple(boolean finished) {
  rippleOn = false;
  ripplePlan.clear();
  if (finished && bellSnd != null) bellSnd.trigger();   // 물결이 다 퍼지면 종소리 한 번
}

// 꽃이 상한(MAX_FLOWERS)에 가까우면 물결이 안 보인다 → 이 자리에서 가장 먼 꽃부터 꽃잎으로 흩날려 자리를 만든다
void makeRoomForRipple() {
  int total = 0;
  for (int k = 0; k < RIPPLE_RINGS; k++) total += 5 + 5 * k;
  int need = flowers.size() + total - MAX_FLOWERS;
  for (int n = 0; n < need && !flowers.isEmpty(); n++) {
    Flower far = null;
    float farD = -1;
    for (Flower f : flowers) {
      float d = dist(f.x, f.z, spotX, spotZ);
      if (d > farD) { farD = d; far = f; }
    }
    scatter(far);
    flowers.remove(far);
  }
}

// 새 물결 색: 근처에 핀 꽃이 있으면 그 색을 닮고, 없으면 기본 색 중 하나
color nearbyColor() {
  Flower best = null;
  float bestD = 260;
  for (Flower f : flowers) {
    float d = dist(f.x, f.z, spotX, spotZ);
    if (f.bloomed && d < bestD) { bestD = d; best = f; }
  }
  return best != null ? mutate(best.petalColor) : palette[int(random(palette.length))];
}

// 물결 앞머리의 빛 고리 (3D — drawGarden 다음, 세계 카메라에서)
void drawSpot() {
  if (rippleGlow < 0.02) return;
  float maxR = 18 + (RIPPLE_RINGS - 1) * RIPPLE_GAP + 10;
  float r = min(rippleFront, maxR);
  pushMatrix();
  translate(rippleX, GROUND_Y - 2, rippleZ);
  rotateX(HALF_PI);                     // 땅에 눕힌다 (CH8)
  noFill();
  for (int k = 0; k < 3; k++) {         // 겹 고리로 번지는 빛
    stroke(255, 240, 180, rippleGlow * (110 - k * 35));
    strokeWeight(6 - k * 2);
    ellipse(0, 0, (r + k * 6) * 2, (r + k * 6) * 2);
  }
  noStroke();
  fill(255, 245, 200, rippleGlow * 35);  // 가운데는 은은하게 밝다
  ellipse(0, 0, r * 2, r * 2);
  popMatrix();
  strokeWeight(1);
}
