// =====================================================
// gardenJoystick.ino — 멈춤의 정원: 조이스틱으로 1인칭 시점 걷기 (2026-12-11)
// 13주차 "조이스틱 프로세싱 응용 3" 예제를 바탕으로 했다.
//
// 배선 (13주차 예제와 같음)
//   조이스틱 VCC → 5V,  GND → GND
//   조이스틱 X(Xout) → A0,  Y(Yout) → A1
//   조이스틱 SW(Sel) → D3  (누르면 GND에 붙는다 → INPUT_PULLUP)
//
// 보내는 문자 (한 줄에 한 글자, 9600bps) — Processing의 Joystick.pde가 받는다
//   'a' / 'd' : 왼쪽 / 오른쪽        'i' : x축 가운데 (손을 뗌)
//   'w' / 's' : 앞으로 / 뒤로        'o' : y축 가운데 (손을 뗌)
//   'z'       : 스위치를 눌렀을 때 한 번 → 처음 자리로 돌아가기
// =====================================================

const int AXIS_X = A0;
const int AXIS_Y = A1;
const int SW_P = 3;

const int LOW_TH = 300;    // 이 값 이하면 한쪽으로 민 것
const int HIGH_TH = 700;   // 이 값 이상이면 반대쪽으로 민 것

bool swWasDown = false;

void setup() {
  Serial.begin(9600);
  pinMode(SW_P, INPUT_PULLUP);
}

void loop() {
  int x = analogRead(AXIS_X);
  int y = analogRead(AXIS_Y);

  // X축 방향값
  if (x <= LOW_TH) Serial.println('a');
  else if (x >= HIGH_TH) Serial.println('d');
  else Serial.println('i');

  // Y축 방향값 (위로 밀었는데 뒤로 가면 Processing의 JOY_INVERT_Y를 true로)
  if (y <= LOW_TH) Serial.println('w');
  else if (y >= HIGH_TH) Serial.println('s');
  else Serial.println('o');

  // 스위치: 누르는 순간 한 번만 보낸다
  bool swDown = digitalRead(SW_P) == LOW;
  if (swDown && !swWasDown) Serial.println('z');
  swWasDown = swDown;

  delay(20);
}
