// The flight model and this optional render pass evaluate the same route
// coordinates. The texture has detail normals and no independent altitude.
#pragma once
#include "alien_ground.hpp"
#include <algorithm>
#include <array>
#include <vector>
#include <cstring>

namespace lithic {
using namespace alien;
using Byte=unsigned char;
constexpr int radius=6400, grid=10, texel=4;
// Extra texels across the central escarpments. The outer plateau advances
// at the base survey spacing. Both regions meet on an exact vertex row.
constexpr int dense=3200, halfRows=(radius-dense)/grid+dense*4/grid;
inline float across(int y) {
    int k=y-halfRows;
    const int span=std::abs(k);
    const int extra=std::max(0,span-4*dense/grid);
    const float offset=float(span+3*extra)*(grid*.25f);
    return radius+(k<0?-offset:offset);
}
constexpr int rows=radius*2/grid;
struct Point {float x,y,z;};
struct Batch {
    bool translucent=false;
    std::vector<Point> vertices;
    std::vector<std::uint32_t> indices;
};
struct Atlas {
    int left,right;
    std::vector<Batch> pieces;
    std::vector<Byte> pixels;
    int width() const {return (right-left)/texel+1;}
    int height() const {return 2*halfRows+1;}
};

// Retain the regular 80 m borders of the existing display chunks. Adjacent
// pieces share the same 10 m samples, including on the walls of the rift.
struct Survey {
    static constexpr int pad=4;
    Scene s;
    int left,right,nx,stride;
    std::vector<Land> h;
    Survey(Scene scene,int a,int b):s(scene),left(a),right(b),nx((b-a)/grid),
        stride(nx+1+2*pad),h(stride*(rows+1+pad*2)) {
        for(int y=-pad;y<=rows+pad;++y)for(int x=-pad;x<=nx+pad;++x)
            h[id(x,y)]=landform(s,float(a+x*grid),float(y*grid-radius));
    }
    int id(int x,int y) const {return (y+pad)*stride+x+pad;}
    const Land& at(int x,int y)const{return h[id(x,y)];}
    float z(int x,int y)const {return at(x,y).z;}
    float boundary(int x,int y)const {
        if(y!=0&&y!=rows)return z(x,y);
        const int u=left+x*grid,a=u/400*400;
        const float v=float(y*grid-radius);
        return lerp(relief(s,float(a),v),relief(s,float(a+400),v),float(u-a)/400);
    }
    float edge(int x,int y)const {
        if((x==0||x==nx)&&(y%8))return lerp(boundary(x,y/8*8),boundary(x,y/8*8+8),float(y%8)*.125f);
        return boundary(x,y);
    }
};

// Propagate a split to both triangles sharing its edge, then back up the
// binary triangle tree. Flat areas cost two triangles per original cell.
// Narrow notches and steps can refine to 10 m without T junctions.
class Mesh {
    const Survey& g;
    std::vector<Byte> split;
    std::vector<int> ids;
    struct XY {int x,y;};
    bool marked(int x,int y) const {return split[g.id(x,y)]!=0;}
    bool error(int x,int y,int u,int v) const {
        const float z1=g.edge(x-u,y-v),z2=g.edge(x+u,y+v);
        const float finer=(std::max(std::abs(u),std::abs(v))==1)?2.12f:1.f;
        const float allowed=(6.4f+std::min(10.f,.066f*std::fabs(z1-z2)))*
            (1+2.35f*smooth(2950,4750,float(std::abs(y*grid-radius))))*finer;
        const float height=g.edge(x,y);
        const float flat=lerp(.37f,1.f,smooth(320,770,height));
        return std::fabs(height-.5f*(z1+z2))>allowed*flat;
    }
    void mark() {
        const int width=g.nx;
        for(int d=1;d<=4;d*=2) {
            const int a=d/2;
            for(int y=0;y<=rows;y+=d)for(int x=y%(2*d)?0:d;x<=width;x+=2*d) {
                const int dx=x%(2*d)?d:0;
                bool cut=error(x,y,dx,d-dx);
                if(a)for(int i:{-a,a})for(int j:{-a,a})
                    if(marked(x+i,y+j))cut=true;
                split[g.id(x,y)]=Byte(cut);
            }
            for(int y=d;y<rows;y+=2*d)for(int x=d;x<width;x+=2*d) {
                const bool reverse=d<4&&(((x/(2*d))^(y/(2*d)))&1);
                split[g.id(x,y)]=Byte(error(x,y,d,reverse?-d:d)||
                  marked(x-d,y)||marked(x+d,y)||marked(x,y-d)||marked(x,y+d));
            }
        }
    }
    int index(Batch& b,XY p) {
        int& v=ids[g.id(p.x,p.y)];
        if(v<0) {
            v=int(b.vertices.size());
            b.vertices.push_back({float(g.left+p.x*grid),float(p.y*grid-radius),g.edge(p.x,p.y)-.15f});
        }
        return v;
    }
    void tri(Batch& b,XY p,XY q,XY top) {
        if(!((p.x+q.x)%2||(p.y+q.y)%2)) {
            const XY m={(p.x+q.x)/2,(p.y+q.y)/2};
            if(marked(m.x,m.y)) {
                tri(b,top,p,m);
                tri(b,q,top,m);
                return;
            }
        }
        for(auto v:{p,q,top}) b.indices.push_back(index(b,v));
    }
public:
    Mesh(const Survey& field,Atlas& result):g(field),split(g.h.size()),ids(g.h.size(),-1) {
        mark();
        for(int y=0;y<rows;y+=8) {
            if(result.pieces.empty()||result.pieces.back().vertices.size()>=1500) {
                result.pieces.emplace_back();
                std::fill_n(ids.begin()+g.id(0,y),g.nx+1,-1);
            }
            Batch& b=result.pieces.back();
            for(int x=0;x<g.nx;x+=8) {
                const XY p{x,y},q{x+8,y+8};
                tri(b,p,q,{x+8,y});
                tri(b,q,p,{x,y+8});
            }
        }
    }
};

// A low sun skims the blocks. Sample long cast shadows and sky exposure on
// a separate route-aligned grid, including the neighbouring tile. No scan
// depends on which tile was requested first.
struct Light {float sun,sky,curvature;};
struct Horizon {
    static constexpr int step=40, margin=120, bottom=-radius/step, top=radius/step;
    int w;
    std::vector<Light> table;
    Horizon(const Survey& g):w((g.right-g.left)/step+3),table(w*(top-bottom+3)) {
        const int stride=w+margin+margin;
        std::vector<float> field(stride*(top-bottom+3+margin*2));
        auto at=[&](int x,int y)->float& {
            return field[(y-bottom+margin+1)*stride+x+margin+1];
        };
        for(int y=bottom-1-margin;y<=top+1+margin;y++)
            for(int x=-1-margin;x<=w-2+margin;x++){
                const int i=x*4,j=y*4+rows/2;
                at(x,y)=i>=0&&i<=g.nx&&j>=0&&j<=rows ? g.z(i,j)
                    : relief(g.s,float(g.left+x*step),float(y*step));
            }
        for(int y=bottom-1;y<=top+1;y++)for(int x=-1;x<=w-2;x++){
            const float h=at(x,y);
            float direct=1,open=0,bend=0;
            for(int d=1;d<margin;d+=1+d/9) {
                const int q=(d*3+2)/5;
                const float gap=(h+float(31*d)-at(x-d,y-q))/(48+float(d)*2.5f);
                direct=std::min(direct,smooth(-1,1,gap));
                if(direct<=0)break;
            }
            for(int i:{0,1,-1})for(int j:{0,1,-1})if(i||j) {
                float cap=0;
                for(int t:{1,3,7,16,35}) {
                    const float slope=(at(x+i*t,y+j*t)-h)/float(t*step);
                    cap=std::max(cap,slope);
                    if(t<=7)bend-=std::clamp(slope,-1.4f,1.4f);
                }
                open+=1/(1+cap*(i&&j?.56f:.8f));
            }
            table[(y-bottom+1)*w+x+1]={direct,open*.125f,std::clamp(bend*.046f,-.31f,.32f)};
        }
    }
    Light sample(int x,float y)const {
        const float u=float(x)*(1.f/step)+1,v=float(y)*(1.f/step)+1;
        const int i=int(u),j=int(v);
        const float a=u-float(i),b=v-float(j);
        const Light* p=&table[j*w+i];
        auto interp=[=](float Light::*k) {
            return lerp(lerp(p[0].*k,p[1].*k,a),lerp(p[w].*k,p[w+1].*k,a),b);
        };
        return {interp(&Light::sun),interp(&Light::sky),interp(&Light::curvature)};
    }
};
inline float fract(float v){return v-std::floor(v);}
inline float ridge(float v){return 1-std::fabs(2*v-1);}
inline float ridged(float u,float v,unsigned s,float p,float q) {
    const float a=noise((u+v*.43f+84*p)/118,(v-u*.43f+131*q)/280,s+24);
    const float b=noise((u+v*.21f+32*p)/48,(v-u*.21f)/102,s+29);
    return sq(ridge(a))*.72f+sq(ridge(b))*.54f;
}
// Small-scale regolith only affects the normal, not the flight surface.
inline float pocks(float x,float y,unsigned s,float rough) {
    const float u=(x+y*.51f)/153,v=(y-x*.51f)/153;
    const int i=int(std::floor(u)),j=int(std::floor(v));
    if(hash(i,j,s)<.595f)return 0;
    const float a=fract(u)-.34f-.32f*hash(i,j,s+1);
    const float b=fract(v)-.34f-.32f*hash(i,j,s+2);
    const float r=.074f+.16f*sq(hash(i,j,s+3));
    const float dist=std::sqrt(a*a+b*b)/r+.09f*(rough-.5f);
    return r*(14*crest(dist-1,.33f)-27*(1-smooth(.21f,.98f,dist)));
}
struct Grain {
    float z,height,cap,basin,band,chip,dust;
};
inline Grain grain(const Survey& g,int x,float y,unsigned s) {
    const int i=x>=0?x/grid:-1,j=y>=0?int(y/grid):-1;
    const float a=float(x-i*grid)/grid,b=float(y-j*grid)/grid;
    const auto& ll=g.at(i,j);const auto& lr=g.at(i+1,j);
    const auto& ul=g.at(i,j+1);const auto& ur=g.at(i+1,j+1);
    auto interp=[&](float Land::*f) {
        return lerp(lerp(ll.*f,lr.*f,a),lerp(ul.*f,ur.*f,a),b);
    };
    const float z=interp(&Land::z);
    const float u=float(x+g.left),v=float(y-radius);
    const float ox=u+.37f*v,oy=v-.37f*u;
    const float slow=noise(ox/1230,oy/890,s);
    const float flake=noise((u+.18f*v)/156,v/213,s+3);
    const float rock=.49f*noise(ox/53,oy/68,s+5)+.51f*noise((ox+z*.23f)/49,(oy-z*.78f)/42,s+613);
    const float chip=.7f*noise((u-v*.15f)/21,(v+u*.15f-z*.85f)/17,s+8)+.3f*noise((v-.3f*u)/10,z/13,s+181);
    const float speck=hash(int(u/texel),int(v*2+.5f),s);
    const float grit=(speck-.5f)*.63f+(chip-.5f)*.94f+(rock-.5f)*.83f;
    const float ledge=z+slow*292+.045f*u-.062f*v+flake*31+8*rock+4*chip;
    const float silt=noise(ledge/146,flake*.18f+u/4463,s+62);
    const float fine=noise(ledge/44,slow+.001f*oy,s+63);
    const float chalk=crest(fract(ledge/391+.17f*slow)-.33f,.036f);
    const float band=(silt-.5f)*.79f+(fine-.5f)*.45f+chalk*.54f+.48f;
    const float wind=ridged(u,v,s,flake,slow);
    const float basin=sat(interp(&Land::floor)+.51f*(1-smooth(160,488,z)));
    const float cap=sat(interp(&Land::chalk)+interp(&Land::ray)*1.7f);
    const float dust=sat(.39f*slow+.39f*flake+.26f*rock+.23f*grit-.39f*crest(wind-.75f,.18f));
    const float reliefScale=.31f+.75f*wind+.54f*rock+1.34f*cap;
    float rough=(.44f*speck+1.24f*chip+2.1f*ridge(rock)-1.6f)*reliefScale+1.6f*wind+1.16f*band;
    rough*=1-.6f*basin;
    // Dust-scale pits belong to accumulated fines. Suppress their rims
    // on bare scarps, even if the downslope side touches a flat shelf.
    const float dx=lerp(lr.z-ll.z,ur.z-ul.z,b)/grid;
    const float dy=lerp(ul.z-ll.z,ur.z-lr.z,a)/grid;
    const float blanket=1-smooth(.0324f,.3025f,dx*dx+dy*dy);
    rough+=pocks(u,v,s+56,chip)*(1-.65f*cap)*blanket;
    return {z,z+rough,cap,basin,band,grit,dust};
}

// The optional surface uses a single UV chart per section. A one-pixel
// guard at each end is sampled at pixel centres, never across wraparound.
inline void paint(const Survey& g,Atlas& t,int first,int last) {
    const unsigned salt=unsigned(g.s.seed)*2654435761u+unsigned(g.s.dayCode)+824u;
    const Horizon light(g);
    const int w=t.width(),h=t.height();
    t.pixels.resize(size_t(w)*h*4);
    std::vector<Grain> scan((w+2)*3);
    auto row=[&](int y){return &scan[((y+3)%3)*(w+2)+1];};
    for(int y=-1;y<=h;y++) {
        auto dest=row(y);
        for(int x=-1;x<=w;++x) dest[x]=grain(g,x*texel,across(y),salt);
        if(y<1)continue;
        auto mid=row(y-1);
        const float sy=across(y-1),dd=across(y)-across(y-2);
        const float plateau=smooth(3580,6400,std::fabs(sy-radius));
        for(int x=0;x<w;x++) {
            const Grain& p=mid[x];
            const auto& l=mid[x-1];const auto& r=mid[x+1];
            const auto& d=row(y-2)[x];const auto& u=dest[x];
            const float dx=(r.z-l.z)/(2*texel),dy=(u.z-d.z)/dd;
            const float slope=std::sqrt(dx*dx+dy*dy);
            const float steep=smooth(.25f,1.72f,slope);
            const float scale=1+std::min(slope,10.f)*.54f;
            const float a=dx+scale*((r.height-l.height)/(2*texel)-dx);
            const float b=dy+scale*((u.height-d.height)/dd-dy);
            const float nz=1/std::sqrt(1+a*a+b*b);
            const float facing=sat((a+.6f*b+.775f)*.7143f*nz);
            const auto sky=light.sample(x*texel,sy);
            const float crease=std::clamp((l.height+r.height+d.height+u.height-4*p.height)
                                            *nz/(4*texel),-.52f,.86f);
            const float ao=1-crease*.67f;
            const float high=smooth(1200,2730,p.z);
            const float iron=sat(.42f+.48f*(p.band-.46f)+.97f*(p.dust-.5f)+.19f*steep-.16f*high);
            const float lightRock=sat(.84f*p.cap+.6f*smooth(.71f,.97f,p.dust)+.2f*high);
            const float strata=(p.band-.45f)*(.078f+.28f*steep);
            const float albedo=std::clamp(1+strata+.182f*p.chip+.18f*(p.dust-.5f),.72f,1.34f);
            float red=lerp(104,166,iron),green=lerp(109,121,iron),blue=lerp(105,82,iron);
            const float fines=p.basin*(1-.65f*steep);
            red=lerp(red,76,fines);green=lerp(green,89,fines);blue=lerp(blue,95,fines);
            red=lerp(red,192,lightRock);green=lerp(green,169,lightRock);blue=lerp(blue,139,lightRock);
            const float sun=sky.sun*(.62f*std::sqrt(facing)+.31f*facing);
            // Skylight still describes the cut faces inside long cast
            // shadows. Curvature comes from the same local horizon survey.
            const float side=sat((.8f-.53f*a-.79f*b)*.85f*nz);
            const float bounce=(1-sky.sun)*(.118f+.54f*side)*sky.sky;
            const float diffuse=((.31f+.47f*sky.sky)*(.6f+.4f*nz)*(.73f+.27f*facing)
                +bounce)*(1+.87f*sky.curvature);
            auto display=[&](float value,float warmth,float tint,float haze){
                const float f=value*albedo*(sun*warmth+diffuse*tint)*(.43f+.57f*ao);
                return Byte(std::clamp(.59f*f+haze,32.f,243.f));
            };
            auto px=&t.pixels[(size_t(h-y)*w+x)*4];
            px[2]=display(red,1.05f,.89f,46);
            px[1]=display(green,1.01f,1.0f,48);
            px[0]=display(blue,.95f,1.05f,50);
            // The stock far mesh already receives atmospheric scatter. Let
            // the exposed rock and the painted distant shoulders meet in haze.
            const int rx=g.left+x*texel;
            const float mist=plateau*.68f;
            const float value=high*15+lightRock*13-p.basin*17;
            px[2]=Byte(lerp(float(px[2]),142+value,mist));
            px[1]=Byte(lerp(float(px[1]),104+value,mist));
            px[0]=Byte(lerp(float(px[0]),114+value,mist));
            float alpha=1;
            // Fade only in the game's mixed terrain bands. A short leg
            // can put the ring beyond the last complete custom strip.
            if(rx<first||rx>last) {
                alpha=smooth(.065f,.995f,blend(g.s,float(rx)));
                alpha*=1-smooth(3980,4930,std::fabs(sy-radius));
            }
            px[3]=Byte(255*alpha+.5f);
        }
    }
}
inline Atlas bake(const Scene& s,int left,int right,int first=0,int last=500000) {
    const Survey map(s,left,right);
    Atlas t{left,right,{},{}};
    Mesh build(map,t);
    paint(map,t,first,last);
    return t;
}
}
