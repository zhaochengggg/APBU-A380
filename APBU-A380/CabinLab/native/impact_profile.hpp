// A crater is one event in the history of the local surface. All lengths
// outside this file are in metres. The solver works in units of one radius.
// It is a terrain approximation, not a shock or material strength solver.
#pragma once
#include "terrain_math.hpp"
#include <algorithm>
#include <array>

namespace alien::impact {
enum Kind {Ancient,Primary,Companion,Secondary,Young};
struct Shot {
    float x,y,r;
    unsigned key;
    Kind kind;
    float freshness;
    bool complex()const{return kind==Primary||kind==Companion;}
};

// Use a small local DEM for the mass budget, slope and collapse. The
// excavated surface itself is evaluated continuously, even on very small
// craters. No bilinear interpolation of the underlying mountains.
constexpr int cells=8, edge=14, dim=2*edge+1, area=dim*dim;
constexpr float step=1.f/cells, extent=edge*step;
static_assert(extent*.313f<.66f); // scattered events only need 2x2 neighbours
using Field=std::array<float,area>;
inline int cell(int i,int j){return (j+edge)*dim+i+edge;}
struct Change {
    float dig,deposit,wall,floor,ray,talus;
};
struct Profile {
    Shot shot;
    float reference,bed,lift;
    float gx,gy,gradient,broken;
    float retained;
    float strikeX,strikeY;
    // Signed settling in fractions of a radius. Fixed storage also allows
    // use by the original parallel ground samplers without a shared lock.
    std::array<std::int16_t,area> settled;

    // Store the obstruction of the pre-impact shoulder in fixed-point.
    // Radial averaging covers the rim foot and the adjoining apron.
    static constexpr int width=2*cells+1;
    std::array<std::uint8_t,width*width> rim;
    void survey(const Field& old) {
        const float slope=std::min(shot.complex()?.092f:.21f,gradient*(shot.complex()?.155f:.59f));
        for(int j=-cells;j<=cells;++j)for(int i=-cells;i<=cells;++i){
            const float x=float(i),y=float(j),inv=1/std::sqrt(std::max(1.f,x*x+y*y));
            const float u=x*inv,v=y*inv;
            auto sample=[&](float d){
                const float a=d*u,b=d*v;
                const int l=int(std::floor(a)),t=int(std::floor(b));
                const float* p=&old[cell(l,t)];
                return lerp(lerp(p[0],p[1],a-l),lerp(p[dim],p[dim+1],a-l),b-t);
            };
            const float previous=.23f*sample(6.6f)+.51f*sample(8)+.26f*sample(9.3f);
            const float delta=previous-reference-slope*(u*gx+v*gy);
            rim[(j+cells)*width+i+cells]=std::uint8_t(.5f+255*smooth(.03f,.29f,delta));
        }
    }
    float shoulder(float x,float y,float r)const{
        const float scale=cells/std::max(.001f,r);
        const float u=x*scale+cells,v=y*scale+cells;
        const int i=std::clamp(int(u),0,width-2),j=std::clamp(int(v),0,width-2);
        const auto* p=&rim[j*width+i];
        const float a=sat(u-i),b=sat(v-j);
        return lerp(lerp(p[0],p[1],a),lerp(p[width],p[width+1],a),b)/255;
    }

    void fit(const Field& dem) {
        // Fit one regional plane to pre-impact samples. A narrow pinnacle
        // or an isolated notch must not be copied into the bowl or the rim.
        float sum=0,weight=0,xx=0,xz=0,yz=0,ring=0,count=0;
        for(int j=-10;j<=10;++j)for(int i=-10;i<=10;++i) {
            const float x=i*step,y=j*step,d2=x*x+y*y;
            const float z=dem[cell(i,j)];
            if(d2>.60f&&d2<1.46f){ring+=z;count+=1;}
            const float w=sat(1-d2/.81f);
            sum+=w*z;weight+=w;
            xx+=x*x*w;xz+=x*z*w;yz+=y*z*w;
        }
        const float mean=sum/weight;
        // A second pass limits the influence of outlying walls without
        // removing the slope of a genuinely inclined plane.
        sum=0;weight=0;
        const float ax=xz/xx,ay=yz/xx;
        float rms=0;
        for(int j=-7;j<=7;++j)for(int i=-7;i<=7;++i) {
            const float x=i*step,y=j*step,w=sat(1-(x*x+y*y)/.81f);
            const float delta=dem[cell(i,j)]-(mean+ax*x+ay*y);
            sum+=w*std::clamp(delta,-.26f,.26f);
            rms+=w*std::min(1.f,delta*delta);weight+=w;
        }
        const float level=mean+sum/weight;
        const float grade=std::sqrt(ax*ax+ay*ay);
        gradient=grade;
        gx=ax/std::max(.001f,grade);gy=ay/std::max(.001f,grade);
        broken=smooth(.09f,.69f,grade+1.65f*std::sqrt(rms/weight));
        const float limit=std::min(.055f,19.f/shot.r);
        if(shot.complex()){
            // The game's large, compressed landmarks cut through the rift.
            // Their floor cannot fill or seal the route over a valley.
            const bool main=shot.kind==Primary;
            const float strike=6.2831853f*hash(0,1,shot.key+103);
            strikeX=std::cos(strike);strikeY=std::sin(strike);
            reference=std::clamp(.56f*level+.44f*(ring/count),
                                  main?.34f:.49f,main?.49f:1.48f);
            bed=std::max(.049f,reference-(main?.405f:.55f));
            lift=main?.217f:.202f;
        }else{
            reference=std::max(limit,std::min(level,dem[cell(0,0)]+.069f));
            const float depth=(.303f+.096f*shot.freshness)*(1-.142f*broken);
            bed=std::max(limit,reference-depth);
            lift=(.077f+.048f*shot.freshness)*(1-.20f*broken);
        }
    }

    Change form(float x,float y,float previous)const {
        const float q=x*x+y*y;
        if(q>=extent*extent)return {};
        const float r=std::sqrt(q),up=x*gx+y*gy;
        const float side=up/(r+.075f);
        const bool large=shot.complex();
        const unsigned k=shot.key;
        const float rock=noise(x*7,y*7,k+71)-.5f;
        const float fragment=noise(x*16+y*8.5f,y*16-x*8.5f,k+12)-.5f;
        const float a=x/(r+.09f),b=y/(r+.09f);
        const float along=noise(a*3.1f,b*3.1f,k+2)-.5f;
        const float warp=(.042f*rock+.062f*along+.018f*fragment)*smooth(.18f,.8f,r);
        // Separate the elongated excavation from the shift of the lowest
        // point. The pre-impact grade tips the whole section only in part.
        const float stretch=large?.044f:.129f;
        const float d=std::sqrt(std::max(0.f,q-stretch*broken*up*up))*(1+warp);
        const float tilt=std::min(large?.092f:.21f,gradient*(large?.155f:.59f));
        const float plane=tilt*up;
        // Project each direction into the pre-impact survey. A valley floor
        // can have TWO uphill walls. Neither may grow a bright ejecta lip.
        const float bluff=shoulder(x,y,r);
        const float upslope=broken*sat(.10f+side);
        const float slump=sat(bluff+.69f*upslope);
        const float depth=reference-bed;
        const float eject=lift*(1-.91f*slump)*(1-.23f*side*broken);
        const float rays=smooth(.53f,.9f,noise(12*a,12*b,k+29));
        const float rubble=1+.37f*rock+.19f*fragment+.24f*rays;
        float cut,bench=0,rebound=0;
        if(large) {
            // Concentric faults follow displaced blocks. Narrow spurs and
            // chutes run down the steps, not through the flat central floor.
            const float block=noise(9*a,9*b,k+17)-.5f;
            const float channel=noise(11*a+5*x+.93f*fragment,11*b+4*y+.8f*rock,k+49);
            const float gullies=sq(crest(channel-.5f,.26f))*smooth(-.46f,.4f,rock-.26f*block);
            const float slip=along*.087f+rock*.077f+fragment*.032f+block*.082f;
            const float t=d+slip*crest(d-.69f,.41f);
            const float ledge=.16f*line(.32f,.71f,t)+.21f*smooth(.465f,.539f,t)
                +.27f*smooth(.65f,.725f,t)+.36f*line(.787f,1.f,t);
            const float riser=smooth(.39f,.83f,d);
            const float floorBreak=.012f*rock+.005f*fragment;
            cut=bed+depth*ledge+eject*line(.76f,1.f,t)*rubble+
                plane*(.1f+.90f*riser)+floorBreak*(1+3.7f*riser);
            cut-=smooth(.33f,.57f,d)*(.013f*gullies+.012f*sq(1-channel));
            bench=crest(t-.697f,.067f)*.32f;
            if(d<.42f){
                // Fractured, asymmetric central uplift on multiple axes.
                const float u=x+.047f+.036f*fragment,v=y-.051f+.035f*rock;
                const float rx=strikeX*x-strikeY*y,ry=strikeY*x+strikeX*y;
                const float ridge=noise(rx*22+ry*5,ry*19-rx*7,k+41)-.5f;
                const float peak1=std::sqrt(sq(.94f*u+.38f*v)+sq(1.42f*v-.43f*u));
                const float peak2=std::sqrt(.95f*sq(rx-.108f)+1.41f*sq(ry+.043f));
                const float peak3=std::sqrt(sq(rx+.129f)*1.43f+sq(ry+.095f)*.82f);
                const float foot=std::max({0.f,1-peak1/.293f,.79f-peak2/.244f,.71f-peak3/.227f});
                const float knoll=smooth(0,.126f,foot)*(1-smooth(.365f,.42f,d));
                rebound=std::max(0.f,.406f*foot+.079f*rock+.071f*fragment
                                      +.045f*ridge-.044f*sq(crest(ridge,.21f)))*knoll;
                cut+=rebound;
            }
        }else{
            const float lip=std::min(1.f,d);
            const float valley=broken*.036f*up*crest(d-.38f,.57f);
            cut=bed+depth*lip*lip+plane+valley+eject*rubble*smooth(.73f,1.f,lip)
                 +(.006f*rock+.004f*fragment)*(1+lip);
        }
        // The excavation meets an uphill slope above the apparent rim.
        // Increasing the wall gradient beyond that point limits scarp
        // retreat even where a little crater lands against a giant wall.
        const float extra=std::max(0.f,d-1);
        cut+=extra*((large?1.46f:.86f)+.24f*slump+extra*(large?6.5f:6.1f));
        cut=std::max(std::min(.042f,12.f/shot.r),cut);
        const float reach=1-smooth(1.08f,extent,r);
        const float loss=std::max(0.f,previous-cut)*reach;
        const float apron=1+extra;
        const float blanket=1/(apron*apron*apron);
        // A shelf can support only a finite wedge. The toe thins even if
        // there is a deep chasm underneath, so it cannot bridge the gap.
        const float support=large ? .54f : .151f;
        const float cap=reference+plane+eject*rubble*blanket;
        const float wedge=lerp(large?.67f:.34f,1,smooth(.61f,1,d))*blanket;
        const float supply=(support*wedge*lerp(1,(1-slump)*rubble,smooth(.38f,.89f,d))+rebound)*reach;
        const float goal=lerp(cut,std::min(cut,cap),smooth(1.f,1.08f,d));
        const float fill=std::max(0.f,std::min(goal-previous,supply));
        const float ring=crest(d-1,.091f)*(1-slump);
        const float ray=rays*smooth(.94f,1.06f,d)*reach;
        const float fines=(1-smooth(.36f,.79f,d))*(1-smooth(.035f,.22f,rebound));
        // Fallback from a cut wall. The debris is paid for by excavation
        // of this sector, then joins the same downslope transport as ejecta.
        // Its toe follows the weakened flank instead of the nominal circle.
        float talus=0;
        if(!large&&slump>0&&loss>0&&d>.17f&&d<1.14f) {
            const float lobe=noise(5.1f*a+.67f*rock,5.1f*b+.5f*d,k+118);
            const float scree=noise(16*a+3*x+rock,16*b+3*y+fragment,k+67);
            const float run=.33f+.35f*lobe-.11f*slump+.082f*scree;
            const float foot=smooth(std::max(.17f,run-.061f),run+.185f,d)*(1-smooth(.72f,1.14f,d));
            const float apronHeight=(.016f+.058f*lobe+.028f*scree+.018f*fragment)*foot*slump;
            talus=std::min(loss*.46f,apronHeight);
        }
        return {loss-talus,fill,ring+bench,fines,ray,talus};
    }

    // Move loose debris between neighbouring cells. Each transfer is
    // debited and credited once. An old, untouched cliff outside the
    // disturbed region does not spontaneously collapse. This low-resolution
    // pass contributes only a smooth correction to the analytic excavation.
    void relax(const Field& before,const Field& raw) {
        Field h=raw,mobile{},flow{};
        for(int j=-edge+1;j<edge;++j)for(int i=-edge+1;i<edge;++i){
            const int p=cell(i,j);
            const float d=std::sqrt(float(i*i+j*j))*step;
            const float loosen=smooth(.001f,.084f,std::fabs(h[p]-before[p]));
            mobile[p]=(1-smooth(1.28f,extent,d))*std::max(loosen,1-smooth(.84f,1.23f,d));
        }
        // Eight directions avoid an axial bias. The slope threshold describes
        // loose material in this game's vertically exaggerated terrain.
        for(int it=0;it<9;++it) {
            flow.fill(0.f);
            for(int j=-edge+1;j<edge;++j)for(int i=-edge+1;i<edge;++i){
                const int p=cell(i,j);
                if(mobile[p]<=0)continue;
                for(int off:{1,dim-1,dim,dim+1}){
                    const int q=p+off;
                    const float weight=std::min(mobile[p],mobile[q]);
                    if(weight<=0)continue;
                    const bool diagonal=off==dim-1||off==dim+1;
                    const float drop=h[p]-h[q];
                    const float existing=std::fabs(before[p]-before[q]);
                    const float limit=step*(diagonal?1.41421356f:1.f)*(shot.complex()?1.04f:.67f);
                    const float unstable=std::fabs(drop)-std::max(limit,.54f*existing);
                    if(unstable<=0)continue;
                    const float transfer=std::min(.012f,unstable*.098f)*weight*(diagonal?.5f:1.f);
                    const float dz=std::copysign(transfer,drop);
                    flow[p]-=dz;flow[q]+=dz;
                }
            }
            for(int p=0;p<area;++p)h[p]+=flow[p];
        }
        for(int p=0;p<area;++p)
            settled[p]=std::int16_t(std::round(std::clamp(h[p]-raw[p],-.49f,.49f)*64000.f));
    }
    template<class Height>
    void build(const Shot& event,const Height& surface) {
        shot=event;
        Field old{},dig{},pile{},raw{};
        for(int j=-edge+1;j<edge;++j)for(int i=-edge+1;i<edge;++i){
            if(i*i+j*j>=edge*edge)continue;
            old[cell(i,j)]=surface(shot.x+shot.r*i*step,shot.y+shot.r*j*step)/shot.r;
        }
        fit(old);survey(old);
        float removed=0,wanted=0;
        for(int j=-edge+1;j<edge;++j)for(int i=-edge+1;i<edge;++i){
            if(i*i+j*j>=edge*edge)continue;
            const int p=cell(i,j);
            const Change c=form(i*step,j*step,old[p]);
            dig[p]=c.dig;pile[p]=c.deposit;
            removed+=c.dig;wanted+=c.deposit;
        }
        // Do not create a complete ridge across a void. Unretained ejecta
        // are outside the local model. The budget is integrated on this DEM.
        retained=std::min(1.f,(shot.complex()?.95f:.72f)*removed/std::max(.0001f,wanted));
        for(int p=0;p<area;++p)raw[p]=old[p]-dig[p]+retained*pile[p];
        relax(old,raw);
    }
    float settling(float x,float y)const {
        const float u=x*cells+edge,v=y*cells+edge;
        const int i=std::clamp(int(u),0,dim-2),j=std::clamp(int(v),0,dim-2);
        const auto* p=&settled[j*dim+i];
        const float a=sat(u-i),b=sat(v-j);
        return lerp(lerp(float(p[0]),float(p[1]),a),lerp(float(p[dim]),float(p[dim+1]),a),b)/64000.f;
    }
    void apply(Land& a,float x,float y)const {
        const float u=(x-shot.x)/shot.r,v=(y-shot.y)/shot.r;
        if(u*u+v*v>=extent*extent)return;
        const auto c=form(u,v,a.z/shot.r);
        const float fill=c.deposit*retained;
        const float change=fill-c.dig+settling(u,v)*(1-smooth(1.51f,extent,std::sqrt(u*u+v*v)));
        const float affected=smooth(.0004f,.024f,c.dig+fill+std::fabs(change));
        const float deposited=smooth(.0002f,.031f,change);
        a.z=std::max(1.f,a.z+change*shot.r);
        // No painted circle across an excavated face or a missing rim.
        // Freshly excavated rock follows the *actual* scarp contact,
        // including broken arcs where the new wall daylights on the old.
        const float fresh=smooth(.01f,.038f,c.dig)*(1-smooth(.059f,.18f,c.dig));
        const float bare=(1-c.floor)*fresh*(.29f+.17f*shot.freshness);
        const float fan=smooth(.003f,.093f,c.talus);
        a.chalk=lerp(a.chalk,std::max({bare,c.wall*deposited,.69f*fan}),affected);
        a.floor=lerp(a.floor,c.floor*(1-fan),affected);
        a.ray=lerp(a.ray,c.ray*deposited,affected);
    }
};
}
