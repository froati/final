// 앉은 상반신 입력: 자세, 작은 손목 왕복, 큰 아래쪽 쓸기 동작을 분리한다.
// 관절 추적이 아니라 영상 차이 기반이므로 실제 시연 자리에서 보정이 필요하다.
final float POSE_UP = 0.18, POSE_SIDE = 0.18;
// 오른손을 머리 위가 아니라 어깨·얼굴 옆 높이로 드는 사람: 손이 옆 칸(sideR)에 크게 걸리고 위 칸(upR)은 조금만 걸린다.
// 실제 시연 기록(2026-12-11): 손을 든 동안 sideR 0.9~1.0 · upR 0.10~0.17 → upR만으로는 기준 0.18에 못 미쳐 놓쳤다.
// 손을 내리고 쉬는 자세는 sideR 0.57~0.79였으므로 0.85를 넘을 때만 들기로 본다 (해제 기준을 낮추지 않는다).
final float POSE_SIDE_RAISE = 0.85, POSE_SIDE_RAISE_UP = 0.08;
final float POSE_DROP = 0.35;  // 고개를 숙이기보다 정면을 보면서 상체를 조금 낮추기
final float LEAN_RANGE = 0.8, LEAN_DEAD = 0.15;
boolean hasBase = false;
final int BASE_KEEP_MS = 8000;   // 사람이 안 보여도 기준을 이만큼 지킨다 (2026-12-11 둔감하게: 3초 → 8초 — 잠깐 놓쳤다 돌아오면 그대로 이어서)
int[] refPixels;
float baseFX, baseFY, baseFW, referenceMean;
int stillSinceMs = -1, goneSinceMs = -1, baseSavedMs = -100000;
float upL, upR, sideL, sideR, dropRatio;
float regionFX = 320, regionFY = 200, regionFW = 100;
float poseNoiseFloor = 25;
float calibrationMotionSum = 0;
int calibrationSamples = 0;
int movingCells = 0, lowerStrongCells = 0;
float bodyMotion = 0;
float upperHandMotion = 0, lowerMotion = 0, scatterX = 320, scatterY = 360;
int handCellsL = 0, handCellsR = 0;
boolean sweepCandidate = false;
String waveBlockReason = "";
String candPose = "없음", rawPose = "없음";
boolean waveCandidate = false, scatterActive = false, scatterPulse = false;
int lastScatterMs = -10000;
PoseLatch poseLatch = new PoseLatch();
WaveTracker waveTracker = new WaveTracker();
ScatterGate scatterGate = new ScatterGate();

// 기준 저장 (2026-12-11 수정): 움직임 합 대신 "멈춘 칸 비율"로 판단하고, 짧은 끊김은 허용한다.
final int CALIBRATE_MS = 1000;   // 이만큼 멈춰 있으면 기준 저장
final int STILL_GRACE_MS = 400;  // 이보다 짧은 흔들림·얼굴 검출 끊김은 멈춤이 끊긴 것으로 보지 않는다
int lastStillOkMs = -100000;

// 오른손을 옆으로(어깨 높이) 든 경우: 오른쪽 옆 칸이 크게 바뀌고, 위 칸도 조금 바뀌고, 왼쪽 옆 칸은 그대로
boolean rightSideRaise() {
  return sideR > POSE_SIDE_RAISE && upR > POSE_SIDE_RAISE_UP && sideL < POSE_SIDE * 0.5;
}

boolean inputReady() { return hasBase && personCount >= 500 && faceReliable(); }
boolean bodyStill() { return stillRatio >= stillRatioMin; }
float calibrationProgress() { return hasBase || stillSinceMs < 0 ? 0 : constrain((millis()-stillSinceMs) / float(CALIBRATE_MS), 0, 1); }
void resetCalibration() { stillSinceMs = -1; calibrationMotionSum = 0; calibrationSamples = 0; }

// 자세 판정에 쓰는 얼굴 둘레(손이 올라가는 자리) 안에서 움직인 칸 수.
// 기준 사진은 이 영역을 그대로 비교하므로, 손이 움직이는 순간에 찍히면 안 된다.
int handZoneMovingCells() {
  float fw = max(20, faceW);
  int moving = 0;
  for (int cx = 0; cx < COLS; cx++) for (int cy = 0; cy < ROWS; cy++) {
    float px = cx*CELL + CELL/2, py = cy*CELL + CELL/2;
    float dx = abs(px - faceX);
    if (dx < fw*0.75 || dx > fw*4 || py < faceY - fw*2 || py > faceY + fw*2) continue;
    if (motion[cx][cy] >= stillCell) moving++;
  }
  return moving;
}
final int HAND_ZONE_ALLOWANCE = 3;  // 손 자리에서 이 칸 수까지는 잡음으로 보고 허용
float quietMotionLimit() { return max(poseNoiseFloor, calmSensitivity * 0.25); }
float scatterThreshold() { return max(12, sensitivity * 0.85); }
boolean raisedPose(String p) { return p.equals("두손들기") || p.equals("왼손들기") || p.equals("오른손들기") || p.equals("팔벌리기"); }

void resetGestures() {
  waving = waveCandidate = scatterActive = scatterPulse = false;
  movingCells = lowerStrongCells = 0;
  bodyMotion = upperHandMotion = lowerMotion = 0;
  handCellsL = handCellsR = 0; sweepCandidate = false; waveBlockReason = "";
  waveTracker.reset();
  scatterGate.reset();
  java.util.Arrays.fill(sweepColumnSeen, -10000);
}

void updatePose() {
  scatterPulse = false;
  if (personCount < 500) {
    pose = rawPose = candPose = "없음";
    poseLatch.reset();
    resetGestures();
    lean = 0;
    stillSinceMs = -1;
    calibrationMotionSum = 0; calibrationSamples = 0;
    if (goneSinceMs < 0) goneSinceMs = millis();
    if (hasBase && millis() - goneSinceMs > BASE_KEEP_MS) clearBase();
    return;
  }
  goneSinceMs = -1;
  // 같은 카메라 영상을 화면 FPS만큼 반복해서 판정하지 않는다.
  if (!faceReliable()) {
    // 기준을 잡는 중에 얼굴 검출이 잠깐(STILL_GRACE_MS 이내) 끊기는 것은 허용한다.
    if (hasBase || millis() - faceSeenMs > 450 + STILL_GRACE_MS) resetCalibration();
    poseLatch.pause(millis());
    resetGestures();
    lean *= 0.85;
    return;  // 잠깐 얼굴을 놓치면 기존 자세를 보류; 추측해서 밤으로 바꾸지 않는다.
  }
  if (!newCameraFrame) return;

  if (!hasBase) {
    // 전체 칸의 stillRatioMin(90%) 이상이 멈춰 있고, 손 자리도 거의 멈춰 있어야 한다.
    int now = millis();
    boolean still = bodyStill() && handZoneMovingCells() <= HAND_ZONE_ALLOWANCE;
    if (still) {
      if (stillSinceMs < 0) stillSinceMs = now;
      lastStillOkMs = now;
      calibrationMotionSum += totalMotion; calibrationSamples++;
      // 저장은 멈춘 것이 확인된 프레임에서만 한다 (움직이는 순간의 사진이 기준이 되지 않게).
      if (now - stillSinceMs >= CALIBRATE_MS) saveBase();
    } else if (now - lastStillOkMs > STILL_GRACE_MS) {
      resetCalibration();
    }
    pose = rawPose = candPose = "차렷";
    return;
  }

  // 몸을 낮추거나 기울인 자세를 자동으로 새 중립 자세로 덮어쓰지 않는다.
  regionFX = faceX; regionFY = faceY;
  regionFW = constrain(faceW, baseFW * 0.85, baseFW * 1.15);
  float fx = regionFX, fy = regionFY, fw = regionFW;
  upL = zoneChange(fx - 2*fw, fy - 2*fw, fx - 0.75*fw, fy + 0.2*fw);
  upR = zoneChange(fx + 0.75*fw, fy - 2*fw, fx + 2*fw, fy + 0.2*fw);
  sideL = zoneChange(fx - 4*fw, fy + 0.7*fw, fx - 2*fw, fy + 2*fw);
  sideR = zoneChange(fx + 2*fw, fy + 0.7*fw, fx + 4*fw, fy + 2*fw);
  dropRatio = (faceY - baseFY) / baseFW;
  // 진입/해제 기준을 다르게 하고 짧은 오판은 시간으로 걸러낸다.
  float upLimit = pose.equals("두손들기") ? 0.12 : POSE_UP;
  float leftLimit = pose.equals("왼손들기") ? 0.12 : POSE_UP;
  float rightLimit = pose.equals("오른손들기") ? 0.12 : POSE_UP;
  float sideLimit = pose.equals("팔벌리기") ? 0.12 : POSE_SIDE;
  // 앉은 시연에서는 상체를 낮춰도 웅크리기로 분류하지 않는다.
  if (min(upL, upR) > upLimit) rawPose = "두손들기";
  else if (upL > leftLimit) rawPose = "왼손들기";
  else if (upR > rightLimit || rightSideRaise()) rawPose = "오른손들기";   // 2026-12-11: 비 (Rain.pde)
  else if (min(sideL, sideR) > sideLimit) rawPose = "팔벌리기";
  else rawPose = "차렷";
  pose = poseLatch.update(millis(), rawPose);
  candPose = poseLatch.candidate;

  updateWaveAndScatter();
  float lt = (faceX - baseFX) / (baseFW * LEAN_RANGE);
  if (abs(lt) < LEAN_DEAD) lt = 0;
  lean = lerp(lean, constrain(lt, -1, 1), 0.2);
}

float zoneChange(float x0, float y0, float x1, float y1) {
  int ax = constrain(int(x0), 0, 639), bx = constrain(int(x1), 0, 639);
  int ay = constrain(int(y0), 0, 479), by = constrain(int(y1), 0, 479);
  float th2 = threshold * threshold;
  float exposure = constrain(currentMeanBright - referenceMean, -30, 30);
  int total = 0, changed = 0;
  for (int y = ay; y < by; y += 3) for (int x = ax; x < bx; x += 3) {
    int i = x + y * 640, c = frame.pixels[i], r = refPixels[i];
    float dr = ((c >> 16)&255) - ((r >> 16)&255) - exposure;
    float dg = ((c >> 8)&255) - ((r >> 8)&255) - exposure;
    float db = (c&255) - (r&255) - exposure;
    if (dr*dr + dg*dg + db*db > th2) changed++;
    total++;
  }
  return total < 30 ? 0 : changed / float(total);
}

void saveBase() {
  frame.loadPixels(); refPixels = frame.pixels.clone();
  baseFX = faceX; baseFY = faceY; baseFW = max(20, faceW);
  referenceMean = currentMeanBright;
  poseNoiseFloor = constrain(calibrationMotionSum / max(1, calibrationSamples) * 1.5 + 10, 15, calmSensitivity * 0.5);
  hasBase = true; baseSavedMs = millis();
  poseLatch.reset(); resetGestures(); lean = 0;
  pose = rawPose = candPose = "차렷";
  println("기준 자세 저장");
}

void clearBase() {
  hasBase = false; refPixels = null;
  goneSinceMs = -1; baseSavedMs = -100000; lastStillOkMs = -100000;
  resetCalibration();
  upL = upR = sideL = sideR = dropRatio = lean = 0;
  pose = rawPose = candPose = "없음";
  poseLatch.reset(); resetGestures();
  poseStartMs = millis(); appliedPose = "차렷";
  lightTarget = 0.5;
  leftWiltSince = -1; leftWiltTriggered = false;
}

void updateWaveAndScatter() {
  scatterPulse = false;
  int left = 0, right = 0;
  float lx = 0, ly = 0, rx = 0, ry = 0, le = 0, re = 0, lowX = 0, lowY = 0;
  bodyMotion = lowerMotion = 0; lowerStrongCells = 0;
  java.util.Arrays.fill(lowerColumnMotion, 0);
  float fw = max(20, faceW);
  for (int cx = 0; cx < COLS; cx++) for (int cy = 0; cy < ROWS; cy++) {
    float px = cx*CELL + CELL/2, py = cy*CELL + CELL/2;
    float dx = abs(px-faceX), energy = motion[cx][cy];
    boolean handZone = dx > fw*0.65 && dx < fw*4 && py < faceY + fw*0.7;
    if (handZone && energy > max(8, sensitivity*0.65)) {
      if (px < faceX) { left++; lx += px*energy; ly += py*energy; le += energy; }
      else { right++; rx += px*energy; ry += py*energy; re += energy; }
    }
    if (dx < fw*0.65 && py > faceY+fw*0.7) bodyMotion += max(0, energy-MOTION_NOISE);
    if (py > faceY+fw*0.7 && energy > scatterThreshold()) {
      lowerStrongCells++; lowerMotion += energy; lowX += px*energy; lowY += py*energy;
      lowerColumnMotion[cx] += energy;
    }
  }
  handCellsL = left; handCellsR = right;
  movingCells = left + right;
  upperHandMotion = le + re;
  int n = max(left, right), other = min(left, right);
  int handSide = le > re ? -1 : 1;
  // 손이 움직이면 전체 움직임도 커진다. 전체 합을 몸통 움직임 제한으로 사용하지 않는다.
  boolean bodyStable = bodyMotion < max(120, upperHandMotion*0.4);
  boolean small = n >= 2 && n <= 96 && other <= max(3, n/2) && upperHandMotion >= lowerMotion*0.7;
  boolean postureBlocked = rawPose.equals("두손들기") || rawPose.equals("팔벌리기") || rawPose.equals("웅크리기");
  boolean allowed = bodyStable && !postureBlocked;
  float energy = handSide < 0 ? le : re;
  float x = energy > 0 ? (handSide < 0 ? lx : rx)/energy : waveX;
  float y = energy > 0 ? (handSide < 0 ? ly : ry)/energy : waveY;
  waveCandidate = allowed && small;
  waving = waveTracker.update(millis(), allowed, small, handSide, x, max(12, fw*0.12));
  waveBlockReason = postureBlocked ? "나비: 양손을 내린 뒤 한 손만 흔들어 주세요" :
    !bodyStable ? "나비: 몸통은 멈추고 손만 좌우로 흔들어 주세요" :
    !small ? "나비: 주황선 위 얼굴 옆에서 한 손을 흔들어 주세요" : "";
  if (waveCandidate) {
    waveX = lerp(waveX, x, 0.5); waveY = lerp(waveY, y, 0.5);
  }
  boolean protectedGesture = raisedPose(rawPose) || raisedPose(pose) || rawPose.equals("웅크리기") || waving || waveCandidate;
  boolean strong = lowerStrongCells >= 3 && lowerMotion >= 60;
  sweepCandidate = strong && !protectedGesture;
  if (protectedGesture) java.util.Arrays.fill(sweepColumnSeen, -10000);
  else if (strong) {
    for (int cx=0; cx<COLS; cx++) {
      if (lowerColumnMotion[cx] >= scatterThreshold()*1.5) sweepColumnSeen[cx] = millis();
    }
  }
  if (strong) { scatterX = lowX/lowerMotion; scatterY = lowY/lowerMotion; }
  scatterActive = scatterGate.update(millis(), strong, protectedGesture, scatterX, scatterY, max(32,fw*0.35));
  if (scatterActive && millis()-lastScatterMs >= 220) { scatterPulse = true; lastScatterMs = millis(); }
}

void drawPoseNotice() {
  float t = (millis()-baseSavedMs)/2000.0;
  if (t < 0 || t > 1) return;
  pushStyle(); textAlign(CENTER,CENTER); noStroke();
  fill(0,150*(1-t)); rect(W/2-90,150,180,28,14);
  fill(255,255*(1-t)); text("기준 자세 저장",W/2,163); popStyle();
}
