// The convertible's body as one smooth surface. Every painted panel is cut out of it, and everything bolted on asks it where the metal is.
// Vehicle space, metres: x forward, y up, z toward the passenger side, ground at y 0. Both sides are the same, so everything here is for z >= 0.
// How it works: four plain shapes (side, top, nose, tail) are melted into one with soft edges. hull(x,y,z) is 0 on the metal, negative inside, positive outside.
// To change the shape, change the curves in part 2. Panels, gaps, lights, stripes and decals all follow.

/* ---------- 1. tools ---------- */
// a smooth curve through [x, value] points, straight on beyond its ends
function curve(p){const n=p.length,X=p.map(q=>q[0]),Y=p.map(q=>q[1]),h=[],m=new Array(n).fill(0),b=[1],c=[0],d=[0];for(let i=0;i<n-1;i++)h.push(X[i+1]-X[i]);
 for(let i=1;i<n-1;i++){const w=h[i-1]/b[i-1];b.push(2*(h[i-1]+h[i])-w*c[i-1]);c.push(h[i]);d.push(6*((Y[i+1]-Y[i])/h[i]-(Y[i]-Y[i-1])/h[i-1])-w*d[i-1])}
 for(let i=n-2;i>0;i--)m[i]=(d[i]-c[i]*m[i+1])/b[i];
 const s0=(Y[1]-Y[0])/h[0]-h[0]*m[1]/6,s1=(Y[n-1]-Y[n-2])/h[n-2]+h[n-2]*m[n-2]/6;
 return x=>{if(x<=X[0])return Y[0]+(x-X[0])*s0;if(x>=X[n-1])return Y[n-1]+(x-X[n-1])*s1;let i=0;while(x>X[i+1])i++;const u=X[i+1]-x,v=x-X[i],k=h[i];return (m[i]*u*u*u+m[i+1]*v*v*v)/(6*k)+(Y[i]/k-m[i]*k/6)*u+(Y[i+1]/k-m[i+1]*k/6)*v}}
const smooth=(a,b,x)=>{const t=clamp((x-a)/(b-a),0,1);return t*t*t*(t*(6*t-15)+10)};
// the larger of two shapes, rounded over where they meet. k is how wide the rounding is: about a circle of .57 k
const melt=(a,b,k)=>{const h=Math.max(k-Math.abs(a-b),0)/k;return Math.max(a,b)+h*h*h*k/6};
const bump=(z,c,w)=>Math.exp(-(((z-c)/w)**2));

/* ---------- 2. the shape ---------- */
const topC=curve([[-2.50,.992],[-2.30,1.004],[-2.0,1.008],[-1.5,1.000],[-1.1,.970],[-.8,.932],[-.4,.898],[.2,.888],[.63,.894],[1.0,.866],[1.4,.812],[1.8,.726],[2.1,.640],[2.3,.572],[2.5,.496]]),    // height down the middle
 topE=curve([[-2.50,.955],[-2.2,.974],[-1.8,.982],[-1.47,.976],[-1.15,.948],[-.85,.910],[-.5,.888],[0,.877],[.5,.870],[.9,.850],[1.4,.800],[1.75,.728],[2.05,.640],[2.3,.548],[2.5,.470]]),            // height out over the wheels
 wide=curve([[-2.50,.905],[-2.2,.962],[-1.85,1.000],[-1.47,1.014],[-1.1,.988],[-.7,.950],[-.2,.930],[.4,.930],[.9,.950],[1.4,.976],[1.8,.952],[2.1,.890],[2.5,.760]]),                                   // half the width, where it is widest
 tuck=curve([[-2.5,.045],[-1.47,.036],[-.9,.050],[-.3,.062],[.4,.062],[.9,.045],[1.4,.028],[2.5,.030]]),                                                                                                 // how far the side leans in from there up to the top
 soft=curve([[-2.5,.15],[-2.1,.19],[-1.47,.23],[-1.0,.16],[-.6,.082],[0,.078],[.5,.088],[.95,.18],[1.4,.25],[1.9,.24],[2.5,.18]]),                                                                       // how soft the shoulder is: crisp at the doors, round over the wheels
 noseX=curve([[.18,2.200],[.26,2.325],[.34,2.402],[.42,2.446],[.50,2.462],[.57,2.456],[.66,2.420],[.75,2.365]]),                                                                                         // the nose from the side: how far forward at each height
 tailX=curve([[.20,-2.285],[.30,-2.372],[.40,-2.430],[.50,-2.460],[.58,-2.456],[.66,-2.430],[.76,-2.412],[.88,-2.416],[.96,-2.444],[1.04,-2.480]]);                                                      // the tail the same way: a hollow for the lights, a lip above it
const WR=.402,WY=.368;                                                    // the wheel openings: radius, and height of the middle
// from above: fenders that rise over the front wheels with a valley inside them, a low bulge down the hood, hips, and two humps behind the seats
const HUMP=.385,humpAt=x=>.062*smooth(-1.43,-1.00,x)*(1-smooth(-.90,-.72,x));
function hullTop(x,z){const c=topC(x),q=z/.80,f=smooth(.45,1.05,x)*(1-smooth(1.70,2.25,x)),r=smooth(-2.35,-1.75,x)*(1-smooth(-1.25,-.85,x)),h=humpAt(x);
 return c+(topE(x)-c)*q*q+(f?f*(.040*bump(z,.745,.135)-.020*bump(z,.49,.13)+.010*bump(z,0,.25)):0)+(r?r*(.020*bump(z,.80,.13)-.012*bump(z,.60,.10)):0)+(h?h*bump(z,HUMP,.150):0)}
// the hollow behind the front wheel, running back into the door
const VENT=.905,covTop=x=>.700+.020*(x+.1),covLow=x=>lerp(.580,.335,smooth(-.45,.86,x));
function cove(x,y){if(x>VENT+.012||x<-.55)return 0;const t=covTop(x),b=covLow(x);return .050*smooth(-.55,.42,x)*(1-smooth(VENT,VENT+.012,x))*smooth(t+.010,t-.026,y)*smooth(b-.055,b+.045,y)}
const foldY=x=>.716+.020*(x+.1);                                         // the line the hollow hangs from; it runs on over the back wheel and fades
function hullSide(x,y){let w=wide(x);w-=y<.58?.066*((.58-y)/.34)**2:tuck(x)*(Math.max(0,y-.60)/.28)**1.9;
 for(const c of [P.fa,P.ra]){const d=Math.hypot(x-c,y-WY);if(d<.62)w+=.014*Math.exp(-(((d-WR)/.055)**2))}
 if(x>-1.6&&x<VENT)w+=.0045*bump(y,foldY(x),.016)*smooth(-1.6,-.9,x)*(1-smooth(.80,VENT,x));return w-cove(x,y)}
function hull(x,y,z){z=Math.abs(z);const s=z-hullSide(x,y),t=y-hullTop(x,z);let f=melt(s,t,soft(x));
 if(x>1.55){const n=x-noseX(y)+.330*(z/.75)**2.25,k=lerp(.075,.34,smooth(-.22,.10,s-t));f=melt(f,n,k)}
 if(x<-1.75){const n=tailX(y)+.135*(z/.85)**3+.012*z-x,k=lerp(.028,.30,smooth(-.20,.06,s-t));f=melt(f,n,k)}
 return f}

/* ---------- 3. asking it ---------- */
// from a point inside, straight out until the metal: how far that is
function shoot(ox,oy,oz,dx,dy,dz,far){let a=0,b=far||1.6,fa=hull(ox,oy,oz),fb=hull(ox+dx*b,oy+dy*b,oz+dz*b),side=0;
 for(let i=0;i<24;i++){let m=(a*fb-b*fa)/(fb-fa);if(!(m>a&&m<b))m=(a+b)/2;const f=hull(ox+dx*m,oy+dy*m,oz+dz*m);if(Math.abs(f)<2e-7||b-a<1e-6)return m;
  if(f<0){a=m;fa=f;if(side<0)fb/=2;side=-1}else{b=m;fb=f;if(side>0)fa/=2;side=1}}return (a+b)/2}
const _side=new Map();
function sideSurf(x,y){const k=Math.round(x*2e4)*4e4+Math.round(y*2e4),c=_side.get(k);if(c!==undefined)return c;const v=.25+shoot(x,y,.25,0,0,1,1.1);if(_side.size<1e5)_side.set(k,v);return v}      // how far out the metal is, at a place along the car and a height
const topY=(x,z)=>.42+shoot(x,.42,Math.abs(z),0,1,0,.9);                  // how high it is, at a place seen from above
// which way the metal faces there
function hullN(p){const e=.0016,x=p.x,y=p.y,z=Math.abs(p.z),s=p.z<0?-1:1;return V(hull(x+e,y,z)-hull(x-e,y,z),hull(x,y+e,z)-hull(x,y-e,z),s*(hull(x,y,z+e)-(z>e?hull(x,y,z-e):hull(x,y,e-z)))).normalize()}
const arch=(x,c)=>{const d=Math.abs(x-c);return d<WR?WY+Math.sqrt(WR*WR-d*d):0},archY=x=>Math.max(arch(x,P.fa),arch(x,P.ra));           // the edge of the wheel openings
