#pragma once
#include <cstddef>
struct CargoFloor {
    double left,right,bottom,nearY,farY,middleY,edge,frontHigh;
    double negativeLeft,negativeFirstRight,top;
    float rowCenter;
};
struct CargoRack {
    double left,right,approach,face,low,high,split,bottom,upper;
    double negativeLeft,negativeFirstRight,back,limit,slide;
};
struct CargoSpace {
    double promptMin,promptMax,promptHigh,promptWidth;
    double minX,maxX,minZ,maxZ,halfWidth;
    CargoFloor floor;
    CargoRack rack;
};
namespace cargo27809580 {
using byte=unsigned char;

struct Anchor { int coordinate,stock; std::size_t member; };
constexpr Anchor anchors[]={
    // Native reticle projections
    {0x4919197,0x85e1aa8,offsetof(CargoSpace,promptMin)},
    {0x49191af,0x85e1a70,offsetof(CargoSpace,promptMax)},
    {0x49191cf,0x85e1778,offsetof(CargoSpace,promptHigh)},
    {0x49191f5,0x85e1a68,offsetof(CargoSpace,rack.approach)},
    {0x4919203,0x85e1a60,offsetof(CargoSpace,rack.face)},
    {0x4919242,0x85e1a90,offsetof(CargoSpace,rack.left)},
    {0x4919250,0x85e1a80,offsetof(CargoSpace,rack.right)},
    {0x491925a,0x78e0598,offsetof(CargoSpace,rack.low)},
    {0x4919264,0x822ef20,offsetof(CargoSpace,rack.high)},
    {0x491929c,0x799ed50,offsetof(CargoSpace,rack.split)},
    {0x49192ce,0x85e1a98,offsetof(CargoSpace,floor.left)},
    {0x49192dc,0x7973888,offsetof(CargoSpace,floor.bottom)},
    {0x4919326,0x85e1a88,offsetof(CargoSpace,floor.right)},
    {0x4919330,0x79738a0,offsetof(CargoSpace,floor.nearY)},
    {0x491933a,0x85e1758,offsetof(CargoSpace,floor.farY)},
    {0x4919386,0x822ef00,offsetof(CargoSpace,floor.middleY)},
    {0x49193bb,0x78dc6a8,offsetof(CargoSpace,floor.edge)},
    {0x49193fc,0x85e1a88,offsetof(CargoSpace,floor.right)},
    {0x491940c,0x79ce8b8,offsetof(CargoSpace,floor.frontHigh)},
    // Server reach
    {0x491fbf1,0x85e1aa0,offsetof(CargoSpace,minX)},
    {0x491fbff,0x85e1a78,offsetof(CargoSpace,maxX)},
    {0x491fc13,0x78c76c0,offsetof(CargoSpace,minZ)},
    {0x491fc21,0x85e1770,offsetof(CargoSpace,maxZ)},
    {0x491fc3c,0x78dc700,offsetof(CargoSpace,halfWidth)},
    // Cargo cell AABBs
    {0x491ff94,0x79738a0,offsetof(CargoSpace,rack.bottom)},
    {0x491ff9e,0x85e1738,offsetof(CargoSpace,rack.upper)},
    {0x491ffb3,0x85e17b0,offsetof(CargoSpace,rack.negativeLeft)},
    {0x491ffd2,0x85e17a0,offsetof(CargoSpace,rack.negativeFirstRight)},
    {0x4920048,0x85e1868,offsetof(CargoSpace,floor.rowCenter)},
    {0x4920050,0x85e17b8,offsetof(CargoSpace,floor.negativeLeft)},
    {0x4920087,0x85e17a8,offsetof(CargoSpace,floor.negativeFirstRight)},
    // Native shelf insertion path
    {0x49271a1,0x822ef00,offsetof(CargoSpace,rack.limit)},
    {0x49271d7,0x85e1738,offsetof(CargoSpace,rack.slide)},
    // Local crew interaction
    {0x493bd7e,0x85e1aa8,offsetof(CargoSpace,promptMin)},
    {0x493bd8f,0x85e1a70,offsetof(CargoSpace,promptMax)},
    {0x493bda9,0x85e1768,offsetof(CargoSpace,promptWidth)},
};
struct Fixed { int at; double value; std::size_t member; };
constexpr Fixed fixed[]={
    {0x491ffa5,-176,offsetof(CargoSpace,rack.back)},
    {0x491ffbf, -96,offsetof(CargoSpace,rack.face)},
    {0x492002c,   8,offsetof(CargoSpace,floor.bottom)},
    {0x4920079, 160,offsetof(CargoSpace,floor.top)}
};
inline bool matches(const byte* base) {
    for (auto v:anchors) {
        int delta;
        memcpy(&delta,base+v.coordinate,4);
        if (delta!=v.stock-v.coordinate-4 || v.member>=sizeof(CargoSpace)) return false;
    }
    for (auto v:fixed) {
        if (memcmp(base+v.at,"\x48\xb8",2) || memcmp(base+v.at+2,&v.value,8)) return false;
    }
    return true;
}
inline void fit(byte* base,CargoSpace* local,const CargoSpace& first) {
    memcpy(local,&first,sizeof first);
    const int bay=int(uintptr_t(local)-uintptr_t(base));
    for (auto v:anchors) {
        const int offset=bay+int(v.member)-v.coordinate-4;
        memcpy(base+v.coordinate,&offset,4);
    }
    // The four embedded face heights and edges use the same read as the
    // other dimensions. No change to cell numbering, physics or stow state.
    for (auto v:fixed) {
        const int offset=bay+int(v.member)-v.at-7;
        memcpy(base+v.at,"\x48\x8b\x05",3);
        memcpy(base+v.at+3,&offset,4);
        memcpy(base+v.at+7,"\x0f\x1f\x00",3);
    }

}
}

struct CellPoint { double x,y,z; };
struct CellBox { CellPoint lo,hi; unsigned char valid,pad[7]; };
struct CellQuery { int bit,slots[14]; };
struct RackFace { double offset; int slots[8]; };
// Two-bank membership adapted from BIT-ZY/APBU-A380-FlightDeck f1dbfff.
#ifdef CABINLAB_DUAL_FLOOR
struct CargoBits {
    uint64_t lo,hi;
    constexpr bool operator==(const CargoBits& rhs) const {return lo==rhs.lo && hi==rhs.hi;}
    constexpr bool has(int slot) const {return ((slot<64?lo:hi)>>(slot&63))&1;}
};
static_assert(sizeof(CargoBits)==16);
#else
using CargoBits=uint64_t;
#endif
struct TieShape { CargoBits cells; uint16_t tag; };
static_assert(sizeof(CellBox)==56);
