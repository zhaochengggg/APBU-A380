// TJ demo 27809580. Only geometry for the existing station 34.
// The stock code owns acquisition, hands, distance, camera, sound,
// movement, release, stamina and exit. All distances are in cm.
#pragma once
#include <cstddef>

struct alignas(16) Landing { double x,y,z,pad=0; };
struct Rail {
    float path[39][5]; // y,z,normalY,normalZ,arc length
    float length,upperY,upperY2,upperZ,topOffset,negativeFoot,firstGrab,lastGrab,pad;
    double x,negativeX,split,cameraSplit,gripY,pad2;
    Landing lower,upper;
    unsigned char exteriorOnly;
};
static_assert(alignof(Rail)==16 && sizeof(Rail)<2048);
namespace ladder {
using byte = unsigned char;
struct Reference { int field,stock; std::size_t offset; };
constexpr Reference points[] = {
    // Landing centre / exit target, both local and authority paths.
    {0x49e4e81,0x85f9010,offsetof(Rail,upper)}, {0x49e4e9a,0x85f8aa8,offsetof(Rail,upper)+16},
    {0x49e4eb1,0x85f9030,offsetof(Rail,lower)}, {0x49e4eca,0x79a9758,offsetof(Rail,lower)+16},
    {0x49f2dbf,0x79a9758,offsetof(Rail,lower)+16},{0x49f2dc7,0x85f8a98,offsetof(Rail,lower)+8},
    {0x49f2dd0,0x85f8de8,offsetof(Rail,lower)}, {0x49f2dda,0x85f8aa8,offsetof(Rail,upper)+16},
    {0x49f2de2,0x796b3b8,offsetof(Rail,upper)+8},{0x49f2deb,0x85f8df0,offsetof(Rail,upper)},
    {0x49f411f,0x85f9010,offsetof(Rail,upper)}, {0x49f412c,0x85f8aa8,offsetof(Rail,upper)+16},
    {0x49f413c,0x85f9030,offsetof(Rail,lower)}, {0x49f4149,0x79a9758,offsetof(Rail,lower)+16},
    // 27809580 added separate lateral gates before the HUD trace (130 cm)
    // and the authority grab (160 cm). Both measure from the active rail.
    {0x4a0d1ba,0x85f8df0,offsetof(Rail,x)},
    {0x49faa1c,0x85f8df0,offsetof(Rail,x)},
    {0x49fab4f,0x7d457b0,offsetof(Rail,split)}, // authority
    {0x4a10878,0x7d457b0,offsetof(Rail,split)}, // OnRep_Climb, owning client
    // First-person aim trace and the short set of handholds above the roof.
    {0x4b16e91,0x8624780,800}, {0x4b16e99,0x85ed590,offsetof(Rail,negativeX)},
    {0x4b16eed,0x8624474,20}, {0x4b16faf,0x85f8df0,offsetof(Rail,x)},
    {0x4b16fbb,0x85ed590,offsetof(Rail,negativeX)}, {0x4b17089,0x85f8df0,offsetof(Rail,x)},
    {0x4b17095,0x85ed590,offsetof(Rail,negativeX)}, {0x4b1715f,0x85f8df0,offsetof(Rail,x)},
    {0x4b1716b,0x85ed590,offsetof(Rail,negativeX)}, {0x4b171dd,0x822eee0,offsetof(Rail,gripY)},
    {0x4b171f1,0x85ed590,offsetof(Rail,negativeX)}, {0x4b171f9,0x82e3fd4,offsetof(Rail,firstGrab)},
    {0x4b17267,0x822eee0,offsetof(Rail,gripY)}, {0x4b1729e,0x85ed590,offsetof(Rail,negativeX)},
    {0x4b172aa,0x85f8df0,offsetof(Rail,x)}, {0x4b172e8,0x8627298,offsetof(Rail,length)},
    {0x4b17313,0x862729c,offsetof(Rail,lastGrab)},
    // Original 39-knot lookup and upper extension for the hands.
    {0x4b173fa,0x8624498,56}, {0x4b17402,0x8627298,offsetof(Rail,length)},
    {0x4b17417,0x86246f0,656}, {0x4b17427,0x8624460,0}, {0x4b17481,0x8624768,776},
    {0x4b17601,0x8627298,offsetof(Rail,length)}, {0x4b17635,0x824057c,offsetof(Rail,upperY)},
    {0x4b17643,0x85eac68,offsetof(Rail,upperY2)}, {0x4b17679,0x85eacf8,offsetof(Rail,upperZ)},
    // Position and posture of the crew capsule.
    {0x4b17815,0x8627298,offsetof(Rail,length)}, {0x4b1789a,0x796b3b8,offsetof(Rail,upper)+8},
    {0x4b178a2,0x85f8df0,offsetof(Rail,upper)}, {0x4b178ab,0x8627294,offsetof(Rail,topOffset)},
    {0x4b178b5,0x85f8a98,offsetof(Rail,lower)+8}, {0x4b178bd,0x85f8de8,offsetof(Rail,lower)},
    {0x4b178c6,0x85e1810,offsetof(Rail,negativeFoot)}, {0x4b179de,0x8627298,offsetof(Rail,length)},
    {0x4b18c22,0x8627298,offsetof(Rail,length)}, {0x4b18c59,0x8627298,offsetof(Rail,length)},
    {0x4b18c8a,0x824057c,offsetof(Rail,upperY)}, {0x4b18c98,0x85eac68,offsetof(Rail,upperY2)},
    {0x4b18ca9,0x85eacf8,offsetof(Rail,upperZ)}, {0x4b18cb1,0x85f8df0,offsetof(Rail,x)},
    // Travel length and nearest-point sampling.
    {0x4b1e024,0x8627298,offsetof(Rail,length)},
    {0x4b1e417,0x8624484,36}, {0x4b1e422,0x862477c,796},
    {0x4b1e5d0,0x8627298,offsetof(Rail,length)}, {0x4b1e732,0x8627298,offsetof(Rail,length)}
};
constexpr int railX[] = {0x4b174c9,0x4b17653};
constexpr int grabInside=0x49faa0a, grabExit=0x49fa9b6;
constexpr int label=0x4a0d258;
constexpr int approach=0x4a0d16e, sameExit=0x4a0d1e9;
// Stock approach: no plane -> skip. Inside the plane -> skip.
// The second rule is specific to the *exterior* ladder.
constexpr byte checkApproach[]={
    0x0f,0x84,0x36,0x02,0x00,0x00,0x48,0x39,0xb3,0x90,
    0x0c,0x00,0x00,0x0f,0x85,0x29,0x02,0x00,0x00,0x48,
    0x8d,0x95,0xa8,0x0e,0x00,0x00,0x48,0x8b,0xcb,0xe8,
    0x40,0x9e,0xfd,0xff,0x48,0x8b,0xd0,0x49,0x8b,0xce,
    0xe8,0x25,0xed,0x07,0x00,0x84,0xc0,0x0f,0x85,0x07,
    0x02,0x00,0x00
};
inline Rail *mounted=nullptr;
inline bool matches(const byte *base) {
    for (auto p:points) {
        int d;
        memcpy(&d,base+p.field,4);
        if (d!=p.stock-p.field-4 || p.offset>=sizeof(Rail)) return false;
    }
    for (auto at:railX)
        if (memcmp(base+at,"\x48\xb8\0\0\0\0\0\xc0\x5c\xc0",10)) return false;
    if (memcmp(base+grabInside-5,"\xe8\xb6\x14\x09\x00\x84\xc0\x0f\x85\xc4\x01\x00\x00",13) ||
        memcmp(base+grabExit,"\x0f\x85\x1a\x02\x00\x00",6) ||
        memcmp(base+0x49faa18,"\xf2\x0f\x5c\x05",4) ||
        memcmp(base+0x4a0d1b6,"\xf2\x0f\x5c\x05",4)) return false;
    if (memcmp(base+approach,checkApproach,sizeof checkApproach) ||
        memcmp(base+sameExit,"\x0f\x84\xbb\x01\x00\x00",6)) return false;
    return !memcmp(base+label,"\x48\x8d\x95\xd8\x0e\x00\x00\x48\x8b\xcb\xe8\xb9\xa4\xfd\xff\x66\x44\x0f\x2f\x40\x10",21);
}
inline void fit(byte *base, Rail *slot, const Rail &wing) {
    mounted=slot;
    memcpy(slot,&wing,sizeof(Rail));
    const int rail=int(uintptr_t(slot)-uintptr_t(base));
    for(auto p:points) {
        int delta=rail+int(p.offset)-p.field-4;
        memcpy(base+p.field,&delta,4);
    }
    for (auto at:railX) {
        // Read the active X rather than embedding the old -115 cm.
        byte xRead[]={0x48,0x8b,0x05,0,0,0,0,0x0f,0x1f,0x00};
        int d=rail+int(offsetof(Rail,x))-at-7;
        memcpy(xRead+3,&d,4);
        memcpy(base+at,xRead,sizeof xRead);
    }
    // Reuse the nearby JE to the very same no-plane exit, preserving ZF.
    // Move the two original calls up by four bytes. Use that space to test
    // inside & active.exteriorOnly at this one station lookup. The stock
    // distance, line of sight, free hands and grab checks still follow.
    constexpr int end=approach+47;
    auto code=base+approach;
    code[0]=0x74;
    code[1]=byte(sameExit-approach-2);
    // Retain the new station exclusion and its original destination.
    static_assert(sameExit-approach-2<=127);
    memcpy(code+2,checkApproach+6,39);
    int skip;
    memcpy(&skip,checkApproach+15,4);
    skip+=4;
    memcpy(code+11,&skip,4);
    int crewLocation=0x49e6fd0-(approach+30);
    int inside=0x4a8bec0-(approach+41);
    memcpy(code+26,&crewLocation,4);
    memcpy(code+37,&inside,4);
    code[41]=0x84;code[42]=0x05;
    int exteriorRule=rail+int(offsetof(Rail,exteriorOnly))-end;
    memcpy(code+43,&exteriorRule,4);

    // The authority also tests whether the character is inside. Apply
    // the same exterior-only rule as the HUD. Both JNEs lead to the
    // original exit, and neither changes flags. Keep the native distance,
    // capsule, free-hand and movement checks on both ladders.
    static_assert(grabExit-(grabInside+8)>=-128 && grabExit<grabInside);
    const int rule=rail+int(offsetof(Rail,exteriorOnly))-(grabInside+6);
    byte guard[]={0x84,0x05,0,0,0,0,0x75,byte(grabExit-grabInside-8)};
    memcpy(guard+2,&rule,4);
    memcpy(base+grabInside,guard,sizeof guard);

    // Trace origin is at rsp+48h, direction at rsp+78h.
    // The HUD shared a 250 cm Z threshold with its general trace length.
    // Compare the ladder ray origin Z to the per-rail camera split here
    // only. The existing strings, target test and action are unchanged.
    byte direction[]={0xf2,0x0f,0x10,0x84,0x24,0x58,0,0,0,0xf2,0x0f,0x10,0x0d,0,0,0,0,
                      0x66,0x0f,0x2f,0xc8};
    int z=rail+int(offsetof(Rail,cameraSplit))-label-17;
    memcpy(direction+13,&z,4);
    memcpy(base+label,direction,sizeof direction);
}
}
