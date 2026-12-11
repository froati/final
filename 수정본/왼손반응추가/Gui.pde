// =====================================================
// Gui.pde — 조절판 (담당 B, B2-1) — ControlP5 (CH16)
// 슬라이더 이름 = 변수 이름 (06-1 §4-8). ControlP5는 이름이 같은 변수에 값을 바로 넣어 준다.
// 버튼 이름 = 함수 이름: "resetGarden" 버튼을 누르면 resetGarden()이 불린다.
// =====================================================

import controlP5.*;

ControlP5 cp5;
boolean guiVisible = true;

float threshold = 50;      // 기준 화면과 색이 이만큼 달라야 "달라졌다"로 볼지 (A의 자세 판정이 읽는다)
float sensitivity = 15;    // 칸 하나가 "움직였다"(흩날림)의 기준 (칸 평균 밝기 차이)
float calmSensitivity = 150; // (2026-12-11부터 멈춤·고요함·바람은 stillRatio로 판단 — 지금은 잡음 바닥 상한에만 쓰인다)
float growSpeed = 0.05;    // 꽃이 자라는 속도 (× calm × light) — 싹→꽃: 가만히 약 10초 · 두 손 약 5초 (60fps 기준)
float lifespanSec = 40;    // 꽃의 평균 수명(초) — 보통 햇빛 기준. 두 손 들기면 짧아진다
float poseHold = 2.0;      // 자세를 몇 초 유지해야 햇빛 목표가 바뀔지
float stillCell = 8;       // 칸 하나의 움직임이 이보다 작으면 "멈춘 칸" (칸 평균 밝기 차이, 잡음 기준 MOTION_NOISE 4보다 크게)
float stillRatioMin = 0.9; // 멈춘 칸이 이 비율 이상이면 "가만히 있음" (기준 저장·자세 적용·고요함)
volatile boolean showCamera = true;  // 실제 웹캠과 판정 영역을 별도 패널로 표시 (발표 때 끌 수 있음)
boolean showDebug = true;   // 점검 정보 보기
boolean demoMode = true;    // 5분 발표용: 성장·발아·환경 반응을 빠르게

float demoGrowthScale() { return demoMode ? 2.0 : 1.0; }

// 조절판에 올릴 슬라이더 — {변수 이름, 최솟값, 최댓값}
String[] sliderNames = { "threshold", "sensitivity", "calmSensitivity", "growSpeed", "lifespanSec", "poseHold", "stillCell", "stillRatioMin" };
float[][] sliderRanges = { {5, 150}, {2, 60}, {5, 400}, {0.01, 0.2}, {10, 120}, {0.5, 5}, {2, 30}, {0.6, 0.99} };

// ※ 조절판은 마우스를 실제 창 픽셀로 읽어서, 확대하지 않고 창 픽셀 좌표에 그린다
//    위치만 배율에 맞춰 (확대된) 점검 정보 아래에 둔다
final int GUI_X = round(12 * VIEW_SCALE);
final int GUI_Y = round(190 * VIEW_SCALE);

void initGui() {
  cp5 = new ControlP5(this);
  cp5.setAutoDraw(false);   // ※ P3D에서는 3D 시점에 같이 그려지지 않게, drawGui()에서 2D로 직접 그린다

  // 반투명 바탕을 보이게 글자색을 밝게
  for (int k = 0; k < sliderNames.length; k++) {
    // addSlider의 기본 범위(0~100)와 이벤트가 원래 변수를 바꾸기 전에 보관한다.
    float initialValue = sliderValue(sliderNames[k]);
    cp5.addSlider(sliderNames[k])
       .setBroadcast(false)
       .setPosition(GUI_X, GUI_Y + k * 16)
       .setSize(130, 12)
       .setRange(sliderRanges[k][0], sliderRanges[k][1])
       .setValue(initialValue)
       .setDecimalPrecision(sliderNames[k].equals("growSpeed") ? 3 : 2);   // 0.05가 0.04로 잘려 보이지 않게
    cp5.getController(sliderNames[k]).setBroadcast(true);
    cp5.getController(sliderNames[k]).setValue(initialValue);
  }
  int y = GUI_Y + sliderNames.length * 16 + 6;
  cp5.addToggle("showCamera").setPosition(GUI_X, y).setSize(24, 12).setValue(true);
  cp5.addToggle("showDebug").setPosition(GUI_X + 80, y).setSize(24, 12).setValue(showDebug);
  cp5.addButton("resetGarden").setPosition(GUI_X + 160, y).setSize(70, 14);
  cp5.addToggle("demoMode").setPosition(GUI_X, y + 32).setSize(24, 12).setValue(true).setLabel("DEMO SPEED");
  cp5.addToggle("testLogging").setPosition(GUI_X, y + 64).setSize(24, 12).setLabel("TEST LOG");
  cp5.addButton("clearBase").setPosition(GUI_X + 110, y + 32).setSize(120, 14).setLabel("RECALIBRATE");
}

// 지금 변수 값
float sliderValue(String name) {
  if (name.equals("threshold")) return threshold;
  if (name.equals("sensitivity")) return sensitivity;
  if (name.equals("calmSensitivity")) return calmSensitivity;
  if (name.equals("growSpeed")) return growSpeed;
  if (name.equals("lifespanSec")) return lifespanSec;
  if (name.equals("stillCell")) return stillCell;
  if (name.equals("stillRatioMin")) return stillRatioMin;
  return poseHold;
}

void drawGui() {
  if (!guiVisible) return;

  // ※ Minim에도 Controller라는 이름이 있어서 controlP5.Controller라고 풀네임으로 쓴다
  for (String name : sliderNames) {
    controlP5.Controller c = cp5.getController(name);
    float v = sliderValue(name);
    if (abs(c.getValue() - v) > 0.0001) c.setValue(v);
  }
  controlP5.Controller t = cp5.getController("showDebug");
  if ((t.getValue() > 0.5) != showDebug) t.setValue(showDebug ? 1 : 0);

  controlP5.Controller cameraToggle = cp5.getController("showCamera");
  if ((cameraToggle.getValue() > 0.5) != showCamera) cameraToggle.setValue(showCamera ? 1 : 0);

  // 바탕 판 — 확대 없는 기본 카메라(창 픽셀 좌표)로 그린다
  camera();
  noStroke();
  fill(0, 120);
  rect(GUI_X - 6, GUI_Y - 6, 250, sliderNames.length * 16 + 110, 4);
  cp5.draw();
}

