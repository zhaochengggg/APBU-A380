// TJOutsideWorld, 27809580. Only aircraft-local bird contact coordinates.
#pragma once
#include <cstddef>
#include <cstdint>
#include <cstring>

struct BirdLayout {
    double fans[2][3];
    double fore,center,wingMin,wingMax,wingLow,wingHigh;
    double glassX,glassZ,glassTop,smearLow,smearHigh;
    float sweepFore,foreF,start,inv,shrinkY,radiusY,shrinkZ,radiusZ,length;
    float glassBase,glassRef,slope,curve;
};
namespace birds {
using byte=unsigned char;
struct Read { int at,stock; std::size_t field; const char* opcode; };
#define B(field) offsetof(BirdLayout,field)
constexpr char scalar[]="\xf3\x0f\x10\x05", wide[]="\xf2\x0f\x10\x05";
constexpr Read reads[]={
    // This is the separate two-entry intake table. Its end is already the
    // start of airport data. Redirect both loop bounds, never the contents.
    {0x4bd9cf6,0x98f5188,B(fans),"\x48\x8d\x05"},
    {0x4bd9d01,0x98f51b8,B(fans)+sizeof(BirdLayout::fans),"\x48\x8d\x15"},
    // Nose sweep, ellipse and taper. Keep the stock aft/tail checks,
    // impact allowance, ordering and engine radii.
    {0x4bd9623,0x85ed710,B(sweepFore),scalar},
    {0x4bd9643,0x8644350,B(foreF),scalar},
    {0x4bd9653,0x86441d0,B(fore),wide},
    {0x4bd9673,0x85f8820,B(inv),scalar},
    {0x4bd9683,0x86442fc,B(shrinkY),scalar},
    {0x4bd9693,0x85e41ac,B(radiusY),scalar},
    {0x4bd96a0,0x86442f8,B(shrinkZ),scalar},
    {0x4bd96b0,0x864430c,B(radiusZ),scalar},
    {0x4bd96da,0x85e41c4,B(length),scalar},
    {0x4bd971a,0x85e4228,B(wingMin),wide},
    {0x4bd972a,0x83cbf10,B(wingMax),wide},
    {0x4bd975a,0x85eeb70,B(wingLow),wide},
    {0x4bd974a,0x78c76c0,B(wingHigh),wide},
    // Only these four reads of shared locals should change. The originals
    // are also used by ambient particles, tail width and unit conversion.
    {0x4bd9e21,0xc8,B(start),"\xf3\x0f\x10\x85"},
    {0x4bd9edf,0xc8,B(start),"\xf3\x0f\x58\x8d"},
    {0x4bd9e6f,0x350,B(center),"\xf2\x0f\x5c\x8d"},
    {0x4bda151,0x528,B(glassZ),"\x66\x0f\x2f\x85"},
    // Windscreen classification, clamp and projection. The native
    // 0x4a8b930 helper has one caller, the bird effect at 0x4bda228.
    {0x4bd981d,0x8622a68,B(glassX),wide},
    {0x4bd983d,0x8644118,B(glassTop),wide},
    {0x4bd986d,0x8613900,B(smearLow),wide},
    {0x4bd985d,0x8606850,B(smearHigh),wide},
    {0x4a8b95b,0x8613bac,B(glassBase),"\xf3\x0f\x10\x0d"},
    {0x4a8b966,0x80f6630,B(glassRef),"\xf3\x0f\x5c\x05"},
    {0x4a8b971,0x7c03218,B(slope),"\xf3\x0f\x59\x05"},
    {0x4a8b984,0x8613748,B(curve),"\xf3\x0f\x59\x05"},
};
#undef B
inline bool matches(const byte* base) {
    constexpr double original[][3]={{120,-520,95},{120,520,95}};
    static_assert(sizeof original==sizeof(BirdLayout::fans));
    if(memcmp(base+0x98f5188,original,sizeof original)) return false;
    for(auto r:reads) {
        const int n=int(strlen(r.opcode));
        if(memcmp(base+r.at,r.opcode,n) || r.field>=sizeof(BirdLayout)) return false;
        const bool local=(byte(r.opcode[n-1]) & 0x80)!=0;
        int disp;
        memcpy(&disp,base+r.at+n,4);
        if(disp!=(local ? r.stock : r.stock-r.at-n-4)) return false;
    }
    return true;
}
inline void fit(byte* base,const BirdLayout* layout) {
    const int table=int(uintptr_t(layout)-uintptr_t(base));
    for(auto r:reads) {
        const int at=r.at+int(strlen(r.opcode));
        // [rbp+disp32] -> [rip+disp32] for the four shared-local reads.
        // The other instructions are already RIP-relative.
        if(base[at-1]&0x80) base[at-1]&=0x7f;
        const int disp=table+int(r.field)-at-4;
        memcpy(base+at,&disp,4);
    }
}
}
