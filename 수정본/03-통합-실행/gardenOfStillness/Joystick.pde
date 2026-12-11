// =====================================================
// Joystick.pde — 조이스틱으로 1인칭 시점 걷기 (2026-12-11)
// 13주차 "조이스틱 프로세싱 응용 3"과 같은 구조:
//   조이스틱 ─analogRead→ 아두이노 ─문자 한 줄(Serial 9600)→ serialEvent() → 변수 → 시점 이동
// 아두이노 코드: arduino/gardenJoystick/gardenJoystick.ino
//
//   'w' / 's' = 앞으로 / 뒤로      'a' / 'd' = 왼쪽 / 오른쪽
//   'i' / 'o' = x / y축 가운데(손을 뗌)   'z' = 스위치 → 처음 자리로 돌아가기
//
// 정원은 "걷는 사람 = 시점"만 옮긴다. 웹캠 동작 판정·고요함과는 따로 돈다.
// 아두이노가 없거나 신호가 끊기면 키보드 WASD로 대신 걷는다 (아래 "대체 입력").
// =====================================================

import processing.serial.*;

final String JOYSTICK_PORT = "";     // 비우면 자동 선택(목록의 마지막 포트). 예: "COM3"
final int JOYSTICK_BAUD = 9600;      // 아두이노 Serial.begin과 같아야 한다
final boolean JOY_INVERT_Y = false;  // 조이스틱을 위로 밀었는데 뒤로 가면 true
final int JOY_HOLD_MS = 120;         // 같은 문자가 이 시간 안에 다시 오면 "계속 밀고 있음"

// 걸을 수 있는 범위 — 잔디를 심어 둔 곳을 벗어나지 않게 막는다 (세계 좌표, 기본 시점 = 0)
final float PLAYER_X_MIN = -170, PLAYER_X_MAX = 170;
final float PLAYER_Z_MIN = -420, PLAYER_Z_MAX = 60;   // z가 작을수록 앞(멀리)
final float WALK_SPEED = 3.0;        // 60fps 기준 한 프레임에 움직이는 거리

Serial joyPort;
String joyPortName = "";
volatile int joyLeftMs = -100000, joyRightMs = -100000, joyFwdMs = -100000, joyBackMs = -100000;
volatile boolean joyReturn = false;
int joyLastMsgMs = -100000;

float playerX = 0, playerZ = 0;      // 시점이 기본 자리에서 옮겨 간 거리
float walkVX = 0, walkVZ = 0;        // 지금 걷는 속도 (이징)

void initJoystick() {
  try {
    String[] ports = Serial.list();
    printArray(ports);
    if (ports.length == 0) { println("조이스틱 포트 없음 — 시점 고정"); return; }
    joyPortName = JOYSTICK_PORT.equals("") ? ports[ports.length - 1] : JOYSTICK_PORT;
    joyPort = new Serial(this, joyPortName, JOYSTICK_BAUD);
    joyPort.bufferUntil('\n');
    println("조이스틱 연결: " + joyPortName);
  } catch (Exception e) {
    println("조이스틱을 열 수 없다 — 시점 고정: " + e);
    joyPort = null;
  }
}

boolean joystickConnected() { return joyPort != null; }
boolean joystickActive() { return joystickConnected() && millis() - joyLastMsgMs < 1000; }

// 시리얼 스레드에서 불린다 — 시각만 기록하고 실제 이동은 draw()의 updatePlayer()에서 한다
void serialEvent(Serial p) {
  try {
    String s = p.readStringUntil('\n');
    if (s == null) return;
    s = s.trim();
    if (s.length() == 0) return;
    char ch = s.charAt(0);
    int now = millis();
    joyLastMsgMs = now;
    if (JOY_INVERT_Y) { if (ch == 'w') ch = 's'; else if (ch == 's') ch = 'w'; }
    if (ch == 'a') joyLeftMs = now;
    else if (ch == 'd') joyRightMs = now;
    else if (ch == 'w') joyFwdMs = now;
    else if (ch == 's') joyBackMs = now;
    else if (ch == 'i') { joyLeftMs = joyRightMs = -100000; }
    else if (ch == 'o') { joyFwdMs = joyBackMs = -100000; }
    else if (ch == 'z') joyReturn = true;
  } catch (Exception e) {
    println("조이스틱 수신 오류: " + e);
  }
}

// 매 프레임 — 누르고 있는 방향으로 걷는다. 손을 떼면 부드럽게 멈춘다
void updatePlayer() {
  int now = millis();
  float ix = 0, iz = 0;
  if (now - joyLeftMs < JOY_HOLD_MS) ix -= 1;
  if (now - joyRightMs < JOY_HOLD_MS) ix += 1;
  if (now - joyFwdMs < JOY_HOLD_MS) iz -= 1;   // 앞 = z 감소
  if (now - joyBackMs < JOY_HOLD_MS) iz += 1;
  // 조이스틱 신호가 없을 때만 키보드(WASD)로 대신 걷는다
  if (!joystickActive()) {
    if (!focused) keyW = keyA = keyS = keyD = false;   // 창을 벗어나면 눌린 키를 놓은 것으로 본다
    if (keyA) ix -= 1;
    if (keyD) ix += 1;
    if (keyW) iz -= 1;
    if (keyS) iz += 1;
  }
  if (ix != 0 || iz != 0) joyReturn = false;    // 다시 움직이면 돌아가기 취소

  if (joyReturn) {
    // 스위치: 처음 자리로 천천히 돌아간다
    walkVX = walkVZ = 0;
    playerX = lerp(playerX, 0, smoothRate(0.06));
    playerZ = lerp(playerZ, 0, smoothRate(0.06));
    if (abs(playerX) < 0.5 && abs(playerZ) < 0.5) { playerX = playerZ = 0; joyReturn = false; }
    return;
  }
  walkVX = lerp(walkVX, ix * WALK_SPEED, smoothRate(0.15));
  walkVZ = lerp(walkVZ, iz * WALK_SPEED, smoothRate(0.15));
  playerX = constrain(playerX + walkVX * frameStep, PLAYER_X_MIN, PLAYER_X_MAX);
  playerZ = constrain(playerZ + walkVZ * frameStep, PLAYER_Z_MIN, PLAYER_Z_MAX);
}

// ================= 대체 입력: 키보드 WASD =================
// 조이스틱이 연결되지 않았거나 1초 넘게 신호가 없으면 키보드로 걷는다.
//   W / S = 앞으로 / 뒤로   A / D = 왼쪽 / 오른쪽   Z = 처음 자리로 (조이스틱 스위치와 같은 글자)
// 한글 입력 상태에서도 되도록 key(글자) 대신 keyCode(자판 위치)로 읽는다.
boolean keyW = false, keyA = false, keyS = false, keyD = false;

void keyPressed() {
  if (keyCode == 'H') toggleTopView();   // 천장 뷰 (Meadow.pde) — 조이스틱이 있어도 받는다
  if (joystickActive()) return;   // 조이스틱이 살아 있으면 키보드는 쓰지 않는다
  setWalkKey(keyCode, true);
  if (keyCode == 'Z') joyReturn = true;
}

void keyReleased() {
  setWalkKey(keyCode, false);     // 놓는 것은 언제나 받는다 (조이스틱이 중간에 연결돼도 키가 눌린 채 남지 않게)
}

void setWalkKey(int code, boolean down) {
  if (code == 'W') keyW = down;
  else if (code == 'A') keyA = down;
  else if (code == 'S') keyS = down;
  else if (code == 'D') keyD = down;
}

String walkInputLabel() {
  if (joystickActive()) return "조이스틱 " + joyPortName + " 수신 중";
  if (joystickConnected()) return "조이스틱 " + joyPortName + " 신호 없음 → 키보드 WASD";
  return "조이스틱 없음 → 키보드 WASD";
}

// ---- 화면(기본 시점) 좌표 → 지금 시점 기준 세계 좌표 ----
// 시점이 (playerX, playerZ)만큼 옮겨 가면, 화면의 한 점은 세계에서도 그만큼 옮겨 간 자리에 있다.
// 손 흔드는 자리의 나비, 팔 끝의 덩굴처럼 "화면에서 본 자리"에 무언가를 놓을 때 쓴다.
float viewToWorldX(float sx) { return sx + playerX; }
float viewToWorldZ(float z) { return z + playerZ; }

void closeJoystick() {
  if (joyPort != null) { try { joyPort.stop(); } catch (Exception ignored) {} joyPort = null; }
}
