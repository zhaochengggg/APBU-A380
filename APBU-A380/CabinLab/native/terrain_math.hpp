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
// Keep the three occupied basins and the stone gate in sync with Awake.sites.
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
}
