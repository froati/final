import java.util.Arrays;
import processing.core.*;

public class StabilityTests {
  static int passed;
  static void check(boolean value, String message) {
    if (!value) throw new AssertionError(message);
    passed++; System.out.println("PASS " + message);
  }
  static class Sim extends gardenOfStillness {
    int clock = 1000;
    public int millis() { return clock; }
    public void updateCameraInput() {} // no physical camera in deterministic tests
    void tick(int ms) { clock += ms; cameraLastFrameMs = faceSeenMs = clock; newCameraFrame = true; }
    void paint(int x0,int y0,int x1,int y1,int rgb) {
      for(int y=Math.max(0,y0);y<Math.min(480,y1);y++) for(int x=Math.max(0,x0);x<Math.min(640,x1);x++) frame.pixels[x+y*640]=rgb;
    }
  }
  static Sim sim() {
    Sim a=new Sim();
    a.g=new PGraphics(); a.g.setParent(a); a.g.colorMode(PConstants.RGB,255);
    a.useCamera=true; a.personCount=10000; a.faceNow=true; a.hasBase=true;
    a.faceX=a.baseFX=320; a.faceY=a.baseFY=160; a.faceW=a.baseFW=70;
    a.regionFX=320; a.regionFY=160; a.regionFW=70;
    a.faceSeenMs=a.cameraLastFrameMs=a.clock;
    a.frame=a.createImage(640,480,PConstants.RGB); a.frame.loadPixels();
    Arrays.fill(a.frame.pixels,0xff646464); a.refPixels=a.frame.pixels.clone();
    a.referenceMean=a.currentMeanBright=100;
    a.pose=a.rawPose="차렷"; a.calm=1; a.frameStep=1;
    a.EYE_Z=(float)(240/Math.tan(Math.PI/6)); a.HORIZON_Y=240;
    a.initScene();
    return a;
  }
  static void latchAndWave() {
    InteractionRules.PoseLatch p=new InteractionRules.PoseLatch();
    p.update(0,"두손들기"); p.update(260,"두손들기");
    check(p.value.equals("두손들기"),"pose enters after timed confirmation");
    p.update(300,"차렷"); p.update(650,"차렷");
    check(p.value.equals("두손들기"),"brief neutral dropout preserves raised pose");
    p.update(850,"차렷"); check(p.value.equals("차렷"),"real release returns to neutral");
    for(int fps:new int[]{15,30,60}) {
      InteractionRules.WaveTracker w=new InteractionRules.WaveTracker(); boolean seen=false;
      for(int t=0;t<1600;t+=1000/fps) seen|=w.update(t,true,true,1,100+t/20f,14);
      check(!seen,"one-direction hand raise never summons butterfly at "+fps+"fps");
      w.reset(); seen=false;
      for(int t=0;t<1600;t+=1000/fps) seen|=w.update(t,true,true,1,100+(float)Math.sin(t*Math.PI/300)*30,14);
      check(seen,"small left-right wrist motion summons butterfly at "+fps+"fps");
      check(!w.update(1700,false,true,1,100,14),"body movement cancels butterfly at "+fps+"fps");
    }
    InteractionRules.ScatterGate g=new InteractionRules.ScatterGate();
    boolean protectedAll=true;
    for(int t=0;t<2000;t+=40) protectedAll &= !g.update(t,true,true,100+t/5f,350,32);
    check(protectedAll,"raised-pose protection throughout a two-second movement");
    g.reset(); check(!g.update(0,true,false,100,350,32),"single strong sample cannot scatter");
    check(!g.update(200,false,false,120,350,32),"brief sweep expires");
    boolean seen=false; for(int t=400;t<1500;t+=40) seen|=g.update(t,true,false,100+t/5f,350,32);
    check(seen,"sustained intentional lower sweep can scatter");
  }
  static void inputAndConflict() {
    Sim a=sim(); a.paint(180,20,267,174,0xffeeeeee); a.paint(372,20,460,174,0xffeeeeee);
    a.tick(20); a.updatePose(); check(a.rawPose.equals("두손들기"),"actual image zones detect two raised hands");
    a.clock+=300; a.newCameraFrame=false; a.updatePose();
    check(a.pose.equals("차렷"),"duplicate draw without fresh camera frame does not confirm pose");
    a.tick(30); a.updatePose(); check(a.pose.equals("두손들기"),"fresh camera sample confirms pose");
    for(int c=2;c<10;c++) a.motion[c][20]=45;
    a.totalMotion=450;
    boolean scattered=false;
    for(int t=0;t<2000;t+=40) {a.tick(40);a.updatePose();scattered|=a.scatterPulse;}
    check(!scattered,"two-hand pose never scatters even with lower movement");
    check(!a.waving,"two-hand pose never summons butterflies");
    a.clock+=600; a.newCameraFrame=true; a.updatePose();
    check(a.growthFactor()==0 && !a.waving && !a.scatterActive,"face loss pauses growth and destructive actions");
    a.clock+=1200; a.updateInput(); a.updatePose();
    check(a.personCount==0 && a.totalMotion==0 && a.motion[3][20]==0,"stale camera clears presence and cached motion");
    a=sim(); a.faceY=a.baseFY+a.baseFW*.4f; a.tick(20);a.updatePose();a.tick(300);a.updatePose();
    check(a.pose.equals("웅크리기"),"small frontal upper-body lowering detects night gesture");
    a.clock+=5000; a.tick(30);a.updatePose();
    check(a.baseFY==160,"held lowered posture never overwrites neutral calibration");
    a.clearBase(); check(!a.hasBase && !a.waving && !a.scatterActive && a.lean==0,"recalibration clears temporal gesture state");
    a=sim();
    for(int c=2;c<10;c++)a.motion[c][20]=45;
    a.totalMotion=450; scattered=false;
    for(int t=0;t<1600;t+=40){
      for(float[] column:a.motion)Arrays.fill(column,0);
      int start=2+(t/80)%12; for(int c=start;c<start+5;c++)a.motion[c][20]=45;
      a.tick(40);a.updatePose();scattered|=a.scatterPulse;
    }
    check(scattered,"actual lower motion cells activate intentional sweep");
    a=sim(); a.motionPrimed=false;a.findMotion();
    check(a.totalMotion==0,"first camera frame primes motion baseline");
    Arrays.fill(a.frame.pixels,0xff787878);a.findMotion();
    check(a.totalMotion<1,"uniform exposure change is not body movement");
    a.paint(20,20,80,80,0xffeeeeee);a.findMotion();
    check(a.totalMotion>100,"localized real motion remains detectable after exposure compensation");
  }
  static void environmentAndGarden() {
    for(String pose:new String[]{"차렷","두손들기","왼손들기","웅크리기","팔벌리기"}) {
      Sim a=sim(); a.pose=a.rawPose=pose;
      for(int n=0;n<300;n++){a.tick(17);a.updateEnvironment();}
      check(a.appliedPose.equals(pose),"effect applies after still hold: "+pose);
      float rel=a.growthRelative();
      if(pose.equals("차렷")||pose.equals("팔벌리기"))check(Math.abs(rel-1)<.05,"neutral/arms growth x1: "+pose);
      if(pose.equals("두손들기"))check(Math.abs(rel-2)<.05,"two hands growth x2");
      if(pose.equals("왼손들기"))check(Math.abs(rel-3)<.05,"left hand predictable growth x3");
      if(pose.equals("웅크리기"))check(rel==0,"night stops growth exactly after dimming");
    }
    for(int fps:new int[]{30,60}) {
      Sim a=sim(); a.frameStep=60f/fps; a.randomSeed(5);
      gardenOfStillness.Flower f=a.new Flower(320,440,0,0xffffaaaa);
      float elapsed=0;
      while(!f.bloomed&&elapsed<12){a.tick(1000/fps);f.update();elapsed+=1f/fps;}
      check(elapsed>4.8&&elapsed<5.2,"neutral demo flower opens near 5s at "+fps+"fps");
      gardenOfStillness.Seed seed=a.new Seed(320,440,0,0xffffaaaa);
      elapsed=0; while(!seed.readyToSprout()&&elapsed<5){a.tick(1000/fps);elapsed+=1f/fps;}
      check(elapsed<=3.1,"bounded seed wait at "+fps+"fps");
    }
    Sim a=sim(); a.flowers.clear();a.seeds.clear();a.updateGarden();
    check(a.seeds.size()>0,"empty garden recovers without restart");
    for(int n=0;n<5400;n++){a.tick(17);a.updateEnvironment();a.updateGarden();}
    check(a.flowers.size()>0 && a.flowers.size()<=300 && a.seeds.size()<=100,"90 second simulated still garden remains alive and bounded");
    a.leftVine=a.plantVine(100);a.rightVine=a.plantVine(500);a.bloomRung=true;a.light=0;
    a.resetGarden();
    check(a.flowers.isEmpty()&&a.seeds.size()==70&&a.vines.isEmpty()&&a.leftVine==null&&a.rightVine==null&&a.light==.5f&&!a.bloomRung,"reset restores repeatable garden and clears vine references");
    gardenOfStillness.Flower f1=a.new Flower(280,440,0,0xffff0000),f2=a.new Flower(340,440,0,0xff0000ff);
    f1.stage=f2.stage=2;a.flowers.add(f1);a.flowers.add(f2);
    check(a.nearestOpenFlower(320,200,f1)==f2,"butterfly can choose another flower for pollination");
  }
  public static void main(String[] args) {
    latchAndWave();inputAndConflict();environmentAndGarden();
    System.out.println("ALL PASSED: "+passed+" assertions; synthetic inputs, not human recognition accuracy.");
  }
}
