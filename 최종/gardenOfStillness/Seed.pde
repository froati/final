// =====================================================
// Seed.pde — 씨앗 (담당 B) — 3D
// 시든 꽃에서 떨어져 → 바람에 날리며 → 땅에 내려앉고 → 고요한 시간을 누적하여 싹튼다
// 처음 평원에는 씨앗이 흩어져 있다 (06-1 §3-1 "앞사람이 남긴 씨앗"). 관객이 멈춰 있어야 싹튼다.
// =====================================================

class Seed {
  float x, y, z;
  float vx, vy;          // 속도
  color c;               // 다음 꽃이 물려받을 색
  float sproutProgress = 0;
  float sproutNeed = random(180, 540);
  boolean landed = false;

  Seed(float x, float y, float z, color c) {
    this.x = x;
    this.y = y;
    this.z = z;
    this.c = c;
    vx = random(-1, 1);
    vy = random(-1.5, 0);              // 살짝 튀어 오르며 떨어진다
    if (y >= GROUND_Y) landed = true;  // 땅에서 시작하면 이미 내려앉은 씨앗
  }

  void update() {
    if (!landed) {
      vy = min(vy + 0.2, 3);   // 중력 (최고 속도 3)
      vx *= 0.98;
      x += vx + windX() * 3;   // 바람 방향으로 옆으로 (B4-5: 몸을 기울인 쪽)
      y += vy;
      if (y >= GROUND_Y) {
        y = GROUND_Y;
        landed = true;
      }
    } else {
      // 땅 위 씨앗도 센 바람에 굴러간다. 단 오른손 폭풍(storm)으로는 굴리지 않는다 (2026-12-11):
      // 폭풍은 몇 초씩 계속 불어서 씨앗이 모두 화면 밖으로 사라지면 폭풍 뒤에 다시 필 수 없다.
      float roll = windX() - storm;
      if (abs(roll) > 0.3) x += roll * random(0.5, 2);
    }
  }

  // 고요함 1에서 보통 3~9초, 시연 모드 1~3초의 누적 대기. 거름은 최대 4배 가속.
  boolean readyToSprout() {
    float boost = 1 + 3 * soilAt(x, z);
    if (landed && inputReady() && calm > 0.6 && light > 0.1 && snow < 0.4) {   // 눈(Snow.pde): 추워서 싹트지 않는다
      sproutProgress += frameStep * calm * boost * (demoMode ? 3 : 1);
    }
    return sproutProgress >= sproutNeed && landed && inputReady() && light > 0.1 && calm > 0.6 && snow < 0.4;
  }

  boolean offScreen() {
    return abs(x - W / 2.0) > visibleHalfWidth(z) + 60;
  }

  void display() {
    noStroke();
    fill(lerpColor(color(110, 80, 50), c, 0.35));
    pushMatrix();
    translate(x, y - 1, z);
    ellipse(0, 0, 4, 3);
    popMatrix();
  }
}
