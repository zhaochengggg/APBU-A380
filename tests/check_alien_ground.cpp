// C++17. Independent of the game, Windows and UE4SS.
#include "../APBU-A380/CabinLab/native/alien_ground.hpp"
#include <cassert>
#include <cstdio>
#include <initializer_list>
using namespace alien;

static void check_morphology() {
    Scene s={3,3,3,3,131,82373,81840,0,0,0};
    const unsigned k=unsigned(s.seed)*2654435761u+unsigned(s.dayCode);
    const float cx=nursery(s.dest)+6700,cy=1000+620*hash(0,0,k+21),r=1700+510*hash(0,3,k+43);
    const float peak=relief(s,cx-.047f*r,cy+.051f*r);
    int annulus=0,cuts=0,unpainted=0,raised=0,bright=0;
    for(int j=0;j<32;j++) {
        const float t=6.2831853f*float(j)/32;
        const auto point=[&](float u) {return landform(s,cx+r*u*std::cos(t),cy+r*u*std::sin(t));};
        const auto floor=point(.33f),rim=point(1);
        if(peak-floor.z>370 && rim.z-floor.z>660)++annulus;
        // Compare with the surface before the basin existed. A pale
        // ring painted over exposed bedrock is itself a regression.
        const auto before=detail(s,cx+r*std::cos(t),cy+r*std::sin(t),Basin);
        if(before.z-rim.z>350) {
            ++cuts;
            if(rim.chalk<.25f)++unpainted;
        }
        if(rim.z-before.z>300) {
            ++raised;
            if(rim.chalk>.30f)++bright;
        }
    }
    assert(annulus>=26);
    assert(cuts>=10&&raised>=12&&unpainted+bright>=23);
    assert(5*unpainted>=4*cuts&&5*bright>=4*raised);
    // Several kilometres of connected floor with steep scarps to each
    // side. Allow local tributaries, ejecta and small fresh impacts.
    int banks=0,steep=0;
    for(int j=0;j<50;j++) {
        const float x=cx+5280+float(j)*80;
        const float middle=-rift(x,0,k).offset;
        const float bottom=relief(s,x,middle);
        assert(bottom<515);
        for(float side:{-1.f,1.f}) {
            float high=bottom,slope=0,prev=bottom;
            for(int i=1;i<45;i++) {
                const float z=relief(s,x,middle+side*80*float(i));
                slope=std::fmax(slope,z-prev);prev=z;
                high=std::fmax(high,z);
            }
            if(high-bottom>1220)++banks;
            if(slope>215)++steep;
        }
    }
    assert(banks>=70 && steep>=60);
    std::printf("complex rim %d/32, bare cuts %d/%d, pale deposits %d/%d, "
                "high banks %d/100, steep walls %d/100\n",
                annulus,unpainted,cuts,bright,raised,banks,steep);
}

int main() {
    check_morphology();
    float highest=0,clearance=10000,descent=10000;
    int checked=0;
    for(const auto dest:{24080.f,24640.f,31440.f,45000.f,66480.f,81840.f,83760.f}) {
        for(int seed=3041;seed<3073;seed++) {
            Scene s={3,3,3,seed%7,131,seed,dest,0,0,0};
            const auto cx=nursery(dest);
            const float apron=s.to==6 ? 8200.f : 5400.f;
            assert(ringX(dest)+900<dest-apron);
            for(float x:{-100.f,0.f,2950.f,dest-apron,dest,dest+3600}) {
                Surface p={197,154,.3f,1,2,.23f,7,43};
                shape(p,s,x,0);
                assert(p.ground==197 && p.visible==154 && p.cover==7);
                Pigment colour={.3f,.5f,.4f,{1,2,3}};
                tint(colour,s,x,0,154);
                assert(colour.r==.3f && colour.g==.5f && colour.b==.4f);
            }
            for(int i=0;i<3;i++) {
                const auto x=craterX(cx,i),y=craterY(seed,i);
                assert(relief(s,x,y)<105 && relief(s,x-1750,y)>740);
                assert(relief(s,x+1750,y)>740);
            }
            for(float x=3000;x<dest-apron;x+=67) {
                for(float y:{-5450.f,-2200.f,-80.f,0.f,80.f,2200.f,5450.f}) {
                    Surface p={227,150,.7f,3,2,.13f,4,77};
                    shape(p,s,x,y);
                    assert(std::isfinite(p.visible) && p.visible>0 && p.visible<5500);
                    assert(std::fabs(p.ground-p.visible-77)<.001f);
                    assert(p.weight==.7f && p.mix==.13f && p.biomeA==3 && p.biomeB==2);
                    assert(p.cover>=0 && p.cover<=4);
                    Pigment c={.2f,.18f,.27f,{1,2,3}};
                    tint(c,s,x,y,p.ground);
                    assert(c.r>0 && c.g>0 && c.b>0 && c.r<1.1f && c.g<1.1f && c.b<1.1f);
                    assert(c.other[0]==1 && c.other[1]==2 && c.other[2]==3);
                    if(std::fabs(y)<=80 && x<cx-2660) {
                        const auto alt=std::fmin(1770.f,(x-420)*.207f);
                        if(alt-p.visible<clearance) {
                            clearance=alt-p.visible;
                            if(clearance<=100)std::fprintf(stderr,"climb d%.0f seed%d at %.0f %.0f height %.1f safe %.1f\n",dest,seed,x,y,p.visible,alt);
                        }
                    }
                    if(std::fabs(x-ringX(dest))<=820 && std::fabs(y)<900)
                        assert(p.visible<315);
                    const float remaining=dest-x;
                    if(std::fabs(y)<=80 && remaining<=10100 && s.to!=6) {
                        const float path=remaining*std::fmin(.16f,.068f+.095f*smooth(1700,7300,remaining));
                        descent=std::fmin(descent,path-p.visible);
                    }
                    highest=std::fmax(highest,p.visible);
                    ++checked;
                }
            }
            const auto base=relief(s,cx,0);
            s.seed++;
            assert(base!=relief(s,cx,0));
            s.seed--;
            assert(base==relief(s,cx,0));
        }
    }
    // The narrow crest of a new deposit lay between the coarse samples
    // on these two legs. Check the neighbourhood on the 10 m survey grid.
    for(int seed:{3064,3068}){
        const float dest=seed==3064?81840.f:45000.f;
        Scene approach={3,3,3,seed%7,131,seed,dest,0,0,0};
        for(int d=8600;d<=10100;d+=10)for(int y=-100;y<=100;y+=10) {
            const float z=relief(approach,dest-d,float(y));
            descent=std::fmin(descent,.16f*d-z);
            assert(.16f*d-z>110);
        }
    }
    Scene ridge={3,2,3,6,131,82373,81840,42121,2050,3};
    assert(relief(ridge,ridge.ridge,0)>1500);
    assert(blend(ridge,81840-8200)==0 && blend(ridge,81840-10400)==1);
    std::printf("terrain samples %d, peak %.1f m, climb %.1f m, descent %.1f m\n",checked,highest,clearance,descent);
    std::fflush(stdout);
    assert(clearance>100 && descent>110);
}
