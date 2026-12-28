// The pickup's numbers next to the first car's. Loaded before app.js, which draws the Stats tab from RACE().
// The first car's come from the game through data/parts.json. These few are not in that file (scripts/game.gd, CFG):
const CAR={health:100,rounds:690,mph:67,swing:160,cargo:3,shots:[0,2,4,6,8]};
// The pickup as a share of the first car's TOTAL, base and upgrades together, so every pro and con holds from stock to fully upgraded.
const TRUCK={health:.8,speed:.92,ammo:1.5,mpg:28/22,shoulder:1.2,ram:1.3,swing:360,cargo:2};
let GAME=null;                                          // data/parts.json, once it is here
// both vehicles with the same upgrades on. The belt has no look of its own here, so it goes with the machine gun.
function RACE(s){const p=(slot,i)=>GAME.slots[slot].parts[i],n=x=>Math.round(x).toLocaleString('en-US'),pc=x=>Math.round(x*100)+'%',
  health=CAR.health+p('front',s.front).health+p('plate',s.plate).health+p('roof',s.ring).health,speed=CAR.mph*p('engine',s.engine).speed,belt=p('belt',s.mg).capacity,range=(p('tank',s.tank).gallons+p('roof',s.ring).cans_gal)*GAME.mpg,off=GAME.stances[s.stance].shoulder,ram=p('front',s.front).ram;
 // [name, pickup, first car, the longest bar there is, how to write it]
 return {better:[['Gun turns through',TRUCK.swing,CAR.swing,360,x=>x+'°'],['Rounds on board',CAR.rounds*TRUCK.ammo,CAR.rounds,CAR.rounds*TRUCK.ammo,n],...(s.rocket?[['Rockets on board',CAR.shots[s.rocket]*TRUCK.ammo,CAR.shots[s.rocket],8*TRUCK.ammo,n]]:[]),['Rounds before it overheats',belt*TRUCK.ammo,belt,130*TRUCK.ammo,n],['Miles on a full tank',range*TRUCK.mpg,range,42*GAME.mpg*TRUCK.mpg,n],['Speed on the shoulder',Math.min(1,off*TRUCK.shoulder),off,1,pc]],
  worse:[['Loads it carries',TRUCK.cargo,CAR.cargo,CAR.cargo,n],['Health',health*TRUCK.health,health,306,n],['Top speed',speed*TRUCK.speed,speed,CAR.mph*1.25,x=>n(x)+' mph'],['Damage from ramming',ram*TRUCK.ram,ram,TRUCK.ram,pc]]}}
