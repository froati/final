/** 시간 기반 판정. Processing/UI와 분리하여 같은 코드로 회귀 검사를 한다. */
public final class InteractionRules {
  private InteractionRules() {}

  public static float calmTarget(float motion, float noise, float fullMotion) {
    return Math.max(0f, Math.min(1f, 1f - (motion - noise) / Math.max(1f, fullMotion - noise)));
  }

  public static class PoseLatch {
    public String value = "차렷", candidate = "차렷";
    private int since = -1;
    public void reset() { value = candidate = "차렷"; since = -1; }
    public String update(int now, String raw) {
      if (!raw.equals(candidate)) { candidate = raw; since = now; }
      if (since < 0) since = now;
      int delay = raw.equals("차렷") ? 500 : 250;
      if (now - since >= delay) value = raw;
      return value;
    }
    public void pause(int now) { candidate = value; since = now; }
  }

  public static class WaveTracker {
    public int reversals = 0;
    private int side = 0, direction = 0, started = -1, last = -10000, signaled = -10000;
    private float extreme;
    public void reset() {
      reversals = direction = side = 0;
      started = -1; last = signaled = -10000;
    }
    // 같은 쪽 손이 일정 폭 이상 좌우로 두 번 방향을 바꿔야 나비를 호출한다.
    public boolean update(int now, boolean bodyStable, boolean smallHand, int handSide, float x, float stroke) {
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
        if (Math.abs(x - extreme) >= stroke) { direction = x > extreme ? 1 : -1; extreme = x; }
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

  public static class ScatterGate {
    private int since = -1, lastStrong = -10000, samples;
    private float minX, maxX, minY, maxY;
    public void reset() { since = -1; lastStrong = -10000; samples = 0; }
    public float horizontalTravel() { return since < 0 ? 0 : maxX - minX; }
    // 아래쪽 움직임의 가로 이동을 확인한다. 손을 위로 올리는 통과 동작은 제외한다.
    public boolean update(int now, boolean strongLowerMotion, boolean protectedGesture,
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
      minX = Math.min(minX, x); maxX = Math.max(maxX, x);
      minY = Math.min(minY, y); maxY = Math.max(maxY, y);
      float dx = maxX-minX, dy = maxY-minY;
      return samples >= 4 && now-since >= 250 && dx >= requiredTravel && dx >= dy*1.2f;
    }
  }
}
