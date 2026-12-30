// TJOutsideWorld, 27472029. Only aircraft-local bird contact coordinates.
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
    {0x4bc5547,0x98da168,B(fans),"\x48\x8d\x05"},
    {0x4bc5552,0x98da198,B(fans)+sizeof(BirdLayout::fans),"\x48\x8d\x15"},
    // Nose sweep, ellipse and taper. Keep the stock aft/tail checks,
    // impact allowance, ordering and engine radii.
    {0x4bc4e75,0x85d76bc,B(sweepFore),scalar},
    {0x4bc4e95,0x862b478,B(foreF),scalar},
    {0x4bc4ea5,0x862b2f8,B(fore),wide},
    {0x4bc4ec5,0x85e50d4,B(inv),scalar},
    {0x4bc4ed5,0x862b424,B(shrinkY),scalar},
    {0x4bc4ee5,0x85d008c,B(radiusY),scalar},
    {0x4bc4ef2,0x862b420,B(shrinkZ),scalar},
    {0x4bc4f02,0x862b434,B(radiusZ),scalar},
    {0x4bc4f2c,0x85d00a4,B(length),scalar},
    {0x4bc4f6c,0x85cb210,B(wingMin),wide},
    {0x4bc4f7c,0x83b6550,B(wingMax),wide},
    {0x4bc4fac,0x85db680,B(wingLow),wide},
    {0x4bc4f9c,0x78b25d0,B(wingHigh),wide},
    // Only these four reads of shared locals should change. The originals
    // are also used by ambient particles, tail width and unit conversion.
    {0x4bc5671,0xe0,B(start),"\xf3\x0f\x10\x85"},
    {0x4bc572f,0xe0,B(start),"\xf3\x0f\x58\x8d"},
    {0x4bc56bf,0x350,B(center),"\xf2\x0f\x5c\x8d"},
    {0x4bc59a7,0x228,B(glassZ),"\x66\x0f\x2f\x85"},
    // Windscreen classification, clamp and projection. The native
    // 0x4a96c20 helper has one caller, the bird effect at 0x4bc5a68.
    {0x4bc506f,0x860c428,B(glassX),wide},
    {0x4bc508f,0x862b240,B(glassTop),wide},
    {0x4bc50bf,0x85fd5d0,B(smearLow),wide},
    {0x4bc50af,0x85f0bb8,B(smearHigh),wide},
    {0x4a96c4b,0x85fd880,B(glassBase),"\xf3\x0f\x10\x0d"},
    {0x4a96c56,0x80e0ca0,B(glassRef),"\xf3\x0f\x5c\x05"},
    {0x4a96c61,0x7bedfd8,B(slope),"\xf3\x0f\x59\x05"},
    {0x4a96c74,0x85fd410,B(curve),"\xf3\x0f\x59\x05"},
};
#undef B
inline bool matches(const byte* base) {
    constexpr double original[][3]={{120,-520,95},{120,520,95}};
    static_assert(sizeof original==sizeof(BirdLayout::fans));
    if(memcmp(base+0x98da168,original,sizeof original)) return false;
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
