#pragma once
#include "impact_profile.hpp"
#include <atomic>

namespace alien {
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
// Keep the three spawn sockets registered with the native flight event.
inline void socket(Land& a,float dx,float dy,float r,float target,float bed,
                   float lift,unsigned key,float chips) {
    const float d2=dx*dx+dy*dy;
    if(d2>=sq(1.57f*r))return;
    const float d=std::sqrt(d2)/r;
    const float u=dx/(r*(d+.02f)),v=dy/(r*(d+.02f));
    const float dent=noise(4*u,4*v,key)-.5f;
    const float landslip=noise(8*u,8*v,key+37);
    const float radius=d*(1+.037f*dent+.03f*(chips-.5f));
    const float fracture=(.5f-landslip)*.083f+dent*.065f;
    const float rim=crest(radius-1,.105f);
    float z;
    if(radius<1) {
        const float t=radius+fracture*crest(radius-.69f,.31f);
        const float wall=.18f*line(.35f,.65f,t)+.21f*line(.52f,.59f,t)+
                         .26f*line(.70f,.77f,t)+.35f*line(.81f,1,t);
        z=lerp(bed,target,wall);
        z+=lift*line(.73f,1.f,t);
    } else {
        const float r2=radius*radius;
        z=target+lift/(r2*r2);
    }
    const float ejecta=sq(sat(1-(radius-1)*1.24f))*line(.94f,1.09f,radius);
    const float ray=line(.54f,.78f,noise(10*u,10*v,key+14))*ejecta;
    z+=lift*((chips-.5f)*.295f+dent*.43f)*(rim+ejecta*.57f)+lift*.19f*ray;
    const float mask=1-smooth(1.01f,1.50f,radius);
    // Preserve the launch clearance. Where the wall intersects higher
    // ground, continue cutting upward to daylight instead of descending
    // outward to form a second moat. Colour only exposed deposits.
    const float deposited=smooth(0,.09f*r,z-a.z);
    const float outer=std::max(0.f,radius-1);
    z+=std::min(std::max(0.f,a.z-z),r*outer*(2.04f+2.6f*outer));
    a.z=lerp(a.z,z,mask);
    const float lip=rim*(.64f+.36f*chips)*deposited;
    a.chalk=lerp(a.chalk,lip+.36f*crest(radius-.74f,.064f),mask);
    a.floor=lerp(a.floor,1-smooth(.32f,.58f,radius),mask);
    a.ray=lerp(a.ray,ray*deposited,mask);
}

// A point may be requested first by a cockpit instrument or a far tile.
// Compile the local history lazily. An event samples only *earlier* epochs.
// Locations two cells apart cannot overlap even at maximum radius including
// ejecta, so four interleaved, seed-permuted epochs suffice for each field.
enum Epoch {Ancients=0, Basin=4, Satellite=5, Fragments=6, Fines=10, Geology=14, Play=15};
inline Land detail(const Scene& s,float x,float y,int until);
// Adjacent ground, colour and relief passes often walk the same flight
// in different orders. Keep full profiles across workers and retain the
// thread-local front cache for the pixel loop. Only try-lock while copying.
// Recursive builds and contended reads must never wait for another event.
struct SharedProfile {
    std::atomic_flag busy=ATOMIC_FLAG_INIT;
    bool valid=false;
    int seed=0,day=0;
    float dest=0;
    impact::Profile value{};
    bool read(const Scene& s,const impact::Shot& shot,impact::Profile& p) {
        if(busy.test_and_set(std::memory_order_acquire))return false;
        const auto& e=value.shot;
        const bool found=valid&&seed==s.seed&&day==s.dayCode&&dest==s.dest&&
            e.key==shot.key&&e.kind==shot.kind&&e.x==shot.x&&e.y==shot.y&&
            e.r==shot.r&&e.freshness==shot.freshness;
        if(found)p=value;
        busy.clear(std::memory_order_release);
        return found;
    }
    void publish(const Scene& s,const impact::Profile& p) {
        if(busy.test_and_set(std::memory_order_acquire))return;
        seed=s.seed;day=s.dayCode;dest=s.dest;value=p;valid=true;
        busy.clear(std::memory_order_release);
    }
};
// X spans 212 km or more, Y spans the outer 400 m grid. On a longer
// route or another day the full key still has to match. Only seed, day
// and destination influence pre-Play geology (see detail below).
constexpr int youngStart=64*32, basinStart=youngStart+128*64;
inline SharedProfile archive[basinStart+64*6]{};
struct Chronicle {
    struct Slot {bool valid;impact::Profile p;};
    int seed,day;
    float dest;
    Slot slots[32+4+8+64];
#ifdef CABINLAB_COUNT_IMPACTS
    unsigned builds=0;
#endif
    void apply(const Scene& s,int index,int shared,int epoch,const impact::Shot& shot,Land& a,float x,float y) {
        if(seed!=s.seed||day!=s.dayCode||dest!=s.dest) {
            for(auto& item:slots)item.valid=false;
            seed=s.seed;day=s.dayCode;dest=s.dest;
        }
        auto& slot=slots[index];
        auto& p=slot.p;
        if(!slot.valid||p.shot.x!=shot.x||p.shot.y!=shot.y||p.shot.key!=shot.key) {
            // A slot collides only with events of its own epoch, so a
            // recursive request can never replace a profile being built.
            if(!archive[shared].read(s,shot,p)) {
#ifdef CABINLAB_COUNT_IMPACTS
                ++builds;
#endif
                p.build(shot,[&](float px,float py){return detail(s,px,py,epoch).z;});
                archive[shared].publish(s,p);
            }
            slot.valid=true;
        }
        p.apply(a,x,y);
    }
};
inline thread_local Chronicle history{};
inline void field(const Scene& s,Land& a,float x,float y,int until,int first,
                  float cell,float shift,unsigned key) {
    if(until<=first)return;
    const int sx=int(std::floor((x+shift)/cell-.5f)),sy=int(std::floor(y/cell-.5f));
    struct Local {int slot,shared,epoch;impact::Shot shot;};
    Local hits[4];
    int count=0;
    for(int i=sx;i<=sx+1;++i)for(int j=sy;j<=sy+1;++j) {
        const int stage=first+(((i&1)+2*(j&1))^int(key&3));
        if(stage>=until)continue;
        const float age=hash(i,j,key+50);
        if(age<.22f)continue;
        const float r=cell*(.102f+.211f*sq(hash(i,j,key+90)));
        const float cx=(float(i)+.16f+.68f*hash(i,j,key+5))*cell-shift;
        const float cy=(float(j)+.16f+.68f*hash(i,j,key+3))*cell;
        if(sq(x-cx)+sq(y-cy)>=sq(impact::extent*r))continue;
        const int slot=first==Ancients ? 8*(i&3)+(j&7) : 44+16*(i&3)+(j&15);
        const int shared=first==Ancients ? 32*(i&63)+(j&31) : youngStart+64*(i&127)+(j&63);
        const auto kind=first==Ancients ? impact::Ancient : impact::Young;
        int pos=count++;
        while(pos>0&&hits[pos-1].epoch>stage){hits[pos]=hits[pos-1];--pos;}
        hits[pos]={slot,shared,stage,{cx,cy,r,key+unsigned(i)*3+unsigned(j),kind,age}};
    }
    for(int i=0;i<count;++i) {
        const auto& h=hits[i];
        history.apply(s,h.slot,h.shared,h.epoch,h.shot,a,x,y);
    }
}
inline void impacts(const Scene& s,Land& a,float x,float y,int until,unsigned seed,float cx,float wear) {
    field(s,a,x,y,until,Ancients,4150,318,seed+213);
    if(until<=Basin)return;
    const int j=int(std::floor((x-cx-6700)/14200+.5f));
    const float parity=(s.seed&1 ? 1.f : -1.f)*(j&1 ? -1.f : 1.f);
    const float bx=cx+6700+float(j)*14200,by=parity*(1000+620*hash(j,0,seed+21));
    const unsigned key=seed+unsigned(j)*1013;
    auto strike=[&](int index,int stage,const impact::Shot& e){
        if(until>stage&&sq(x-e.x)+sq(y-e.y)<sq(impact::extent*e.r))
            history.apply(s,index,basinStart+6*(j&63)+stage-Basin,stage,e,a,x,y);
    };
    strike(32+(j&1),Basin,{bx,by,1700+510*hash(j,3,seed+43),key+31,impact::Primary,1});
    strike(34+(j&1),Satellite,{bx+1360,-parity*3540,1130,key+50,impact::Companion,.84f});
    if(until<=Satellite)return;
    a.z-=wear*smooth(354,880,a.z);
    const float down=x-bx;
    if(until>Fragments&&down>1100&&down<5000)for(int i=0;i<4;++i) {
        const float k=float(i);
        const float offset=parity*(688+365*k+213*hash(i,j,seed+12));
        strike(36+4*(j&1)+i,Fragments+i,
               {bx+1950+791*k,by+offset,423-44*k,key+unsigned(i)+213,impact::Secondary,.58f});
    }
    field(s,a,x,y,until,Fines,1670,0,seed+79);
}
// Regional bedrock, cut by the same later impacts as the rest of the
// surface. Stagger the banks. The shoulders remain open for a turn near Y=0.
inline void province(Land& a,float x,float y,float dest,float chips,float plates,unsigned seed) {
    const float v=std::fabs(y);
    if(v<=2100 || v>=9200 || x<=8400 || x>=dest-11900)return;
    const float u=x+(y<0 ? 4270.f : 0.f)+820*(plates-.5f)+.23f*v;
    const unsigned key=seed+1433;
    const int n=int(std::floor(u/12400));
    const float along=u-n*12400.f;
    const float weight=smooth(2100,3450,v)*(1-smooth(6950,9200,v))*
        smooth(0,1900,std::min(along,12400-along))*smooth(8400,11300,x)*
        smooth(11900,14500,dest-x);
    if(weight<=0)return;
    const int type=(n+int(seed%3)+(y<0?1:0))%3;
    if(type==0)return; // exposed, faulted plateau
    if(type==1) {
        // An eroded field of polygonal basalt plugs. Only a fraction of
        // each plug survives above the surrounding broken bench.
        const float px=(x+.29f*v+220*plates)/1080,py=(v-.16f*x)/890;
        const int i=int(std::floor(px)),j=int(std::floor(py));
        const float dx=std::fabs(px-i-.5f+.14f*(hash(i,j,key)-.5f));
        const float dy=std::fabs(py-j-.5f+.14f*(hash(i,j,key+23)-.5f));
        const float r=std::max({dx,dy,.705f*(dx+dy)})+.044f*(chips-.5f);
        const float width=.11f+.17f*hash(i,j,key+14);
        const float face=1-smooth(width*.76f,width+.093f,r);
        const float skirt=1-smooth(width,.40f,r);
        const float foot=490+.31f*a.z+205*plates;
        const float high=std::min(3580.f,foot+950+1490*hash(i,j,key+81));
        const float z=lerp(foot+132*skirt,high,.88f*face+.12f*skirt);
        a.z=lerp(a.z,z,weight);
        a.chalk=weight*(.19f*face+.33f*crest(r-width,.026f));
    } else {
        // A pale, drained basin. Old shorelines enclose a dark, cracked
        // centre. Secondary scarps break the rings into uneven arcs.
        const float dx=(along-5900)/4950,dy=(v-3850)/2350;
        const float d=std::sqrt(dx*dx+dy*dy)+.24f*(plates-.5f)+.042f*(chips-.5f);
        const float shore=weight*(1-smooth(.83f,1.17f,d));
        const float z=165+45*chips+98*plates+93*line(.35f,.39f,d)
            +150*line(.55f,.60f,d)+385*line(.73f,.82f,d);
        a.z=lerp(a.z,z,shore);
        a.chalk=shore*(.54f*line(.30f,.48f,d)+.38f*crest(d-.38f,.05f)+.26f*crest(d-.59f,.036f));
        a.floor=lerp(a.floor,1-smooth(.22f,.44f,d),shore);
    }
}
inline Land detail(const Scene& s,float x,float y,int until) {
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
    // The fault walls still wander, but the continuous low trench follows
    // the runway axis. Navigation never asks the pilot to trace the walls.
    const float inner=std::fabs(y);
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
    province(a,x,y,s.dest,chips,plates,seed);
    // Erode the exposed highlands. Two oblique joint systems split the
    // face into layered spurs. A small incised fan breaks up the toes.
    // Weather the old scarps before the younger impacts. New craters
    // remove the old joints. Loose deposits should not inherit them.
    float wear=0;
    if(until>Satellite) {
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
        wear=(24*ledges+17*flutes+47*crack+146*chute+26*(w+.5f))*
             (.6f+.53f*rubble+.23f*chips);
    }
    impacts(s,a,x,y,until,seed,cx,wear);
    if(until!=Play)return a;
    // At either side of the nursery keep both evasive turns flyable. A
    // low speed first departure still has time to climb before the warning.
    const float untrimmed=a.z;
    const float shoulder=smooth(cx-7500,cx-5500,x)*(1-smooth(cx+2500,cx+4250,x))*
                         (1-smooth(2480,3630,lateral));
    a.z=lerp(a.z,std::fmin(a.z,745+rough*1.65f),shoulder);
    const float opening=(1-smooth(7780,9130,x))*(1-smooth(930,2080,lateral));
    a.z=lerp(a.z,std::fmin(a.z,147+.155f*(x-2950)+rough*.47f),opening);
    const float intact=1-smooth(0,80,untrimmed-a.z);
    a.chalk*=intact;a.ray*=intact;
    // The short contracts can put the far rim under the descent path.
    // Let the inner scarps die out towards the runway. Keep the raised
    // rim visible, and leave marked ridges and the native final untouched.
    const float descent=(1-smooth(7540,10500,s.dest-x))*(1-smooth(460,1560,lateral));
    a.z-=.37f*descent*std::fmax(0.f,a.z-278);
    // Tall ejecta and crater rims can still protrude through the early
    // descent transition. Compress only the upper tail towards a continuous
    // 16% approach envelope. Do not flatten ordinary terrain or the Alps.
    const float remaining=s.dest-x;
    if(s.to!=6&&remaining<11700&&lateral<1560) {
        const float knee=.16f*std::max(5740.f,remaining)-350;
        const float excess=std::max(0.f,a.z-knee);
        const float k=(1-smooth(10100,11700,remaining))*(1-smooth(460,1560,lateral));
        a.z-=k*excess*excess/(excess+190);
    }
    if(s.ridge>0 && s.ridgeZ>0) {
        const float k=1-smooth(0,2060,std::fabs(x-s.ridge+f.offset*.24f));
        const float saddle=std::fmin(3100.f,s.ridgeZ*(.81f+.21f*wall)+rough*.59f);
        const float exposed=1-smooth(0,65,k*saddle-a.z);
        a.chalk*=exposed;a.floor*=exposed;a.ray*=exposed;
        a.z=std::fmax(a.z,k*saddle);
    }
    // Occupied craters and the gate are fixed in world space. A short flight
    // can put the gate immediately after the centre crater.
    if(x>cx-3380&&x<cx+6200) {
        for(int i=0;i<3;i++) {
            const float r=i==0 ? 1750.f : i==1 ? 1800.f : 1720.f;
            socket(a,x-craterX(cx,i),y-craterY(s.seed,i),r,480+rough*.5f,44+rough*.24f,
                   i==0 ? 436.f : 553.f,seed+unsigned(i)*17,chips);
        }
    }
    const float pass=(1-smooth(850,1950,std::fabs(x-ringX(s.dest))))*(1-smooth(1450,2750,lateral));
    a.z=lerp(a.z,82+rough*.86f,pass);
    a.chalk*=1-pass;
    a.ray*=1-pass;
    a.floor=lerp(a.floor,.8f,pass);
    return a;
}
inline Land landform(const Scene& s,float x,float y) {return detail(s,x,y,Play);}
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
