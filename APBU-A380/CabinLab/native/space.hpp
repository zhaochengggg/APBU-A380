// Plane-local bounds used by the 27809580 wind, cleanup, tools and
// placement checks. Preserve the different extents for each operation.
#pragma once
#include <cstddef>
extern "C" void PassengerSurface();
struct CabinBounds {
    double aft,fore,taper,radius,slope,lower,upper,roofEdge,roofLimit;
    double sill,tailSlope,wingStart,outer,trailing,leading,wingMin,wingMax;
    double wideTrail,wideLead,wideTip;
    double closetX,closetY,closetZ,scale,sign;
    double direction,aimY,minY,maxY,minX,maxX,hitMinX,hitMaxX,hitMinZ,hitMaxZ;
    double mainLow,mainHigh;
    float mainLandingF,radiusF,rootF,spanF;
    double leftGlass,rightGlass,glassZ;
    float windowRows[5];
    double centerLo,centerHi,headLimit,footLimit,searchTop;
    double cabinFront,aisleFront,aisleAft;
    float cabinBack;
    double monitorAft,monitorFront,monitorBottom,monitorTop;
    double dock[3],dockCeiling;
    double pan[3],mainFloor,upperFloor;
    void (*passengerSurface)() = PassengerSurface;
};
namespace space27809580 {
using byte=unsigned char;
struct Anchor { int coordinate,stock; std::size_t member; };
constexpr Anchor anchors[]={
    // Toilet overflow and splash sound only. The original pan vector
    // is also used by the stock mesh builder and must remain untouched.
    {0x4a8e4e9,0x98f4408,offsetof(CabinBounds,pan)},
    {0x4a8e4fc,0x98f4418,offsetof(CabinBounds,pan)+16},
    {0x4a8e512,0x98f4410,offsetof(CabinBounds,pan)+8},
    {0x4a8e555,0x98f4408,offsetof(CabinBounds,pan)},
    // The feed refreshes only while the local viewer is inside the cockpit.
    // Translate just this test. Leave power, quality and cadence to TJPlane.
    {0x4a92fb4,0x8613a80,offsetof(CabinBounds,monitorAft)},
    {0x4a9300f,0x8613ab8,offsetof(CabinBounds,monitorFront)},
    {0x4a93031,0x85e1a50,offsetof(CabinBounds,monitorBottom)},
    {0x4a9303b,0x80451b8,offsetof(CabinBounds,monitorTop)},
    // Repark only in the original 40 cm band above the relocated dock.
    {0x4a596a8,0x79fbfc8,offsetof(CabinBounds,dockCeiling)},
    // Broken-window effect and hazard. Same row numbers as the hammer.
    {0x4a8304e,0x8613c90,offsetof(CabinBounds,leftGlass)},
    {0x4a83058,0x8613980,offsetof(CabinBounds,rightGlass)},
    {0x4a83060,0x8297f58,offsetof(CabinBounds,glassZ)},
    {0x4a83067,0x8610cb0,offsetof(CabinBounds,windowRows)},
    {0x4a9ef8a,0x8613c90,offsetof(CabinBounds,leftGlass)},
    {0x4a9ef94,0x8613980,offsetof(CabinBounds,rightGlass)},
    {0x4a9ef9d,0x8610cb0,offsetof(CabinBounds,windowRows)},
    // Footprint, enclosed decks and wing span
    {0x4a8be58,0x8613ce8,offsetof(CabinBounds,aft)},
    {0x4a8be62,0x8613ab0,offsetof(CabinBounds,fore)},
    {0x4a8be6c,0x85f3308,offsetof(CabinBounds,taper)},
    {0x4a8be7e,0x822ef30,offsetof(CabinBounds,radius)},
    {0x4a8be86,0x86137f8,offsetof(CabinBounds,slope)},
    {0x4a8be98,0x8297fc8,offsetof(CabinBounds,radiusF)},
    {0x4a8bec8,0x8613ce8,offsetof(CabinBounds,aft)},
    {0x4a8beee,0x98f4438,offsetof(CabinBounds,sill)},
    {0x4a8bef6,0x85eaa00,offsetof(CabinBounds,tailSlope)},
    {0x4a8bf2e,0x85e1a30,offsetof(CabinBounds,lower)},
    {0x4a8bf44,0x8613ab0,offsetof(CabinBounds,fore)},
    {0x4a8bf53,0x85e1a30,offsetof(CabinBounds,lower)},
    {0x4a8bf5d,0x85f8a98,offsetof(CabinBounds,upper)},
    {0x4a8bf67,0x85f3308,offsetof(CabinBounds,taper)},
    {0x4a8bf73,0x8297fc8,offsetof(CabinBounds,radiusF)},
    {0x4a8bf81,0x822ef30,offsetof(CabinBounds,radius)},
    {0x4a8bf89,0x86137f8,offsetof(CabinBounds,slope)},
    {0x4a8bfc0,0x8606858,offsetof(CabinBounds,wingStart)},
    {0x4a8bfca,0x8613a70,offsetof(CabinBounds,outer)},
    {0x4a8bfd8,0x8613c98,offsetof(CabinBounds,trailing)},
    {0x4a8bfe2,0x860af70,offsetof(CabinBounds,leading)},
    {0x4a8bff1,0x85eeb70,offsetof(CabinBounds,wingMin)},
    {0x4a8bffb,0x85ed5d0,offsetof(CabinBounds,wingMax)},
    // Crew contact on the wing and roof
    {0x4a8c456,0x85eeb70,offsetof(CabinBounds,wingMin)},
    {0x4a8c45f,0x85ed5d0,offsetof(CabinBounds,wingMax)},
    {0x4a8c468,0x85f3308,offsetof(CabinBounds,taper)},
    {0x4a8c4a2,0x85f8a98,offsetof(CabinBounds,upper)},
    {0x4a8c561,0x8606858,offsetof(CabinBounds,wingStart)},
    {0x4a8c56f,0x8613a70,offsetof(CabinBounds,outer)},
    {0x4a8c57d,0x8613c98,offsetof(CabinBounds,trailing)},
    {0x4a8c58b,0x860af70,offsetof(CabinBounds,leading)},
    {0x4a8c5c5,0x8606908,offsetof(CabinBounds,wideTrail)},
    {0x4a8c5cf,0x86139f8,offsetof(CabinBounds,wideLead)},
    {0x4a8c5df,0x8613a78,offsetof(CabinBounds,wideTip)},
    {0x4a8c5f7,0x8613ce8,offsetof(CabinBounds,aft)},
    {0x4a8c601,0x8613ab0,offsetof(CabinBounds,fore)},
    {0x4a8c612,0x822ef30,offsetof(CabinBounds,radius)},
    {0x4a8c61f,0x86137f8,offsetof(CabinBounds,slope)},
    {0x4a8c631,0x8297fc8,offsetof(CabinBounds,radiusF)},
    {0x4a8c64c,0x85eab30,offsetof(CabinBounds,roofLimit)},
    // Crew and loose bodies
    {0x4a8e05e,0x8606908,offsetof(CabinBounds,wideTrail)},
    {0x4a8e070,0x86139f8,offsetof(CabinBounds,wideLead)},
    {0x4a8e082,0x8613a78,offsetof(CabinBounds,wideTip)},
    {0x4a8e091,0x85eeb70,offsetof(CabinBounds,wingMin)},
    {0x4a8e09b,0x85ed5d0,offsetof(CabinBounds,wingMax)},
    {0x4a8e0a5,0x8297fc8,offsetof(CabinBounds,radiusF)},
    {0x4a8e0c8,0x85f8a98,offsetof(CabinBounds,upper)},
    {0x4a8e0d2,0x85eab30,offsetof(CabinBounds,roofLimit)},
    {0x4a8e0e4,0x8613ce8,offsetof(CabinBounds,aft)},
    {0x4a8e0ee,0x8613ab0,offsetof(CabinBounds,fore)},
    {0x4a8e0f8,0x85f3308,offsetof(CabinBounds,taper)},
    {0x4a8e10a,0x822ef30,offsetof(CabinBounds,radius)},
    {0x4a8e112,0x86137f8,offsetof(CabinBounds,slope)},
    // Roof weather
    {0x4a9ccc9,0x8613ce8,offsetof(CabinBounds,aft)},
    {0x4a9ccd7,0x8613ab0,offsetof(CabinBounds,fore)},
    {0x4a9cce5,0x85f3308,offsetof(CabinBounds,taper)},
    {0x4a9ccf7,0x822ef30,offsetof(CabinBounds,radius)},
    {0x4a9ccff,0x86137f8,offsetof(CabinBounds,slope)},
    {0x4a9cd26,0x8297fc8,offsetof(CabinBounds,radiusF)},
    {0x4a9cd50,0x79ed160,offsetof(CabinBounds,roofEdge)},
    {0x4a9cd5e,0x85eab30,offsetof(CabinBounds,roofLimit)},
    // Wind distribution along the span
    {0x4a9eb1e,0x8613b64,offsetof(CabinBounds,rootF)},
    {0x4a9eb26,0x860e030,offsetof(CabinBounds,spanF)},
    // Tools carried on the roof
    {0x4a4e187,0x79ed160,offsetof(CabinBounds,roofEdge)},
    {0x4a4e1bd,0x85eab30,offsetof(CabinBounds,roofLimit)},
    // Aim through the face of the tool closet
    {0x4a501d8,0x85f8cf8,offsetof(CabinBounds,direction)},
    {0x4a501ec,0x860b010,offsetof(CabinBounds,minY)},
    {0x4a501fa,0x79fbfd0,offsetof(CabinBounds,maxY)},
    {0x4a5020e,0x860b040,offsetof(CabinBounds,minX)},
    {0x4a5021c,0x860b020,offsetof(CabinBounds,maxX)},
    {0x4a50226,0x860b008,offsetof(CabinBounds,aimY)},
    {0x4a50276,0x860b038,offsetof(CabinBounds,hitMinX)},
    {0x4a50281,0x860b028,offsetof(CabinBounds,hitMaxX)},
    {0x4a5028c,0x78cb660,offsetof(CabinBounds,hitMinZ)},
    {0x4a50297,0x860af68,offsetof(CabinBounds,hitMaxZ)},
    // Keep the recovery sweep and its original margin around the
    // complete interior. The stock 246 cm head test cuts through the
    // middle of the new freight stair. The overlap timer stays native.
    {0x4a0402e,0x79c2998,offsetof(CabinBounds,centerLo)},
    {0x4a0403c,0x85f3300,offsetof(CabinBounds,centerHi)},
    {0x4a0408a,0x85f8a90,offsetof(CabinBounds,headLimit)},
    {0x4a040a0,0x80f6638,offsetof(CabinBounds,footLimit)},
    {0x4a041c7,0x78f3588,offsetof(CabinBounds,searchTop)},
    // Main deck fit after a drop or recovery
    {0x4a8ef59,0x8613a90,offsetof(CabinBounds,cabinFront)},
    {0x4a8efaf,0x8613ba4,offsetof(CabinBounds,cabinBack)},
    {0x4a8f1f6,0x85ed668,offsetof(CabinBounds,aisleFront)},
    {0x4a8f20b,0x8613cd8,offsetof(CabinBounds,aisleAft)},
    {0x4a8ee2b,0x8613ce8,offsetof(CabinBounds,aft)},
    {0x4a8ee53,0x8613ab0,offsetof(CabinBounds,fore)},
    {0x4a8ee61,0x85f3308,offsetof(CabinBounds,taper)},
    {0x4a8ee70,0x8297fc8,offsetof(CabinBounds,radiusF)},
    {0x4a8ee7d,0x86137f8,offsetof(CabinBounds,slope)},
    {0x4a8ee85,0x822ef30,offsetof(CabinBounds,radius)},
    {0x4a8eecb,0x79c2998,offsetof(CabinBounds,mainLow)},
    {0x4a8eed9,0x85f3300,offsetof(CabinBounds,mainHigh)},
    {0x4a8ef17,0x78d861c,offsetof(CabinBounds,mainLandingF)},
    // Other crew checks use the same pair of main deck limits.
    {0x49fa7fb,0x79c2998,offsetof(CabinBounds,mainLow)},
    {0x49fa805,0x85f3300,offsetof(CabinBounds,mainHigh)},
    {0x4a67b6c,0x79c2998,offsetof(CabinBounds,mainLow)},
    {0x4a67b7a,0x85f3300,offsetof(CabinBounds,mainHigh)},
};
// Separate writable vectors used by the game mode, the trolley's parking
// and interpolation routines, and the plane's dock mesh, respectively.
constexpr int dockOrigins[]={0x98f39e8,0x98f3da0,0x98f4480};
constexpr int tools=0x98f3f70;
constexpr int glassHeight=0x4a9efab;
constexpr int face=0x4a501dd;
constexpr byte ids[]={1,1,2,3,53,4,45,11,46,11,11,51,52,49};
constexpr int vomitHeight=0x4a783e3, spreadRead=0x494b6f5, spreadWrite=0x494b730;
inline bool matches(const byte *base) {
    // Check the saved passenger Z, the load/store of floor+1, and the
    // contiguous (Y,Z) pair saved by the toilet water propagation branch.
    if(memcmp(base+0x4a783ab,"\xf2\x0f\x11\x45\x1f",5) ||
       memcmp(base+vomitHeight,"\xf2\x0f\x10\x05\xb5\x77\xe3\x02\xf2\x0f\x11\x45\x07",13) ||
       memcmp(base+0x494b6c3,"\xf2\x0f\x11\x45\x90",5) ||
       memcmp(base+spreadRead,"\xf2\x0f\x10\x4d\x88",5) ||
       memcmp(base+spreadWrite,"\xf2\x0f\x11\x4c\x24\x68",6)) return false;
    constexpr double stockDock[]={968,-148,0};
    static_assert(sizeof stockDock == sizeof(CabinBounds::dock));
    for(auto origin:dockOrigins)
        if(memcmp(base+origin,stockDock,sizeof stockDock)) return false;
    for(auto v:anchors) {
        int delta;
        memcpy(&delta,base+v.coordinate,4);
        if (delta!=v.stock-v.coordinate-4 || v.member>=sizeof(CabinBounds)) return false;
    }
    for(int i=0; i<14; ++i)
        if(base[tools+i*40]!=ids[i]) return false;
    constexpr double stockHeight=118;
    return base[face]==0x83 && !memcmp(base+glassHeight,"\x48\xb8",2)
        && !memcmp(base+glassHeight+2,&stockHeight,8);
}
inline void fit(byte *base,const CabinBounds *layout) {
    const int shape=int(uintptr_t(layout)-uintptr_t(base));
    for(auto v:anchors) {
        int delta=shape+int(v.member)-v.coordinate-4;
        memcpy(base+v.coordinate,&delta,4);
    }
    // Replace only the constant Z load with an indirect call through
    // the read-only layout. Leave the native passenger action and XY alone.
    const int surface=shape+int(offsetof(CabinBounds,passengerSurface))-vomitHeight-6;
    memcpy(base+vomitHeight,"\xff\x15\0\0\0\0\x66\x90",8);
    memcpy(base+vomitHeight+2,&surface,4);
    // MOVSD -> MOVUPD on both ends. The low lane still gets the original
    // Y clamp. The high lane carries source Z to the new puddle unchanged.
    base[spreadRead]=base[spreadWrite]=0x66;
    const int height=shape+int(offsetof(CabinBounds,glassZ))-glassHeight-7;
    memcpy(base+glassHeight,"\x48\x8b\x05",3);
    memcpy(base+glassHeight+3,&height,4);
    memcpy(base+glassHeight+7,"\x0f\x1f\x00",3);
    if(layout->sign>0) base[face]=0x86; // mirrored approach, same angle
    for(auto origin:dockOrigins)
        memcpy(base+origin,layout->dock,sizeof layout->dock);
    // Read each stock slot in place. Preserve its kind, suspension flag,
    // collision, seed, replacement behaviour and vertical item offset.
    for(int i=0; i<14; ++i) {
        auto item=base+tools+i*40;
        double v[3];
        memcpy(v,item+8,sizeof v);
        v[0]=layout->closetX+(v[0]+557)*layout->scale;
        v[1]=layout->closetY-(v[1]+150)*layout->sign;
        v[2]+=layout->closetZ;
        memcpy(item+8,v,sizeof v);
        if(layout->sign>0) {
            float yaw;
            memcpy(&yaw,item+32,4);
            yaw=-yaw;
            memcpy(item+32,&yaw,4);
        }
    }
}
}
