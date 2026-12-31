// Route-space metres. Stateless: the demo samples tiles on workers and samples
// an arbitrary point in the pilot's flight step, in either order.
#pragma once
#include <cmath>
#include <cstdint>

namespace alien {
struct Scene {
    int fromLand, toLand, from, to, dayCode, seed;
    float dest, ridge, ridgeZ;
    int difficulty;
};
struct Surface {
    float ground, visible, weight;
    int biomeA, biomeB;
    float mix, cover, datum;
};
static_assert(sizeof(Scene)==40 && sizeof(Surface)==32);

inline float sat(float t) {return t<0 ? 0 : t>1 ? 1 : t;}
inline float smooth(float a,float b,float x) {
    const float t=sat((x-a)/(b-a));
    return t*t*(3-2*t);
}
inline float lerp(float a,float b,float t) {return a+(b-a)*t;}
inline float sq(float x) {return x*x;}
inline float hash(int x,int y,unsigned salt) {
    auto n=unsigned(x)*0x5bd1e995u+unsigned(y)*0x85ebca6bu+salt;
    n=(n^(n>>16))*0x7feb352du;
    n=(n^(n>>15))*0x846ca68bu;
    return float((n^(n>>16))>>8)*(1.f/16777216.f);
}
inline float noise(float x,float y,unsigned salt) {
    const int a=int(std::floor(x)),b=int(std::floor(y));
    const float tx=smooth(0,1,x-float(a)),ty=smooth(0,1,y-float(b));
    return lerp(lerp(hash(a,b,salt),hash(a+1,b,salt),tx),
                lerp(hash(a,b+1,salt),hash(a+1,b+1,salt),tx),ty);
}
// Keep in sync with Awake.sites. Different contracts reshuffle the fault
// lines. Craters are far enough apart for their rims to remain continuous.
inline float nursery(float dest) {
    return std::fmin(25000.f,std::fmax(10200.f,std::floor(dest*.36f+.5f)));
}
inline float ringX(float dest) {
    return std::floor(std::fmin(dest*.655f,dest-9350.f)+.5f);
}
inline float craterX(float cx,int i) {return cx+(i==0 ? 0.f : i==1 ? 1500.f : 2850.f);}
inline float craterY(int seed,int i) {
    const float side=seed&1 ? -1.f : 1.f;
    return side*(i==0 ? 540.f : i==1 ? -5080.f : 5550.f);
}
inline float blend(const Scene& s,float x) {
    if(!(s.dest>=21500.f && s.dest<=500000.f) || !std::isfinite(x)) return 0;
    // The protected final includes the whole native high-Alps basin.
    const float apron=s.to==6 ? 8200.f : 5400.f;
    return smooth(2950,5700,x)*smooth(apron,apron+2200,s.dest-x);
}
// Keep all landforms in absolute route space. The same point can be sampled
// first for a far tile, the altimeter, the colour pass or an aircraft probe.
inline float line(float a,float b,float t) {return sat((t-a)/(b-a));}
inline float crest(float d,float width) {return sat(1-std::fabs(d)/width);}
inline float knots(float a,unsigned seed) {
    const int i=int(std::floor(a));
    return lerp(hash(i,0,seed),hash(i+1,0,seed),a-float(i));
}
struct Land {float z, chalk, floor, ray;};
struct Rift {float offset, width, step, outer;};
// Two linked faults with independent lips. Changing the route changes the
// strike, throw, width and locations of cross-cutting secondary grabens.
inline Rift rift(float x,float y,unsigned seed) {
    const float centre=925*(knots(x/3640,seed+1)-.5f)+325*(knots(x/1370,seed+2)-.5f);
    const float v=y-centre;
    const unsigned k=seed+(v<0 ? 291u : 89u);
    const float width=810+605*knots(x/3060,k)+220*knots(x/930,k+1);
    const float bench=175+340*knots(x/1980,k+2);
    return {v,width,bench,1780+915*knots(x/6300,k+3)};
}
// Normalised radial profiles. Complex impacts have slumped concentric
// terraces and an off-centre rebound peak. Occupied basins omit that peak.
// 'target' is the reference rim-foot height, not the final crest elevation.
inline void impact(Land& a,float dx,float dy,float r,float target,float bed,
                   float lift,unsigned key,bool complex,bool occupied,float chips) {
    const float d2=dx*dx+dy*dy;
    if(d2>=sq(1.83f*r))return;
    const float d=std::sqrt(d2)/r;
    const float u=dx/(r*(d+.02f)),v=dy/(r*(d+.02f));
    const float dent=noise(4*u,4*v,key)-.5f;
    const float landslip=noise(8*u,8*v,key+37);
    const float radius=d*(1+.037f*dent+.03f*(chips-.5f));
    const float fracture=(.5f-landslip)*.083f+dent*.065f;
    const float rim=crest(radius-1,.105f);
    float z;
    if(radius<1) {
        const float t=radius+fracture*crest(radius-.69f,.32f);
        // A broken slope with flat landings, or a continuous simple bowl.
        const float wall=complex ?
            .18f*line(.35f,.65f,t)+.21f*line(.52f,.59f,t)+
            .26f*line(.70f,.77f,t)+.35f*line(.81f,1,t) : t*t;
        z=lerp(bed,target,wall);
        if(complex&&!occupied&&radius<.4f) {
            const float spine=std::fmax(0.f,1-std::sqrt(sq(dx/r+.047f)+sq(dy/r-.051f))/.267f);
            const float peak=std::fmax(spine,.72f-std::sqrt(sq(dx/r-.097f)+sq(dy/r+.014f))/.21f);
            z+=std::fmax(0.f,peak)*(.82f+.23f*chips)*(target+lift-bed)*.73f;
        }
        z+=lift*line(.73f,1.f,t);
    } else {
        const float r2=radius*radius;
        z=target+lift/(r2*r2);
    }
    const float ejecta=sq(sat(1-(radius-1)*1.24f))*line(.94f,1.09f,radius);
    const float ray=line(.54f,.78f,noise(10*u,10*v,key+14))*ejecta;
    z+=lift*((chips-.5f)*.295f+dent*.43f)*(rim+ejecta*.57f)+lift*.19f*ray;
    const float mask=1-smooth(1.01f,occupied ? 1.50f : 1.59f,radius);
    a.z=lerp(a.z,z,mask);
    a.chalk=lerp(a.chalk,rim*(.64f+.36f*chips)+.36f*crest(radius-.74f,.064f),mask);
    a.floor=lerp(a.floor,complex ? 1-smooth(.32f,.58f,radius) : sat(1-radius),mask);
    a.ray=std::fmax(a.ray*(1-mask),ray);
}
// Fields of smaller impacts continue across chunk boundaries. The spacing
// trades rim size against number. Neighbour cells cover the entire apron.
inline void scatter(Land& a,float x,float y,float cell,unsigned key,float chips) {
    const int ix=int(std::floor(x/cell)),iy=int(std::floor(y/cell));
    const float u=x/cell-float(ix),v=y/cell-float(iy);
    // The centres are stratified by cell but never aligned on either axis.
    const int sx=ix+(u<.5f ? -1 : 0),sy=iy+(v<.5f ? -1 : 0);
    for(int i=sx;i<=sx+1;i++)for(int j=sy;j<=sy+1;j++) {
        const float age=hash(i,j,key+50);
        if(age<.22f)continue;
        const float r=cell*(.102f+.211f*sq(hash(i,j,key+90)));
        const float dx=x-(float(i)+.16f+.68f*hash(i,j,key+5))*cell;
        const float dy=y-(float(j)+.16f+.68f*hash(i,j,key+3))*cell;
        if(dx*dx+dy*dy>=sq(1.83f*r))continue;
        const float deep=std::fmin(a.z*.76f,r*(.37f+.13f*age));
        impact(a,dx,dy,r,a.z,a.z-deep,r*(.12f+.10f*age),key+unsigned(i*3+j),false,false,chips);
    }
}
inline Land landform(const Scene& s,float x,float y) {
    const unsigned seed=unsigned(s.seed)*2654435761u+unsigned(s.dayCode);
    const float chips=noise(x/210,y/195,seed+78);
    const float rubble=noise(x/518,y/444,seed+33);
    const float plates=noise(x/4420,y/3890,seed+24);
    const float rough=chips*43+rubble*79+plates*112;
    const float cx=nursery(s.dest);
    const float lateral=std::fabs(y);
    const auto f=rift(x,y,seed);
    const float v=std::fabs(f.offset);
    const float flank=v-f.width;
    const float fracture=x+std::fmin(4100.f,v)*.38f+147*rubble;
    const float split=std::fabs(2*knots(fracture/397,seed+18)-1);
    const float spur=162*split+262*(rubble-.5f)+93*(chips-.5f);
    const float toe=flank+spur;
    const float scarp=toe-f.step;
    const float bluff=scarp-210-rubble*320;
    // The inner fissure has a distinct flat bottom and two narrow benches.
    const float inner=std::fabs(f.offset-380*(knots(x/1800,seed+5)-.5f));
    const float trench=line(243,403,inner+96*chips);
    const float base=42+.54f*rough+trench*(163+rough*.51f);
    // Talus, lower fault, exposed horizontal bench, main cliff, top scarp.
    const float wall=.13f*line(-415,110,toe)+.21f*line(-45,139,toe)
                    +.38f*line(-50,138,scarp)+.13f*line(0,335,scarp)
                    +.15f*line(-80,90,bluff);
    float z=base+wall*(f.outer+rough*1.55f+136*split-278);
    // Short oblique side valleys split the main wall. Each branch has a
    // fork, an uneven terminal cliff and a delta of fallen rock at its toe.
    const unsigned side=seed+(f.offset<0 ? 301u : 709u);
    const float branch=x+(v-1130)*.54f+rubble*181+chips*52;
    const int row=int(std::floor(branch/5840));
    const float run=branch-(float(row)+.34f+.32f*hash(row,4,side))*5840;
    const float len=2450+3460*hash(row,16,side);
    const float width=290+340*hash(row,1,side);
    const float fork=std::fmax(0.f,v-2060);
    const float channel=std::fmin(std::fabs(run),std::fabs(run-std::fmin(1120.f,fork*.49f))+206);
    const float gorge=1-line(width*.57f,width+166,channel+v*.034f);
    const float tributary=gorge*(1-smooth(len-690,len,v))*smooth(470,1150,v);
    z=lerp(z,std::fmin(z,285+.128f*v+rough*1.8f+channel*.15f),tributary);
    z+=235*crest(run,1080)*crest(toe-64,920)*smooth(0,350,v);
    // Isolated, flat-topped blocks remain on the shoulders. Sparse deep
    // transverse cuts expose the layered substrate above the upper fault.
    const float joint=std::fabs(2*noise((x+y*.21f)/1620,y/3510,side+18)-1);
    z+=smooth(235,1280,bluff)*(1-tributary)*
       ((plates-.5f)*715+364*line(.33f,.45f,joint)-553*crest(joint,.107f));
    Land a={z,0,(1-trench)*.82f,0};
    // Long intervals between major impacts preserve the run of open chasm.
    // Impact basins cross the fault, cutting out a whole sector of wall.
    const float chain=(x-cx-6700)/14200;
    const int j=int(std::floor(chain+.5f));
    const float parity=(s.seed&1 ? 1.f : -1.f)*(j&1 ? -1.f : 1.f);
    const float basinX=cx+6700+float(j)*14200;
    const float basinY=parity*(1000+620*hash(j,0,seed+21));
    const float radius=1700+510*hash(j,3,seed+43);
    // Sparse old craters precede the fresh excavations. Older rim arcs
    // can be cut away by a giant impact, never erase its rebound peak.
    scatter(a,x+318,y,4150,seed+213,chips);
    impact(a,x-basinX,y-basinY,radius,653+rough*.71f,82+rough*.28f,489,seed+31,true,false,chips);
    impact(a,x-basinX-1360,y+parity*3540,1130,1515+rough*.87f,644+rough*.39f,337,seed+50,true,false,chips);
    // A short chain of secondaries along the downrange ejecta fan.
    const float down=x-basinX;
    if(down>1270&&down<5780)for(int i=0;i<4;i++) {
        const float k=float(i);
        const float offset=parity*(688+365*k+213*hash(i,j,seed+12));
        const float depth=std::fmax(41.f,a.z-171+21*k);
        impact(a,down-1950-791*k,y-basinY-offset,423-44*k,a.z,depth,128-15*k,
               seed+unsigned(i)+213,false,false,chips);
    }
    scatter(a,x,y,1670,seed+79,chips);
    // At either side of the nursery keep both evasive turns flyable. A
    // low speed first departure still has time to climb before the warning.
    const float shoulder=smooth(cx-7500,cx-5500,x)*(1-smooth(cx+2500,cx+4250,x))*
                         (1-smooth(2480,3630,lateral));
    a.z=lerp(a.z,std::fmin(a.z,745+rough*1.65f),shoulder);
    const float opening=(1-smooth(7780,9130,x))*(1-smooth(930,2080,lateral));
    a.z=lerp(a.z,std::fmin(a.z,147+.155f*(x-2950)+rough*.47f),opening);
    // The short contracts can put the far rim under the descent path.
    // Let the inner scarps die out towards the runway. Keep the raised
    // rim visible, and leave marked ridges and the native final untouched.
    const float descent=(1-smooth(7540,10500,s.dest-x))*(1-smooth(460,1560,lateral));
    a.z-=.37f*descent*std::fmax(0.f,a.z-278);
    // Erode the exposed highlands. Two oblique joint systems split the
    // face into layered spurs. A small incised fan breaks up the toes.
    // Carve first so the marked saddle, three occupied basins and gate
    // still get their prescribed profiles after weathering.
    const float exposed=smooth(354,880,a.z);
    if(exposed>0) {
        const float u=x+.34f*y,downhill=y-.34f*x;
        const float bend=65*(chips-.5f)+133*(rubble-.5f);
        const float w=noise((u+bend)/78,downhill/129,seed+846)-.5f;
        const float rock=noise((x-.19f*y+bend+23*w)/49,(y+.23f*x)/81,seed+924);
        const float fault=std::fabs(noise((u+2*bend+32*w)/263,downhill/577,seed+593)-.5f)*2;
        const float spurline=std::fabs(noise((x-.35f*y-bend+16*rock)/91,downhill/298,seed+710)-.5f)*2;
        const float crack=sq(sat(1-4*spurline));
        const float chute=sq(sat(1-2.65f*fault));
        const float flutes=std::fmax(0.f,1-std::fabs(2*rock-1));
        const float veneer=a.z+.077f*x-.054f*y+157*plates+48*chips+14*rock;
        const float breakage=veneer/141-std::floor(veneer/141);
        const float ledges=crest(breakage-.5f,.43f);
        const float cut=(24*ledges+17*flutes+47*crack+146*chute+26*(w+.5f))*
                        (.6f+.53f*rubble+.23f*chips);
        a.z-=exposed*cut;
    }
    if(s.ridge>0 && s.ridgeZ>0) {
        const float k=1-smooth(0,2060,std::fabs(x-s.ridge+f.offset*.24f));
        const float saddle=std::fmin(3100.f,s.ridgeZ*(.81f+.21f*wall)+rough*.59f);
        a.z=std::fmax(a.z,k*saddle);
    }
    // Occupied craters and the gate are fixed in world space. A short flight
    // can put the gate immediately after the centre crater.
    if(x>cx-3380&&x<cx+6200) {
        for(int i=0;i<3;i++) {
            const float r=i==0 ? 1750.f : i==1 ? 1800.f : 1720.f;
            impact(a,x-craterX(cx,i),y-craterY(s.seed,i),r,480+rough*.5f,44+rough*.24f,
                   i==0 ? 436.f : 553.f,seed+unsigned(i)*17,true,true,chips);
        }
    }
    const float pass=(1-smooth(850,1950,std::fabs(x-ringX(s.dest))))*(1-smooth(1450,2750,lateral));
    a.z=lerp(a.z,82+rough*.86f,pass);
    a.chalk*=1-pass;
    a.ray*=1-pass;
    return a;
}
inline float relief(const Scene& s,float x,float y) {return landform(s,x,y).z;}
inline void shape(Surface& p,const Scene& s,float x,float y) {
    const float k=blend(s,x);
    if(k<=0 || !std::isfinite(y) || std::fabs(y)>1000000.f) return;
    const float z=relief(s,x,y);
    // The original height field is in absolute metres, while the visible
    // surface uses the runway datum. Keep both values in their own units.
    p.ground=lerp(p.ground,z+p.datum,k);
    p.visible=lerp(p.visible,z,k);
    p.cover*=1-k;
}

struct Pigment {float r,g,b,other[3];};
static_assert(sizeof(Pigment)==24);
// Reconstruct the same masks on the colour pass. No shared mutable tile
// state or dependence on sampling order. The stock material adds fog,
// local relief shading and its distance-dependent surface grain.
inline void tint(Pigment& p,const Scene& s,float x,float y,float z) {
    const float k=blend(s,x);
    if(k<=0 || !std::isfinite(y) || !std::isfinite(z) || std::fabs(y)>1000000.f) return;
    const unsigned seed=unsigned(s.seed)*2654435761u+unsigned(s.dayCode);
    const Land a=landform(s,x,y);
    const float chips=noise(x/265,y/226,seed+24);
    const float tilt=noise(x/2410,y/2700,seed+117);
    const float h=(a.z+348*tilt+32*chips+.037f*x-.043f*y)/613;
    const float band=h-std::floor(h);
    const float ledge=line(.08f,.2f,band)*(1-line(.48f,.58f,band));
    const float seam=crest(band-.60f,.159f);
    const float top=smooth(1210,2830,a.z);
    const float salt=sat(1.23f*a.chalk+a.ray*1.48f);
    const float basin=sat(.95f*a.floor+.42f*(1-smooth(200,500,a.z)));
    const float grit=.041f*chips+.084f*tilt;
    float r=.052f+.092f*top+.146f*ledge+.29f*seam+grit*.71f;
    float g=.061f+.085f*top+.014f*ledge+.117f*seam+grit*.77f;
    float b=.081f+.109f*top+.015f*ledge+.047f*seam+grit*.97f;
    r=lerp(r,.009f+grit*.093f,basin);
    g=lerp(g,.045f+grit*.39f,basin);
    b=lerp(b,.079f+grit*.84f,basin);
    p.r=lerp(p.r,lerp(r,.68f+grit,salt),k);
    p.g=lerp(p.g,lerp(g,.59f+grit,salt),k);
    p.b=lerp(p.b,lerp(b,.47f+grit,salt),k);
}
}
