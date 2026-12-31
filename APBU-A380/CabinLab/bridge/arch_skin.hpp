// Authored in the same local coordinates as the arch. All six faces of a
// block sample one solid. The weathering, rounded highlights and veins only
// affect its appearance. Nothing protrudes from the collision planes.
#pragma once
namespace arch {
struct Grain {double height,albedo,oxide,vein,split;};
struct Chart {int x,y,w,h;};
constexpr int size=1536;
constexpr Chart faces[]={{0,0,128,128},{128,0,128,128},{256,0,64,128},
                         {320,0,64,128},{0,128,128,64},{128,128,128,64}};

inline Grain sample(double depth,double tangent,double radial,unsigned key) {
    const double a=depth*.66,b=tangent,c=radial;
    const double warp=noise(a*1.62,b*1.4,c*1.85,key+17)-.5;
    const double flake=noise(a*4,b*5+warp,c*7,key+8)-.5;
    const double grain=noise(a*12+flake,b*14,c*16,key+41)-.5;
    const double chip=noise(a*33,b*38,c*36,key+26)-.5;
    // Two systems of cross joints with iron deposits at the weathered lips.
    const double j=std::abs(noise(a*2.1,b*1.8+c*.51+flake*.3,c*.91+warp*.23,key)-.48);
    const double k=std::abs(noise(a*4+c*.78,b*4.3,c*3.3+grain*.31,key+6)-.51);
    const double fissure=sq(1-ramp(.002,.063,j))+.58*sq(1-ramp(0,.085,k));
    const double layer=c+.094*b+.067*a+.26*warp+.096*flake+.031*grain+.014*chip;
    const double vein=std::abs(layer+.64);
    const double twin=std::abs(layer+.43+.053*flake);
    const double stone=sin(18*layer)+.34*sin(60*layer+.6)+.21*sin(106*layer);
    const double split=1-ramp(.02,.103,j);
    const double rough=flake*.036+grain*.017+chip*.008+stone*.005;
    const double glow=(1-ramp(.012,.064,vein))+.4*(1-ramp(.005,.025,twin))+
        .22*(1-ramp(.012,.27,vein))+.45*fissure*(1-ramp(.07,.46,vein));
    const double oxide=.48+.46*warp+.32*stone+.44*grain+.21*chip;
    const double exposure=.95+.25*grain+.24*flake+.27*chip+.09*stone;
    return {rough-.057*fissure-.015*glow,exposure,oxide,glow,split};
}

inline void paint(std::vector<unsigned char>& atlas,int block,int side) {
    const unsigned key=143341u+2707u*block;
    const auto [x,y,w,h]=faces[side];
    const int ox=x+384*(block%4),oy=y+192*(block/4);
    const double angle=block*pi/16;
    // Key and skylight relative to each radial wedge, not to the camera.
    const double light[]={-.713,.43*sin(angle)+.554*cos(angle),
                          -.43*cos(angle)+.554*sin(angle)};
    const double up[]={0.,cos(angle),sin(angle)};
    const int norm=side/2,left=norm==1?0:1,down=norm==2?0:2;
    const double sign=side%2?1.:-1.;
    const double scale[]={.66,1.,1.};
    auto coord=[](int i,int n){return (i-1)*2./(n-3)-1;};
    std::vector<Grain> field(w*h);
    for(int i=0;i<w;++i)for(int j=0;j<h;++j) {
        double p[3];
        p[norm]=sign;p[left]=coord(i,w);p[down]=coord(j,h);
        field[j*w+i]=sample(p[0],p[1],p[2],key);
    }
    for(int j=1;j<h-1;++j)for(int i=1;i<w-1;++i){
        const auto* p=&field[j*w+i];
        const double u=coord(i,w),v=coord(j,h);
        auto lip=[](double t){return std::copysign(ramp(.79,1.,std::abs(t)),t);};
        const double a=lip(u)-(p[1].height-p[-1].height)*(w-3)/4/scale[left];
        const double b=lip(v)-(p[w].height-p[-w].height)*(h-3)/4/scale[down];
        const double unit=1/sqrt(1+a*a+b*b);
        const double incidence=(sign*light[norm]+a*light[left]+b*light[down])*unit;
        const double sky=sat(.49+.5*(sign*up[norm]+a*up[left]+b*up[down])*unit);
        const double chip=hash(i,j,side,key);
        const double crack=ramp(-.048,-.012,p->height)*.44+.56;
        const double luster=std::max(std::abs(lip(u)),std::abs(lip(v)));
        const double diffuse=.24+.163*sky+.535*sat(incidence+.051)+.192*luster;
        const double energy=diffuse*(p->albedo+.28*(chip-.5))*crack;
        int color=p->oxide+.16*chip>.785?1:0;
        if(luster>.57||p->oxide>.98)color=2;
        if(p->vein>.07)color=3;
        const double intensity=energy+p->vein*.47;
        int ix=56*color+int(std::clamp(55*intensity+chip,0.,55.));
        if(p->vein>.46)ix=224+int(31*sat((p->vein-.46)*(.95+.27*chip)-.14*p->split));
        atlas[(oy+j)*size+ox+i]=static_cast<unsigned char>(ix);
    }
    // Pad to the nearest texel. Wrap filtering must not borrow from a
    // different block when a level is rendered close to the gate.
    auto cell=[&](int i,int j)->unsigned char&{return atlas[(oy+j)*size+ox+i];};
    for(int j=1;j<h-1;++j){cell(0,j)=cell(1,j);cell(w-1,j)=cell(w-2,j);}
    for(int i=0;i<w;++i){cell(i,0)=cell(i,1);cell(i,h-1)=cell(i,h-2);}
}
inline int bake(const char* name) {
    std::vector<unsigned char> data(size*size);
    for(int i=0;i<32;++i)for(int f=0;f<6;++f)paint(data,i,f);
    const auto out=std::fopen(name,"wb");
    if(!out)return 3;
    const auto ok=std::fwrite(data.data(),1,data.size(),out)==data.size();
    return std::fclose(out)==0&&ok?0:4;
}
}
