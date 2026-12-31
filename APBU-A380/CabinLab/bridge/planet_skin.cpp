// Authoring tool for the Awake package. Generates an indexed albedo /
// light map from a synthetic solid, without UE assets or external images.
// The in-game mesh is rigged in local coordinates, including the jaw.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
using std::sin;
using std::cos;
using std::sqrt;
constexpr double pi=3.141592653589793, R=1500;
static double sat(double x){return std::clamp(x,0.,1.);}
static double sq(double x){return x*x;}
static double mix(double x,double y,double t){return x+(y-x)*t;}
static double ramp(double a,double b,double x){
    const double u=sat((x-a)/(b-a));
    return u*u*(3-2*u);
}
static double hash(int x,int y,int z,unsigned seed) {
    auto n=unsigned(x)*0x5bd1e995u+unsigned(y)*0x85ebca6bu+unsigned(z)*0x38a1c5a3u+seed;
    n=(n^(n>>16))*0x7feb352du;
    n=(n^(n>>15))*0x846ca68bu;
    return double((n^(n>>16))>>8)*(1./16777216.);
}
static double noise(double x,double y,double z,unsigned s){
    const int a=int(std::floor(x)),b=int(std::floor(y)),c=int(std::floor(z));
    const double u=ramp(0,1,x-a),v=ramp(0,1,y-b),w=ramp(0,1,z-c);
    const auto layer=[&](int k){
        const auto row=[&](int j){return mix(hash(a,j,k,s),hash(a+1,j,k,s),u);};
        return mix(row(b),row(b+1),v);
    };
    return mix(layer(c),layer(c+1),w);
}
#include "arch_skin.hpp"
#include "visitor_skin.hpp"
// Stratify craters by scale, in the volume around the sphere. Sampling
// the unit direction keeps the relief continuous across longitude seams.
static double pits(double x,double y,double z,double span,unsigned s) {
    x/=span;y/=span;z/=span;
    const int i=int(floor(x)),j=int(floor(y)),k=int(floor(z));
    const double r=.104+.212*hash(i,j,k,s);
    const double dx=x-i-.335-.33*hash(i,j,k,s+71);
    const double dy=y-j-.324-.35*hash(i,j,k,s+19);
    const double dz=z-k-.335-.33*hash(i,j,k,s+33);
    const double u=(dx*dx+dy*dy+dz*dz)/(r*r);
    if(u>1)return 0;
    return span*r*(.13*std::max(0.,1-std::abs(u-.635)*3.2)-.27*sat(1-u/.625));
}
struct Asset {
    std::string name;
    double width,crown,arc,grin,drop,curve,eyeY,eyeZ,eyeW,eyeH,brow;
    int seed;
};
struct Texel {
    double elevation,occlusion,tone,tint,glow;
};
// The chart has extra texels around the face. The inverse is monotonic.
static double angle(double u,double gain) {
    const double target=(u*2-1)*pi;
    double a=target;
    for(int n=0;n<9;++n)a-=(a+gain*sin(a)-target)/(1+gain*cos(a));
    return a;
}
static Texel paint(const Asset& p,double x,double y,double z,int i,int j) {
    const bool background=p.name=="parent";
    const bool gas=p.name=="storm"||p.name=="amber"||background;
    const bool blue=p.name=="frost"||p.name=="cobalt";
    const unsigned k=p.seed*3571u;
    const double warp=noise(x*3,y*3,z*3,k+12);
    const double continent=noise(x*5,y*5,z*5,k+22);
    const double b=noise(x*13+warp,y*13+warp,z*13,k+9);
    const double w=noise(x*31+2*b,y*31,z*31,k+4);
    const double m=noise(x*68,y*68+2*b,z*68,k+35);
    const double d=noise(x*143,y*143,z*143,k+19);
    const double chip=hash(i,j,1,k);
    const double shock=pits(x,y,z,1.025,k)+pits(x,y,z,.481,k+7)
                      +pits(x,y,z,.186,k+11)+pits(x,y,z,.073,k+22);
    const double ridges=std::abs(b-.48)+.53*std::abs(w-.52);
    const double rubble=(.006*(b-.5)+.004*(w-.5)+.0025*(m-.5)+.00145*(d-.5)+.00085*(chip-.5));
    const double smoothFace=ramp(.42,.81,x)*ramp(-.9,-.62,z)*(1-ramp(.19,.58,z));
    double elev=rubble*(1+.59*smoothFace)+(gas ? .06 : 1-.93*smoothFace)*shock;
    double tone=.72+.27*continent+.21*(m+chip-1)+.24*(d-.5)+.27*ridges;
    double tint=0,glow=0;
    if(gas){
        // Banded storm cells wrap all the way around. The vortex and finer
        // ammonia streaks are deflected by the larger cloud bands.
        const double storm=std::hypot((y+.66)*3,(z-.385)*8);
        const double vortex=sat(1.14-storm)*ramp(.08,.54,x);
        const double lat=z+(.049*warp+.022*b+.014*w+.005*m+.0018*d)
                           +vortex*.103*sin(9*storm+4*b);
        const double stream=sin(23*lat+1.75*sin(lat*8.2))+.53*sin(57*lat+.68)
                           +.25*sin(150*lat+.9)+.19*sin(371*lat+2*w);
        tint=sat(.34+.37*stream+.09*chip+vortex*.54);
        elev=rubble*.32+shock*.03+.0012*stream;
        tone=1.035+.076*stream+.31*(continent-.5)+.07*(chip-.5)+.115*(m-.5);
    }else if(blue){
        const double seam=1-ramp(.015,.097,std::abs(b+.11*w+.06*m-.51));
        tint=sat(1.17*std::abs(z)-.22+.38*warp+.38*seam-.17*b);
        tone=1.05+.12*(chip-.5)+.55*(continent-.5)+.21*seam+.18*(m-.5);
        elev=.57*elev+.00125*seam;
    }else{
        tint=sat((.582-continent)*2+.34*(.51-b)+.15*warp);
        tone+=.16*(b-.5)+.18*(w-.5);
    }
    double ao=1;
    if(x>0&&!background) {
        const double Y=y*R,Z=z*R;
        const double ar=std::abs(Y)-p.eyeY;
        const double h=(Z-p.eyeZ-p.brow*ar-7*sin(.013*Y))/p.eyeH;
        const double jitter=(m-.5)*.043+(w-.5)*.063+(d-.5)*.031;
        const double orbit=std::hypot(ar/p.eyeW,h*(h<0 ? 1.22 : .94))+jitter;
        const double brow=std::hypot(ar/(p.eyeW*1.28),(h-.54)*.84);
        const double shadow=ramp(.80,1.38,orbit);
        elev-=.023*(1-ramp(.43,1.60,orbit));
        elev+=.013*(1-ramp(.32,1.4,std::abs(brow-1.1)))*sat(h+.43);
        ao*=.004+.996*shadow;
        if(p.name=="ochre")glow=(1-ramp(.52,1.03,orbit))*(.73+.23*chip);
        // Light catches a bridge between sockets, cheekbones, and the lower
        // lip. The cavity itself is a real break between the mesh strips.
        const double t=Y/p.width;
        const double t2=std::min(1.,t*t);
        const double hi=p.crown+p.arc*t2+p.grin*sq(sq(t2))+11*sin(7*t)+7*sin(15*t);
        const double lo=hi-p.drop*std::pow(1-t2,p.curve);
        const double side=std::max(0.,std::abs(Y)-p.width);
        const double mouth=std::hypot(side,std::max({0.,Z-hi,lo-Z}));
        const double lip=mouth+(w-.5)*31+(m-.5)*22;
        const double under=ramp(-8,76,lo-Z);
        const double edge=1-ramp(8,135-60*under,lip);
        const double notch=std::hypot((std::abs(Y)-p.width)/190,(Z-hi-18)/141);
        elev+=.017*(1-ramp(0,146,std::abs(lip-78)))-.026*(1-ramp(.1,1.46,notch));
        ao*=.15+.85*(1-edge);
        ao*=1-.73*(1-ramp(.15,1.33,notch));
        const double jaw=(1-ramp(0,219,std::abs(lo-Z-119)))*sat(1.45-std::abs(t));
        // Light reflected upwards onto the rim, strongest under the smile.
        tone*=1+.45*jaw;
        ao*=1+.75*jaw;
        elev+=.024*jaw;
    }
    return {elev,ao,tone,tint,glow};
}
// Normal from the displaced sphere and a broad, oblique key light. The
// material available in this demo is an unlit texture pass. Keep the key
// locked to the skull instead of sampling a camera or a flight clock.
int main(int argc,char** argv) {
    if(argc==3&&std::string(argv[1])=="--arch")return arch::bake(argv[2]);
    if(argc==3&&std::string(argv[1])=="--visitors")return visitors::bake(argv[2]);
    if(argc!=17)return 2;
    auto num=[&](int i){return std::stod(argv[i]);};
    const int W=std::stoi(argv[1]),H=std::stoi(argv[2]);
    const Asset a={argv[3],num(4),num(5),num(6),num(7),num(8),num(9),num(10),
                   num(11),num(12),num(13),num(14),std::stoi(argv[15])};
    std::vector<unsigned char> data(W*H);
    std::vector<double> phi(W),theta(H);
    for(int i=0;i<W;++i)phi[i]=.5*angle((i+.5)/W,.27);
    for(int j=0;j<H;++j)theta[j]=angle((j+.5)/H,.58);
    std::vector<Texel> row(3*W);
    auto at=[&](int i,int j)->Texel&{return row[(j+3)%3*W+std::clamp(i,0,W-1)];};
    for(int j=-1;j<=H;++j) {
        const double b=theta[(j+H)%H];
        for(int i=0;i<W;++i) {
            const double c=cos(phi[i]);
            at(i,j)=paint(a,c*cos(b),sin(phi[i]),c*sin(b),i,(j+H)%H);
        }
        if(j<1)continue;
        const int l=j-1;
        const double t=theta[l];
        const double ca=cos(t),sa=sin(t);
        for(int i=0;i<W;++i){
            const auto p=at(i,l);
            const double c=cos(phi[i]),s=sin(phi[i]);
            const double dy=(at(i+1,l).elevation-at(i-1,l).elevation)*W*(1+.27*cos(2*phi[i]))/(2*pi);
            const double dz=(at(i,l+1).elevation-at(i,l-1).elevation)*H*(1+.58*ca)/(4*pi*std::max(.09,c));
            const double nx=(c+s*dy)*ca+sa*dz;
            const double ny=s-c*dy;
            const double nz=(c+s*dy)*sa-ca*dz;
            const double sun=(.51*nx+.654*ny+.57*nz)/sqrt(1+dy*dy+dz*dz);
            const double limb=.059*sq(1-std::abs(c*ca))*(1+std::max(0.,s));
            const double fill=.084+.088*std::max(0.,s)+limb+.089*sat(-nz);
            const double shade=(fill+.85*sat(sun+.105))*p.tone*p.occlusion;
            const double jitter=hash(i,l,719,a.seed);
            const int hue=int(std::clamp(p.tint*3+.71*jitter,0.,3.99));
            int value=60*hue+int(std::clamp(59*shade+jitter,0.,59.));
            if(p.glow>.06)value=240+int(15*sat(p.glow*(.92+.18*jitter)));
            data[l*W+i]=static_cast<unsigned char>(value);
        }
    }
    const auto file=std::fopen(argv[16],"wb");
    if(!file)return 3;
    const auto ok=std::fwrite(data.data(),1,data.size(),file)==data.size();
    return (std::fclose(file)==0&&ok)?0:4;
}
