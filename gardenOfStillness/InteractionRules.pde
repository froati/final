// 동작 판정: 시간 비교, 조건문, 좌표 계산을 사용하는 Processing 함수와 클래스.
// PoseLatch: 자세 유지 확인 / WaveTracker: 좌우 흔들기 / ScatterGate: 아래쪽 쓸기

float calmTarget(float motion, float noise, float fullMotion) {
  return max(0f, min(1f, 1f - (motion - noise) / max(1f, fullMotion - noise)));
}

class PoseLatch {
  String value = "차렷", candidate = "차렷";
  int since = -1;
  void reset() { value = candidate = "차렷"; since = -1; }
  String update(int now, String raw) {
    if (!raw.equals(candidate)) { candidate = raw; since = now; }
    if (since < 0) since = now;
    int delay = raw.equals("차렷") ? 500 : 250;
    if (now - since >= delay) value = raw;
    return value;
  }
  void pause(int now) { candidate = value; since = now; }
}

class WaveTracker {
  int reversals = 0;
  int side = 0, direction = 0, started = -1, last = -10000, signaled = -10000;
  float extreme;
  void reset() {
    reversals = direction = side = 0;
    started = -1; last = signaled = -10000;
  }
  // 같은 쪽 손이 일정 폭 이상 좌우로 두 번 방향을 바꿔야 나비를 호출한다.
  boolean update(int now, boolean bodyStable, boolean smallHand, int handSide, float x, float stroke) {
    if (!bodyStable) { reset(); return false; }
    if (!smallHand) {
      if (now - last > 500) reset();
      return now - signaled < 500;
    }
    if (side != handSide || now - last > 500 || (now - started > 3000 && reversals < 2)) {
      reset(); side = handSide; started = now; extreme = x;
    }
    last = now;
    if (direction == 0) {
      if (abs(x - extreme) >= stroke) { direction = x > extreme ? 1 : -1; extreme = x; }
    } else if (direction > 0) {
      if (x > extreme) extreme = x;
      else if (extreme - x >= stroke) { reversals++; direction = -1; extreme = x; }
    } else {
      if (x < extreme) extreme = x;
      else if (x - extreme >= stroke) { reversals++; direction = 1; extreme = x; }
    }
    if (reversals >= 2 && now - started >= 450) signaled = now;
    return now - signaled < 500;
  }
}

class ScatterGate {
  int since = -1, lastStrong = -10000, samples;
  float minX, maxX, minY, maxY;
  void reset() { since = -1; lastStrong = -10000; samples = 0; }
  float horizontalTravel() { return since < 0 ? 0 : maxX - minX; }
  // 아래쪽 움직임의 가로 이동을 확인한다. 손을 위로 올리는 통과 동작은 제외한다.
  boolean update(int now, boolean strongLowerMotion, boolean protectedGesture,
                        float x, float y, float requiredTravel) {
    if (protectedGesture) { reset(); return false; }
    if (!strongLowerMotion) {
      if (now - lastStrong > 350) reset();
      return false;
    }
    if (since < 0 || now - lastStrong > 350) {
      since = now; samples = 0; minX = maxX = x; minY = maxY = y;
    }
    samples++; lastStrong = now;
    minX = min(minX, x); maxX = max(maxX, x);
    minY = min(minY, y); maxY = max(maxY, y);
    float dx = maxX-minX, dy = maxY-minY;
    return samples >= 4 && now-since >= 250 && dx >= requiredTravel && dx >= dy*1.2f;
  }
}
