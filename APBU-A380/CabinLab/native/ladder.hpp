// TJ demo 27472029. Only geometry for the existing station 34.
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
    {0x4a02321,0x85e5850,offsetof(Rail,upper)}, {0x4a0233a,0x85e5310,offsetof(Rail,upper)+16},
    {0x4a02351,0x85e5870,offsetof(Rail,lower)}, {0x4a0236a,0x7994518,offsetof(Rail,lower)+16},
    {0x4a1035f,0x7994518,offsetof(Rail,lower)+16},{0x4a10367,0x85e5300,offsetof(Rail,lower)+8},
    {0x4a10370,0x85e5618,offsetof(Rail,lower)}, {0x4a1037a,0x85e5310,offsetof(Rail,upper)+16},
    {0x4a10382,0x7956238,offsetof(Rail,upper)+8},{0x4a1038b,0x85e5620,offsetof(Rail,upper)},
    {0x4a1168f,0x85e5850,offsetof(Rail,upper)}, {0x4a1169c,0x85e5310,offsetof(Rail,upper)+16},
    {0x4a116ac,0x85e5870,offsetof(Rail,lower)}, {0x4a116b9,0x7994518,offsetof(Rail,lower)+16},
    {0x4a17f8d,0x7d30570,offsetof(Rail,split)},
    // First-person aim trace and the short set of handholds above the roof.
    {0x4b1eb41,0x860e100,800}, {0x4b1eb49,0x85d9dd8,offsetof(Rail,negativeX)},
    {0x4b1eb9d,0x860ddf4,20}, {0x4b1ec5f,0x85e5620,offsetof(Rail,x)},
    {0x4b1ec6b,0x85d9dd8,offsetof(Rail,negativeX)}, {0x4b1ed39,0x85e5620,offsetof(Rail,x)},
    {0x4b1ed45,0x85d9dd8,offsetof(Rail,negativeX)}, {0x4b1ee0f,0x85e5620,offsetof(Rail,x)},
    {0x4b1ee1b,0x85d9dd8,offsetof(Rail,negativeX)}, {0x4b1ee8d,0x8219520,offsetof(Rail,gripY)},
    {0x4b1eea1,0x85d9dd8,offsetof(Rail,negativeX)}, {0x4b1eea9,0x82ce614,offsetof(Rail,firstGrab)},
    {0x4b1ef17,0x8219520,offsetof(Rail,gripY)}, {0x4b1ef4e,0x85d9dd8,offsetof(Rail,negativeX)},
    {0x4b1ef5a,0x85e5620,offsetof(Rail,x)}, {0x4b1ef98,0x8610b28,offsetof(Rail,length)},
    {0x4b1efc3,0x8610b2c,offsetof(Rail,lastGrab)},
    // Original 39-knot lookup and upper extension for the hands.
    {0x4b1f02a,0x860de18,56}, {0x4b1f032,0x8610b28,offsetof(Rail,length)},
    {0x4b1f047,0x860e070,656}, {0x4b1f057,0x860dde0,0}, {0x4b1f0b1,0x860e0e8,776},
    {0x4b1f231,0x8610b28,offsetof(Rail,length)}, {0x4b1f265,0x822abbc,offsetof(Rail,upperY)},
    {0x4b1f273,0x85d750c,offsetof(Rail,upperY2)}, {0x4b1f2a9,0x85d75c0,offsetof(Rail,upperZ)},
    // Position and posture of the crew capsule.
    {0x4b1f445,0x8610b28,offsetof(Rail,length)}, {0x4b1f4ca,0x7956238,offsetof(Rail,upper)+8},
    {0x4b1f4d2,0x85e5620,offsetof(Rail,upper)}, {0x4b1f4db,0x8610b24,offsetof(Rail,topOffset)},
    {0x4b1f4e5,0x85e5300,offsetof(Rail,lower)+8}, {0x4b1f4ed,0x85e5618,offsetof(Rail,lower)},
    {0x4b1f4f6,0x85cafa0,offsetof(Rail,negativeFoot)}, {0x4b1f60e,0x8610b28,offsetof(Rail,length)},
    {0x4b20852,0x8610b28,offsetof(Rail,length)}, {0x4b20889,0x8610b28,offsetof(Rail,length)},
    {0x4b208ba,0x822abbc,offsetof(Rail,upperY)}, {0x4b208c8,0x85d750c,offsetof(Rail,upperY2)},
    {0x4b208d9,0x85d75c0,offsetof(Rail,upperZ)}, {0x4b208e1,0x85e5620,offsetof(Rail,x)},
    // Travel length and nearest-point sampling.
    {0x4b25924,0x8610b28,offsetof(Rail,length)},
    {0x4b25d17,0x860de04,36}, {0x4b25d22,0x860e0fc,796},
    {0x4b25ed0,0x8610b28,offsetof(Rail,length)}, {0x4b26032,0x8610b28,offsetof(Rail,length)}
};
constexpr int railX[] = {0x4b1f0f9,0x4b1f283};
constexpr int label=0x4a29c44;
constexpr int approach=0x4a29ba1, sameExit=0x4a29bdd;
// Stock approach: no plane -> skip. Inside the plane -> skip.
// The second rule is specific to the *exterior* ladder.
constexpr byte checkApproach[]={
    0x0f,0x84,0xbf,0x01,0x00,0x00,
    0x48,0x8d,0x54,0x24,0x68,0x48,0x8b,0xcb,0xe8,0xac,0xa8,0xfd,0xff,
    0x48,0x8b,0xd0,0x49,0x8b,0xcf,0xe8,0xf1,0xd5,0x06,0x00,
    0x84,0xc0,0x0f,0x85,0x9f,0x01,0x00,0x00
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
    if (memcmp(base+approach,checkApproach,sizeof checkApproach) ||
        memcmp(base+sameExit,"\x0f\x84\x83\x01\x00\x00",6)) return false;
    return !memcmp(base+label,"\x48\x8d\x55\xd0\x48\x8b\xcb\xe8\xf0\xab\xf3\xff\x66\x44\x0f\x2f\x40\x10",18);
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
    constexpr int end=approach+32;
    auto code=base+approach;
    code[0]=0x74;
    code[1]=byte(sameExit-approach-2);
    memcpy(code+2,checkApproach+6,24);
    int crewLocation=0x4a04460-(approach+15);
    int inside=0x4a971b0-(approach+26);
    memcpy(code+11,&crewLocation,4);
    memcpy(code+22,&inside,4);
    code[26]=0x84;code[27]=0x05;
    int exteriorRule=rail+int(offsetof(Rail,exteriorOnly))-end;
    memcpy(code+28,&exteriorRule,4);

    // The HUD shared a 250 cm Z threshold with its general trace length.
    // Compare the ladder ray origin Z to the per-rail camera split here
    // only. The existing strings, target test and action are unchanged.
    byte direction[]={0xf2,0x0f,0x10,0x45,0x28,0xf2,0x0f,0x10,0x0d,0,0,0,0,
                      0x66,0x0f,0x2f,0xc8,0x90};
    int z=rail+int(offsetof(Rail,cameraSplit))-label-13;
    memcpy(direction+9,&z,4);
    memcpy(base+label,direction,sizeof direction);
}
}
