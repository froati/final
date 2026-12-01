// =====================================================
// Character.pde — 1인칭 시점 (2026-11-25)
// 화면에는 정원만 보인다. 관객이 정원 안에 서서 자기 눈으로 보는 시점이고,
// 사람 모습(웹캠 영상)도, 내 몸(팔·손·무릎)도 그리지 않는다.
// 웹캠은 "동작"만 알아내고(Vision · Pose), 정원이 그 동작에 반응한다.
//
// 여기서 하는 일은 두 가지다.
//   ① 덩굴의 목표점: 팔을 벌리면 (보이지 않는) 양손이 화면 양 끝에 있다고 보고 그 위치를 handL·handR에 둔다
//   ② 웹캠 좌표 ↔ 화면 좌표: 흩날림·나비가 "화면의 어디"인지 맞춘다 (아래 camToScreen·screenToCam)
// 시점(카메라)은 그대로다: 기본 카메라의 눈높이(땅에서 200)가 사람 눈높이와 같다.
// =====================================================

final float FP_CX = 320;                // 화면 가운데

// ---- 덩굴의 목표점 (보이지 않는 양손, 화면 좌표) ----
// 팔 각도 a: 0 = 내림 · PI/2 = 옆으로 벌림 · 2.75 = 위로 듦. 목표로 이징해서 부드럽게 옮긴다
final float FP_SHOULDER_HALF = 150;     // 어깨 너비의 절반
final float FP_REACH_X = 130;           // 팔을 옆으로 뻗었을 때 가로로 더 나가는 길이
// 손 높이 = FP_ARM_Y0 + cos(a)·FP_DOWN − sin(a)·FP_UP → 내림 y≈940 · 옆 y≈260 · 위 y≈130
final float FP_ARM_Y0 = 583;
final float FP_DOWN = 357;
final float FP_UP = 323;

float armL = 0.15, armR = 0.15;
PVector handL = new PVector(), handR = new PVector();   // 덩굴이 쓴다

void updateCharacter() {
  float tArm = 0.15;
  if (pose.equals("두손들기")) tArm = 2.75;
  else if (pose.equals("팔벌리기")) tArm = HALF_PI;
  armL += (tArm - armL) * 0.15;
  armR += (tArm - armR) * 0.15;
  handL = handPos(-1, armL);
  handR = handPos(1, armR);
}

// 손 위치: side -1 왼쪽 · 1 오른쪽. 화면 안으로 맞춘다
PVector handPos(float side, float a) {
  float x = FP_CX + side * (FP_SHOULDER_HALF + sin(a) * FP_REACH_X);
  float y = FP_ARM_Y0 + cos(a) * FP_DOWN - sin(a) * FP_UP - 40;
  return new PVector(constrain(x, 10, W - 10), constrain(y, 20, GROUND_Y - 10));
}

// ================= 웹캠 좌표 ↔ 화면 좌표 =================
// 1인칭: 웹캠 속 얼굴 = 내 눈. 얼굴 가운데를 화면의 "몸 기준점"(FP_CX, FP_HEAD_Y)에 겹치고,
// 얼굴 폭을 FP_FACE_PX로 키운다 → 팔을 벌리면 화면 양 끝, 손을 들면 화면 위쪽에 닿는다.
// 그래서 "오른손을 휘두르면 화면 오른쪽 꽃이 흩날리고", 손 흔드는 자리 근처로 나비가 온다.
final float FP_HEAD_Y = 330;     // 얼굴 가운데가 겹칠 화면 높이
final float FP_FACE_PX = 95;     // 얼굴 폭이 화면에서 차지하는 크기
boolean mapIdentity() { return personCount < 500; }
float camScale() { return FP_FACE_PX / max(20, faceW); }

float camToScreenX(float x) {
  if (mapIdentity()) return x;
  return FP_CX + (x - faceX) * camScale();
}
float camToScreenY(float y) {
  if (mapIdentity()) return y;
  return FP_HEAD_Y + (y - faceY) * camScale();
}
float screenToCamX(float x) {
  if (mapIdentity()) return x;
  return faceX + (x - FP_CX) / camScale();
}
float screenToCamY(float y) {
  if (mapIdentity()) return y;
  return faceY + (y - FP_HEAD_Y) / camScale();
}

// ================= 웹캠 미리보기 (조절판 showCamera) =================
// 점검 패널에서만 실제 거울 영상과 판정 영역을 표시한다. 정원 속 인물은 그리지 않는다.
// 영역은 "기준과 달라진 비율"만큼 진하게 칠해진다 (넘으면 노랑)
// Swing 점검 창: 정원 렌더링과 분리. UI 갱신은 EDT에서만 실행한다.
volatile boolean previewClosing = false;
javax.swing.JFrame cameraWindow;
javax.swing.JLabel cameraLabel;
PGraphics cameraPanel;
int previewDrawMs = -1000;
boolean cameraVisibility = false;
java.util.concurrent.atomic.AtomicBoolean cameraUiPending = new java.util.concurrent.atomic.AtomicBoolean(false);

void drawCameraPreview() {
  if (previewClosing || (!showCamera && !cameraVisibility)) return;
  if (millis() - previewDrawMs < 100 || !cameraUiPending.compareAndSet(false, true)) return;
  previewDrawMs = millis();
  final boolean visible = showCamera;
  final java.awt.image.BufferedImage snapshot;
  if (visible) {
    if (cameraPanel == null) cameraPanel = createGraphics(496, 510, JAVA2D);
    cameraPanel.beginDraw();
    cameraPanel.background(20, 25, 30);
    renderCameraPanel(cameraPanel);
    cameraPanel.endDraw();
    // 다음 프레임이 덮어쓰기 전에 독립된 이미지로 복사한다.
    cameraPanel.loadPixels();
    snapshot = new java.awt.image.BufferedImage(496, 510, java.awt.image.BufferedImage.TYPE_INT_ARGB);
    snapshot.setRGB(0, 0, 496, 510, cameraPanel.pixels, 0, 496);
  } else snapshot = null;
  final boolean opening = visible && !cameraVisibility;
  cameraVisibility = visible;
  if (opening && cameraWindow == null && displayWidth >= width + 540) surface.setLocation(10, 30);
  javax.swing.SwingUtilities.invokeLater(new Runnable() {
    public void run() {
      try {
        if (previewClosing) return;
        if (cameraWindow == null && visible) {
          cameraWindow = new javax.swing.JFrame("웹캠 인식 점검 — 정원과 별도 창");
          cameraLabel = new javax.swing.JLabel();
          cameraWindow.setContentPane(cameraLabel);
          cameraWindow.setDefaultCloseOperation(javax.swing.WindowConstants.HIDE_ON_CLOSE);
          cameraWindow.addWindowListener(new java.awt.event.WindowAdapter() {
            public void windowClosing(java.awt.event.WindowEvent e) { showCamera = false; }
          });
          cameraWindow.setLocation(min(displayWidth - 510, width + 30), 30);
        }
        if (cameraWindow != null) {
          if (snapshot != null) cameraLabel.setIcon(new javax.swing.ImageIcon(snapshot));
          if (opening) cameraWindow.pack();
          if (cameraWindow.isVisible() != visible) cameraWindow.setVisible(visible);
        }
      } finally { cameraUiPending.set(false); }
    }
  });
}

void closeCameraPreview() {
  previewClosing = true;
  showCamera = false;
  javax.swing.SwingUtilities.invokeLater(new Runnable() {
    public void run() { if (cameraWindow != null) cameraWindow.dispose(); }
  });
}

void renderCameraPanel(PGraphics pg) {
  pg.pushStyle();
  float pw = 480, ph = 360, px = 8, py = 28;
  float sx = pw / 640.0, sy = ph / 480.0;
  pg.noStroke();
  pg.fill(0, 200);
  pg.rect(px - 4, py - 20, pw + 8, ph + 132, 4);
  pg.textFont(font, 11);
  pg.textAlign(LEFT, BASELINE);
  pg.fill(255);
  boolean fresh = cameraFresh();
  String status = !useCamera ? "카메라 연결 안 됨" : !fresh ? "영상 수신 대기 / 중단" : faceNow ? "얼굴 검출됨" : "얼굴 검출 안 됨";
  pg.text("웹캠 점검 · " + status, px, py - 6);
  pg.fill(20, 30, 40);
  pg.rect(px, py, pw, ph);
  if (useCamera && cameraLastFrameMs >= 0) pg.image(frame, px, py, pw, ph);
  if (fresh) {
    pg.noStroke();
    pg.fill(255, 60, 60, 80);
    for (int cx = 0; cx < COLS; cx++) {
      for (int cy = 0; cy < ROWS; cy++) {
        if (motion[cx][cy] > sensitivity) pg.rect(px + cx * CELL * sx, py + cy * CELL * sy, CELL * sx, CELL * sy);
      }
    }
  }
  pg.fill(255);
  pg.textFont(font, 13);
  pg.text("인식: " + pose + " / 적용: " + appliedPose, px, py + ph + 18);
  pg.textFont(font, 12);
  pg.text(interactionStatus(), px, py + ph + 38);
  pg.text(regionWarning(), px, py + ph + 58);
  pg.text("위 " + nf(upL,1,2) + "/" + nf(upR,1,2) + " · 옆 " + nf(sideL,1,2) + "/" + nf(sideR,1,2) + " · 왕복 " + waveTracker.reversals, px, py + ph + 78);
  pg.text("손 칸 " + handCellsL + "/" + handCellsR + " · 아래 칸 " + lowerStrongCells + " · 흩날린 꽃 " + scatteredFlowers, px, py + ph + 98);
  if (personCount < 500 || !fresh) { pg.popStyle(); return; }
  float fw = faceW;
  if (hasBase) {
    previewZone(pg, px, py, sx, sy, regionFX - 2.0 * regionFW, regionFY - 2.0 * regionFW, regionFX - 0.75 * regionFW, regionFY + 0.2 * regionFW, upL, POSE_UP);
    previewZone(pg, px, py, sx, sy, regionFX + 0.75 * regionFW, regionFY - 2.0 * regionFW, regionFX + 2.0 * regionFW, regionFY + 0.2 * regionFW, upR, POSE_UP);
    previewZone(pg, px, py, sx, sy, regionFX - 4.0 * regionFW, regionFY + 0.7 * regionFW, regionFX - 2.0 * regionFW, regionFY + 2.0 * regionFW, sideL, POSE_SIDE);
    previewZone(pg, px, py, sx, sy, regionFX + 2.0 * regionFW, regionFY + 0.7 * regionFW, regionFX + 4.0 * regionFW, regionFY + 2.0 * regionFW, sideR, POSE_SIDE);
  }
  pg.stroke(255, 160, 80, 150);
  float sweepY = py + constrain(faceY + faceW*0.7, 0, 480)*sy;
  pg.line(px, sweepY, px+pw, sweepY);
  // 주황선 위의 초록 구간 = 현재 꽃잎 효과가 적용될 가로 범위.
  if (sweepCandidate || scatterActive) {
    pg.stroke(80,255,120); pg.strokeWeight(4);
    for (int cx=0; cx<COLS; cx++) {
      if (sweepHitsScreenX(cx*CELL+CELL/2)) pg.line(px+cx*CELL*sx,sweepY,px+(cx+1)*CELL*sx,sweepY);
    }
    pg.strokeWeight(1);
  }
  pg.noFill();
  pg.stroke(faceNow ? color(80, 255, 120) : color(180));
  pg.strokeWeight(1);
  pg.rect(px + (faceX - fw / 2) * sx, py + (faceY - fw / 2) * sy, fw * sx, fw * sy);   // 얼굴
  if (hasBase) {
    pg.stroke(120, 220, 255);
    pg.ellipse(px + baseFX * sx, py + baseFY * sy, 5, 5);                           // 기준 얼굴 자리
  }
  pg.noStroke();
  pg.popStyle();
}

void previewZone(PGraphics pg, float px, float py, float sx, float sy, float x0, float y0, float x1, float y1, float v, float limit) {
  x0 = constrain(x0, 0, 640); x1 = constrain(x1, 0, 640);
  y0 = constrain(y0, 0, 480); y1 = constrain(y1, 0, 480);
  if (x1 <= x0 || y1 <= y0) return;
  if (v > limit) pg.fill(255, 220, 60, 80);
  else pg.fill(120, 220, 255, 15 + 45 * v / limit);
  pg.stroke(255, 120);
  pg.strokeWeight(0.5);
  pg.rect(px + x0 * sx, py + y0 * sy, (x1 - x0) * sx, (y1 - y0) * sy);
  pg.noStroke();
}
