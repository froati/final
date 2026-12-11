// =====================================================
// 제목 글자 — 흩어져 떠다니다가, 가만히 있으면 모여서 "멈춤의 정원"이 된다 (2026-12-11 추가)
//
// 기준 자세를 저장하는 동안(시작할 때 · 다시 잡을 때) 화면 위쪽에 보인다.
//   움직이면  → 기준 저장 진행도(calibrationProgress)가 0으로 돌아가 글자가 다시 흩어진다
//   멈추면    → 진행도만큼 글자가 제자리로 모이고, 다 모이면 부제가 떠오른다
//   저장되면  → 잠깐 머물렀다가 사라진다. 기준을 잃으면(사람이 떠나면) 다시 나타난다
// 관객이 첫 장면에서 "멈추면 정원이 반응한다"는 규칙을 글자로 먼저 겪게 한다.
//
// 쓰는 기능: 글자 하나하나를 객체로 (class + 배열, CH10) · createFont 한글 글꼴 (CH10)
//           noise로 떠다니기 (CH6) · 이징 (CH11) · translate/rotate/pushMatrix (CH8)
// =====================================================

final String TITLE_TEXT = "멈춤의 정원";
final String TITLE_SUB = "멈추면, 정원이 자랍니다";
final float TITLE_SIZE = 54;       // 640×480 좌표 기준 글자 크기
final float TITLE_Y = 100;         // 다 모였을 때 제목의 세로 위치 (아래 "기준 자세 저장" 알림과 겹치지 않게)
final int TITLE_STAY_MS = 1800;    // 기준 저장 뒤 제목이 머무는 시간

PFont titleFont;
TitleLetter[] titleLetters;
float titleGather = 0;   // 0 = 흩어짐, 1 = 다 모임 (이징으로 목표를 따라간다)
float titleAlpha = 1;    // 전체 투명도

class TitleLetter {
  String ch;
  float homeX, homeY;    // 다 모였을 때 자리
  float x, y, angle;     // 지금 자리 · 기울기
  float seed;            // 떠다니는 길을 글자마다 다르게

  TitleLetter(String ch, float homeX, float homeY, float seed) {
    this.ch = ch;
    this.homeX = homeX;
    this.homeY = homeY;
    this.seed = seed;
    x = random(W);
    y = random(H * 0.15, H * 0.75);
  }

  void update(float gather) {
    // 흩어진 자리: noise로 화면 위를 천천히 떠다닌다. 정원에 바람이 불면 더 크게 흔들린다
    float t = millis() * 0.00012;
    float spread = 1 + wind * 0.6;
    float sx = W * 0.5 + (noise(seed, t) - 0.5) * W * 1.3 * spread;
    float sy = H * 0.42 + (noise(seed + 40, t) - 0.5) * H * 0.9 * spread;
    // 모인 정도(gather)만큼 제자리 쪽으로. 끝에서 부드럽게 멈추도록 곡선을 씌운다
    float g = gather * gather * (3 - 2 * gather);
    float tx = lerp(sx, homeX, g);
    float ty = lerp(sy, homeY, g);
    // 이징: 목표까지 남은 거리의 일부만 따라간다 (CH11)
    x += (tx - x) * smoothRate(0.08);
    y += (ty - y) * smoothRate(0.08);
    angle = (noise(seed + 80, t * 3) - 0.5) * PI * (1 - g);
  }

  void draw(float alpha) {
    pushMatrix();
    translate(x, y);
    rotate(angle);
    fill(0, 90 * alpha);
    text(ch, 2, 2);                       // 그림자
    fill(255, 250, 235, 255 * alpha);
    text(ch, 0, 0);
    popMatrix();
  }
}

void initTitle() {
  titleFont = createFont("Malgun Gothic", TITLE_SIZE * VIEW_SCALE);
  textFont(titleFont, TITLE_SIZE);
  // 글자마다 제자리(homeX)를 정한다: 전체 폭의 가운데 정렬 + 앞 글자들의 폭
  float total = textWidth(TITLE_TEXT);
  float cursor = W / 2 - total / 2;
  ArrayList<TitleLetter> list = new ArrayList<TitleLetter>();
  for (int i = 0; i < TITLE_TEXT.length(); i++) {
    String ch = TITLE_TEXT.substring(i, i + 1);
    float cw = textWidth(ch);
    if (!ch.equals(" ")) list.add(new TitleLetter(ch, cursor + cw / 2, TITLE_Y, i * 7.3));
    cursor += cw;
  }
  titleLetters = list.toArray(new TitleLetter[0]);
  textFont(font, 13);
}

void updateTitle() {
  // 모이는 목표: 기준을 저장하는 중이면 그 진행도, 저장했으면 다 모임
  float target = hasBase ? 1 : calibrationProgress();
  titleGather += (target - titleGather) * smoothRate(target > titleGather ? 0.06 : 0.12);  // 흩어질 때가 더 빠르다
  // 보이기: 기준이 없으면 보이고, 저장 뒤 TITLE_STAY_MS 동안 머문 다음 사라진다
  boolean show = !hasBase || millis() - baseSavedMs < TITLE_STAY_MS;
  titleAlpha += ((show ? 1 : 0) - titleAlpha) * smoothRate(show ? 0.05 : 0.04);
  for (TitleLetter l : titleLetters) l.update(titleGather);
}

// 화면에 붙는 2D로 그린다 (draw()의 ④ — 깊이 검사를 끈 뒤)
void drawTitle() {
  if (titleAlpha < 0.01) return;
  pushStyle();
  textFont(titleFont, TITLE_SIZE);
  textAlign(CENTER, CENTER);
  noStroke();
  for (TitleLetter l : titleLetters) l.draw(titleAlpha);
  // 부제: 글자가 거의 다 모였을 때만 떠오른다
  float subA = constrain((titleGather - 0.8) / 0.2, 0, 1) * titleAlpha;
  if (subA > 0.01) {
    textFont(font, 15);
    fill(0, 90 * subA);
    text(TITLE_SUB, W / 2 + 1, TITLE_Y + 40 + 1);
    fill(255, 245, 220, 230 * subA);
    text(TITLE_SUB, W / 2, TITLE_Y + 40);
  }
  popStyle();
  textFont(font, 13);
}
