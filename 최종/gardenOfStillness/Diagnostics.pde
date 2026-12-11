// 얼굴 영상은 저장하지 않는다. TEST LOG를 켜면 숫자/판정만 CSV에 남긴다.
boolean testLogging = false;
// ControlP5가 필드를 자동 연결하지 않는 환경에서도 토글을 명시적으로 처리한다.
void testLogging(boolean enabled) { testLogging = enabled; }
PrintWriter diagnosticLog;
int logSinceMs = -10000;
String logFileName = "";

String interactionStatus() {
  if (!cameraFresh()) return "웹캠 영상 수신 대기 — 연결을 확인해 주세요";
  if (personCount < 500) return "얼굴을 찾는 중 — 정면을 바라봐 주세요";
  if (!hasBase) {
    if (calibrationProgress() > 0) return "기준 저장 중 " + round(calibrationProgress()*100) + "% — 그대로 멈춰 주세요";
    if (!bodyStill()) return "손을 내리고 1초 멈추면 기준을 저장합니다 · 정지 " + round(stillRatio*100) + "%/" + round(stillRatioMin*100) + "%";
    return "손을 내리고 1초 멈추면 기준을 저장합니다 · 손 주변이 움직이는 중";
  }
  if (!faceReliable()) return "얼굴을 잠깐 놓쳐 효과 보류 — 정면을 봐 주세요";
  if (millis()-lastScatteredMs < 900) return "꽃잎 흩날림 적용 · 누적 " + scatteredFlowers + "송이";
  if (scatterActive) return "쓸기 확인 — 손이 지난 위치에 자란 꽃이 필요합니다";
  if (waving) return "한 손 좌우 왕복 확인 — 나비 유도 중";
  if (waveCandidate) return "한 손 확인 · 방향 전환 " + min(2,waveTracker.reversals) + "/2 — 좌우로 왕복";
  if (sweepCandidate) return "아래쪽 쓸기 확인 중 · 가로 이동 " + round(scatterGate.horizontalTravel()) + "/" + round(max(32,faceW*0.35));
  if (movingCells >= 2 && !waveBlockReason.equals("")) return waveBlockReason;
  if (!rawPose.equals(pose)) return "자세 전환 확인 중 — 잠시 유지해 주세요";
  if (!bodyStill()) return "움직임이 큽니다 (정지 " + round(stillRatio*100) + "%) — 자세를 만든 뒤 편하게 멈추세요";
  if (calm < 0.6) return "고요함이 차오르는 중";
  float remaining = max(0, activePoseHold()-(millis()-poseStartMs)/1000.0);
  if (remaining > 0) return pose + " 확인 · " + nf(remaining,1,1) + "초 더 유지";
  if (appliedPose.equals("두손들기")) return "두 손 적용 — 햇빛 강화 · 성장 가속";
  if (pose.equals("왼손들기")) return leftWiltTriggered ? "왼손 적용 — 꽃 시들기" : "왼손을 흔들지 말고 잠깐 유지 — 꽃 시들기";
  if (appliedPose.equals("오른손들기")) return snowMode ? (pose.equals("오른손들기") ? "눈 — 꽃이 시든다 · 손을 내리면 그친다" : "눈이 내리는 중 — 손을 내리고 가만히 있으면 그친다")
    : pose.equals("오른손들기") ? "오른손 적용 — 폭풍 · 계속 들면 천둥 · 팔을 위로 쭉 뻗으면 눈" : "폭풍이 지나가는 중 — 손을 내리고 가만히 있으면 갠다";
  if (appliedPose.equals("웅크리기")) return "상체 낮추기 적용 — 밤으로 전환";
  if (appliedPose.equals("팔벌리기")) return "팔 벌리기 적용 — 양쪽 덩굴 성장";
  if (abs(lean) > 0.2) return lean < 0 ? "정면 유지 · 왼쪽으로 산들바람" : "정면 유지 · 오른쪽으로 산들바람";
  return "기본 성장 중 — 편하게 멈추면 꽃이 자랍니다";
}

String regionWarning() {
  if (!hasBase) return "얼굴과 양손이 영상 안에 들어오도록 앉아 주세요";
  float leftWidth = max(0, min(640,regionFX-2*regionFW)-max(0,regionFX-4*regionFW));
  float rightWidth = max(0, min(640,regionFX+4*regionFW)-max(0,regionFX+2*regionFW));
  if (min(leftWidth,rightWidth) < 20) return "양옆 검사 영역이 좁습니다 — 조금 뒤로 앉아 주세요";
  if (abs(faceW-baseFW) > baseFW*0.35) return "앉은 거리가 바뀌었습니다 — 손을 내리고 재보정하세요";
  return "작은 손목 왕복: 나비 / 아래쪽 큰 쓸기: 꽃잎";
}

void updateDiagnosticLog() {
  if (!testLogging) { closeDiagnosticLog(); return; }
  if (diagnosticLog == null) {
    try {
      logFileName = "test-logs/" + new java.text.SimpleDateFormat("yyyyMMdd-HHmmss-SSS").format(new java.util.Date()) + ".csv";
      diagnosticLog = createWriter(sketchPath(logFileName));
      diagnosticLog.print("\uFEFF");
      diagnosticLog.println("ms,cameraFrame,face,base,rawPose,pose,appliedPose,motion,calm,light,growth,upL,upR,sideL,sideR,drop,lean,handCells,bodyMotion,waveTurns,waving,lowerStrong,scatter,flowers,seeds,reason,handL,handR,upperMotion,lowerMotion,waveX,waveY,sweepX,sweepY,sweepTravel,scatteredFlowers,stillRatio,handZoneMoving,faceDetected,faceHeld,reach,snowMode,snow,seatChange,reachR");
    } catch (Exception e) { println("기록 시작 실패: " + e); testLogging = false; return; }
  }
  if (millis()-logSinceMs < 200) return;
  logSinceMs = millis();
  diagnosticLog.println(millis()+","+cameraFrameCount+","+faceReliable()+","+hasBase+","+rawPose+","+pose+","+appliedPose+","+totalMotion+","+calm+","+light+","+growthRelative()+","+upL+","+upR+","+sideL+","+sideR+","+dropRatio+","+lean+","+movingCells+","+bodyMotion+","+waveTracker.reversals+","+waving+","+lowerStrongCells+","+scatterActive+","+flowers.size()+","+seeds.size()+","+interactionStatus()+","+handCellsL+","+handCellsR+","+upperHandMotion+","+lowerMotion+","+waveX+","+waveY+","+scatterX+","+scatterY+","+scatterGate.horizontalTravel()+","+scatteredFlowers+","+stillRatio+","+handZoneMovingCells()+","+faceNow+","+faceHeld+","+reachCount+","+snowMode+","+snow+","+seatChange+","+reachR);
  diagnosticLog.flush();
}

void closeDiagnosticLog() {
  if (diagnosticLog != null) { diagnosticLog.flush(); diagnosticLog.close(); diagnosticLog = null; }
}
