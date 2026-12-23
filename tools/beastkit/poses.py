"""test poses (Blender degrees about x, y, z at the joint pivot; +x lifts the nose / swings a foot forward)"""
bear={
 'rest':{},
 'rear':{'Body':{'r':(48,0,0),'t':(0,-1.5,-1.2)},'LegFL':{'r':(38,0,8)},'LegFR':{'r':(20,0,-8)},'LegHL':{'r':(-48,0,0)},'LegHR':{'r':(-48,0,0)},'Head':{'r':(-30,0,0)},'Jaw':{'r':(-24,0,0)}},
 'swipe':{'Body':{'r':(12,-6,14)},'LegFR':{'r':(62,-18,10)},'LegFL':{'r':(-12,0,0)},'LegHL':{'r':(-20,0,0)},'LegHR':{'r':(-4,0,0)},'Head':{'r':(-6,0,10)},'Jaw':{'r':(-18,0,0)}},
 'charge':{'Body':{'r':(-6,0,0)},'LegFL':{'r':(38,0,0)},'LegFR':{'r':(28,0,0)},'LegHL':{'r':(-32,0,0)},'LegHR':{'r':(-40,0,0)},'Head':{'r':(-10,0,0)}},
 'roar':{'Body':{'r':(6,0,0)},'LegFL':{'r':(-6,0,0)},'LegFR':{'r':(-6,0,0)},'LegHL':{'r':(-6,0,0)},'LegHR':{'r':(-6,0,0)},'Head':{'r':(16,0,0)},'Jaw':{'r':(-32,0,0)}}}
guardian={
 'rest':{},
 'raise':{'Body':{'r':(8,0,-10)},'ArmR':{'r':(150,0,12)},'ForearmR':{'r':(35,0,0)},'ArmL':{'r':(-18,0,0)},'ForearmL':{'r':(25,0,0)},'Head':{'r':(4,0,8)},'LegR':{'r':(-10,0,0)},'LegL':{'r':(4,0,0)}},
 'slam':{'Body':{'r':(-26,0,8),'t':(0,0,-1.2)},'ArmR':{'r':(62,0,-6)},'ForearmR':{'r':(8,0,0)},'ArmL':{'r':(-20,0,0)},'ForearmL':{'r':(30,0,0)},'Head':{'r':(16,0,0)},'Jaw':{'r':(-20,0,0)},'LegR':{'r':(34,0,0)},'LegL':{'r':(12,0,0)}},
 'sweep':{'Body':{'r':(-8,0,38)},'ArmR':{'r':(52,-30,20)},'ForearmR':{'r':(22,0,20)},'ArmL':{'r':(-24,8,0)},'ForearmL':{'r':(28,0,0)},'Head':{'r':(4,0,-22)},'LegR':{'r':(8,0,-20)},'LegL':{'r':(8,0,-20)}},
 'kneel':{'Body':{'r':(-22,0,0),'t':(0,-1,-4.2)},'ArmR':{'r':(38,0,0)},'ForearmR':{'r':(22,0,0)},'ArmL':{'r':(34,0,0)},'ForearmL':{'r':(26,0,0)},'Head':{'r':(-16,0,0)},'LegR':{'r':(78,0,-8)},'LegL':{'r':(-48,0,0)}}}
POSES={'RuneBear':bear,'AncientGuardian':guardian}
