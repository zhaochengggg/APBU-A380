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
namespace cargo27472029 {
using byte=unsigned char;

struct Anchor { int coordinate,stock; std::size_t member; };
constexpr Anchor anchors[]={
    // Native reticle projections
    {0x4917f37,0x85cb268,offsetof(CargoSpace,promptMin)},
    {0x4917f4f,0x85cb230,offsetof(CargoSpace,promptMax)},
    {0x4917f6f,0x85caef0,offsetof(CargoSpace,promptHigh)},
    {0x4917f95,0x85cb220,offsetof(CargoSpace,rack.approach)},
    {0x4917fa3,0x85cb218,offsetof(CargoSpace,rack.face)},
    {0x4917fe2,0x85cb250,offsetof(CargoSpace,rack.left)},
    {0x4917ff0,0x85cb240,offsetof(CargoSpace,rack.right)},
    {0x4917ffa,0x78cb498,offsetof(CargoSpace,rack.low)},
    {0x4918004,0x8219560,offsetof(CargoSpace,rack.high)},
    {0x491803c,0x7989bd0,offsetof(CargoSpace,rack.split)},
    {0x491806e,0x85cb258,offsetof(CargoSpace,floor.left)},
    {0x491807c,0x795e708,offsetof(CargoSpace,floor.bottom)},
    {0x49180c6,0x85cb248,offsetof(CargoSpace,floor.right)},
    {0x49180d0,0x795e720,offsetof(CargoSpace,floor.nearY)},
    {0x49180da,0x85caec0,offsetof(CargoSpace,floor.farY)},
    {0x4918126,0x8219540,offsetof(CargoSpace,floor.middleY)},
    {0x491815b,0x78c75a8,offsetof(CargoSpace,floor.edge)},
    {0x491819c,0x85cb248,offsetof(CargoSpace,floor.right)},
    {0x49181ac,0x79b9678,offsetof(CargoSpace,floor.frontHigh)},
    // Server reach
    {0x491e941,0x85cb260,offsetof(CargoSpace,minX)},
    {0x491e94f,0x85cb238,offsetof(CargoSpace,maxX)},
    {0x491e963,0x78b25d0,offsetof(CargoSpace,minZ)},
    {0x491e971,0x85caee8,offsetof(CargoSpace,maxZ)},
    {0x491e98c,0x78c7600,offsetof(CargoSpace,halfWidth)},
    // Cargo cell AABBs
    {0x4920614,0x795e720,offsetof(CargoSpace,rack.bottom)},
    {0x492061e,0x85cae78,offsetof(CargoSpace,rack.upper)},
    {0x4920633,0x85caf30,offsetof(CargoSpace,rack.negativeLeft)},
    {0x4920652,0x85caf20,offsetof(CargoSpace,rack.negativeFirstRight)},
    {0x49206c8,0x85caff8,offsetof(CargoSpace,floor.rowCenter)},
    {0x49206d0,0x85caf38,offsetof(CargoSpace,floor.negativeLeft)},
    {0x4920707,0x85caf28,offsetof(CargoSpace,floor.negativeFirstRight)},
    // Native shelf insertion path
    {0x4929f81,0x8219540,offsetof(CargoSpace,rack.limit)},
    {0x4929fb7,0x85cae78,offsetof(CargoSpace,rack.slide)},
    // Local crew interaction
    {0x494106e,0x85cb268,offsetof(CargoSpace,promptMin)},
    {0x494107f,0x85cb230,offsetof(CargoSpace,promptMax)},
    {0x4941099,0x85caed0,offsetof(CargoSpace,promptWidth)},
};
struct Fixed { int at; double value; std::size_t member; };
constexpr Fixed fixed[]={
    {0x4920625,-176,offsetof(CargoSpace,rack.back)},
    {0x492063f, -96,offsetof(CargoSpace,rack.face)},
    {0x49206ac,   8,offsetof(CargoSpace,floor.bottom)},
    {0x49206f9, 160,offsetof(CargoSpace,floor.top)}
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
struct TieShape { uint64_t cells; uint16_t tag; };
static_assert(sizeof(CellBox)==56);
