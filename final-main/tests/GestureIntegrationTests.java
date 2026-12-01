import java.util.Arrays;

// Regression cases based on the failed seated trial: ~40 hand cells, motion ~2000,
// torso almost still; and an accepted lower sweep that previously hit no flowers.
public class GestureIntegrationTests {
  static void clear(StabilityTests.Sim a) { for(float[] c:a.motion) Arrays.fill(c,0); }
  static void check(boolean b, String text) { StabilityTests.check(b,text); }
  public static void main(String[] args) {
    int start=StabilityTests.passed;
    for(int fps:new int[]{15,30,60}) {
      StabilityTests.Sim a=StabilityTests.sim(); boolean waving=false,scattering=false;
      for(int t=0;t<2200;t+=1000/fps) {
        clear(a); int cx=23+Math.round((float)Math.sin(t*Math.PI/420)*2);
        for(int x=cx-3;x<=cx+3;x++)for(int y=2;y<8;y++)a.motion[x][y]=45;
        a.totalMotion=2200; // the previous global <=450 gate rejected this real-world range
        a.tick(1000/fps);a.updateWaveAndScatter();a.updateButterflies();
        waving|=a.waving; scattering|=a.scatterPulse;
      }
      check(waving && !a.butterflies.isEmpty(),"42-cell hand wave with high total motion actually spawns butterfly at "+fps+"fps");
      check(!scattering,"upper wave does not scatter at "+fps+"fps");
    }
    StabilityTests.Sim a=StabilityTests.sim(); boolean seen=false;
    for(int t=0;t<1500;t+=40) {
      clear(a);int row=8-t/250;
      for(int x=22;x<27;x++)for(int y=row;y<row+3;y++)a.motion[x][y]=45;
      a.totalMotion=1500;a.tick(40);a.updateWaveAndScatter();seen|=a.waving;
    }
    check(!seen,"vertical hand raise without horizontal reversal never spawns butterfly");
    a=StabilityTests.sim();
    for(int x=22;x<28;x++)for(int y=2;y<8;y++)a.motion[x][y]=45;
    for(int x=14;x<18;x++)for(int y=12;y<22;y++)a.motion[x][y]=80;
    a.totalMotion=5000;a.tick(40);a.updateWaveAndScatter();
    check(!a.waveCandidate && !a.waving,"large torso movement still blocks butterfly");
    InteractionRules.WaveTracker w=new InteractionRules.WaveTracker();
    w.update(0,true,true,1,100,12);w.update(150,true,true,1,150,12);
    w.update(350,true,false,1,150,12); // slow turn: no changed cells for 200ms
    w.update(500,true,true,1,100,12);
    check(w.update(700,true,true,1,150,12),"brief pause at reversal keeps wave history");
    InteractionRules.ScatterGate gate=new InteractionRules.ScatterGate();seen=false;
    for(int t=0;t<800;t+=40)seen|=gate.update(t,true,false,300,400-t*.2f,32);
    check(!seen,"vertical raise through lower region does not scatter");
    gate.reset();seen=false;
    for(int t=0;t<800;t+=40)seen|=gate.update(t,true,false,300+(float)Math.sin(t)*5,350,32);
    check(!seen,"small stationary motion does not scatter");
    gate.reset();seen=false;
    for(int t=0;t<500;t+=40)seen|=gate.update(t,true,false,100+t*.25f,350,32);
    check(seen,"one natural half-second horizontal sweep is accepted");
    a=StabilityTests.sim();a.flowers.clear();a.seeds.clear();a.calm=0;
    for(int n=0;n<6;n++) {
      gardenOfStillness.Flower f=a.new Flower(320+((n<3 ? 100+n*30 : 470+(n-3)*30)-320)/a.depthScale(-400),440,-400,0xffffaaaa);
      f.stage=2;f.size=22;f.bloomed=true;a.flowers.add(f);
    }
    gardenOfStillness.Flower f=a.flowers.get(0);
    float oldCamY=a.screenToCamY(a.webcamViewY(f.headY(),f.z));
    check(oldCamY<a.faceY+a.faceW*.7f,"visible mature flowers lie above the old lower-camera hit zone");
    for(int t=0;t<430;t+=40) {
      clear(a); int c0=3+t/80;
      for(int x=c0;x<c0+4;x++)for(int y=17;y<20;y++)a.motion[x][y]=24;
      a.totalMotion=300;a.tick(40);a.updateWaveAndScatter();a.updateGarden();
    }
    check(a.scatteredFlowers==3 && a.flowers.size()==3 && !a.petals.isEmpty(),"accepted sweep removes visible flowers and creates petals, capped at three per pulse");
    a=StabilityTests.sim();a.flowers.clear();a.seeds.clear();
    gardenOfStillness.Flower left=a.new Flower(100,440,0,0xffffaaaa), right=a.new Flower(500,440,0,0xffffaaaa);
    left.stage=right.stage=2;left.size=right.size=22;a.flowers.add(left);a.flowers.add(right);
    a.sweepColumnSeen[5]=a.clock;a.scatterX=100;a.scatterNearHand();
    check(a.scatteredFlowers==1 && a.flowers.contains(right) && !a.flowers.contains(left),"left sweep removes left flower and preserves right flower");
    a.scatterNearHand();
    check(a.scatteredFlowers==1 && a.flowers.contains(right),"empty left region never falls back to right flower");
    Arrays.fill(a.sweepColumnSeen,-10000);a.sweepColumnSeen[25]=a.clock;a.scatterX=500;a.scatterNearHand();
    check(a.scatteredFlowers==2 && a.flowers.isEmpty(),"right sweep removes right flower");
    a=StabilityTests.sim();a.flowers.clear();a.seeds.clear();
    left=a.new Flower(100,440,0,0xffffaaaa);right=a.new Flower(500,440,0,0xffffaaaa);
    left.stage=right.stage=2;left.size=right.size=22;a.flowers.add(left);a.flowers.add(right);
    a.sweepColumnSeen[5]=a.clock;a.tick(300);a.sweepColumnSeen[25]=a.clock;a.scatterX=500;a.scatterNearHand();
    check(a.flowers.contains(left) && !a.flowers.contains(right),"sweep follows hand and expires old left region after moving right");
    a=StabilityTests.sim();clear(a);a.sweepColumnSeen[5]=a.clock;a.rawPose=a.pose="두손들기";
    a.motion[5][18]=40;a.motion[5][19]=40;a.motion[6][18]=40;a.tick(40);a.updateWaveAndScatter();
    check(!a.sweepHitsScreenX(100) && !a.scatterPulse,"raised hands clear any previous sweep region");
    if (StabilityTests.passed-start != 19) throw new AssertionError("Missing gesture cases");
    System.out.println("GESTURE TESTS PASSED: "+(StabilityTests.passed-start));
  }
}
